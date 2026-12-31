# Root / Kernel Stealth (always on)

## ADB / JDWP socket hiding (`hide_adb_jdwp_5.10.patch`)
Adapted from WildKernels `common/hide_adb_jdwp_sockets.patch` to our exact
`android12-5.10-lts` 5.10.276 + `simonpunk/susfs4ksu` v2.4.0 tree:
- `fs/readdir.c`, `include/linux/susfs_def.h`, `net/unix/af_unix.c`: WildKernels
  hunks applied unchanged (zero offsets/fuzz beyond line shifts).
- `fs/susfs.c`: rewritten hunk for v2.4.0 @ `47d8a8e`'s
  `susfs_is_inode_sus_path()` (inserts the `S_ISSOCK` + `adbd` dentry check
  right after the `uid < 10000` and `!current->seccomp.mode` gates, before the
  `inode->i_mapping` check), using `susfs_is_current_app_uid()` already
  provided by `<linux/susfs_def.h>` via `<linux/susfs.h>`.

Effect for app UIDs (`uid % 100000 >= 10000`): hides `/dev/socket/adbd` and
abstract `jdwp-control` sockets from `readdir`, `AF_UNIX` bind/connect, and
`/proc/net/unix`. No effect on root/shell.

## SUSFS stealth Kconfig (`tools/stealth.fragment`)
- `CONFIG_KSU_SUSFS_ENABLE_LOG=n` — disables all SUSFS kernel logging (no
  `dmesg`/kmsg traces), overriding upstream default `y`.
- `CONFIG_KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS=y` — pins compile-time removal of
  ksu/susfs symbols from `/proc/kallsyms` (upstream default is already `y`).

## SUSFS `_RL` log stub fix (`susfs_log_rl_stub_5.10.patch`)
SUSFS v2.4.0 @ `47d8a8e` defines `SUSFS_LOGI_RL()` / `SUSFS_LOGE_RL()` only
inside `#ifdef CONFIG_KSU_SUSFS_ENABLE_LOG`, but uses them in `fs/susfs.c:82`
and `:153`. With our `CONFIG_KSU_SUSFS_ENABLE_LOG=n`, Neutron Clang failed with
`implicit declaration of function 'SUSFS_LOGI_RL'`. This 2-line patch adds the
matching empty stubs in the `#else` branch so logging stays fully off.

Patch SHA-256 (hide_adb_jdwp_5.10.patch): `ef3bf5673885a722fbae3eab700065043b4765da9503fd7f7680fd01b53f8446`
Patch SHA-256 (susfs_log_rl_stub_5.10.patch): `a7637e18c1bd833e620917315f0cead79f86f3a653f69a5ba38fb291875c056c`

## kallsyms hide fix (`kallsyms_hide_fix_5.10.patch`)
SUSFS v2.4.0 modifies `scripts/kallsyms.c` with an exact `strcmp()` against a
hardcoded list of older KSU/SUSFS symbol names. With Neutron Clang 24 +
ThinLTO/CFI, symbols acquire `.llvm.<hash>` / `.cfi_jt` suffixes and newer
`__initcall__kmod_kernelsu__344_324_*` names, so 35 ksu/susfs names leaked
into `/proc/kallsyms` (addresses already zeroed by `kptr_restrict=2`). This
patch applies **after** SUSFS integration and adds generic prefix checks
(`susfs_`, `__ksu_`, `kernelsu_`, `is_selinux_setup_susfs`,
`__init{call,stub}__kmod_{kernelsu,susfs}__`) plus suffix stripping before the
hardcoded list. Verified against all 35 observed leaked names.

## `CONFIG_SECURITY_DMESG_RESTRICT=y`
Added to `tools/stealth.fragment`: default `kernel.dmesg_restrict=1` so
unprivileged apps cannot read `dmesg` (KernelSU/SUSFS/BBG log lines).

Patch SHA-256 (kallsyms_hide_fix_5.10.patch): `9204c0176805f2db9500bd87da66cfc4ae377475f452c0da1b7b4342daa1154b`

Verified with `git apply --check` against pristine 5.10.276 `fs/readdir.c` +
`net/unix/af_unix.c`, SUSFS v2.4.0 `fs/susfs.c` + `include/linux/susfs_def.h`,
and `fs/readdir.c` after the SUSFS common patch — zero warnings.
