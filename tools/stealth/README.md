# Root / Kernel Stealth (always on)

## ADB / JDWP socket hiding (`hide_adb_jdwp_5.10.patch`)
Adapted from WildKernels `common/hide_adb_jdwp_sockets.patch` to our exact
`android12-5.10-lts` 5.10.276 + `simonpunk/susfs4ksu` v2.4.0 tree:
- `fs/readdir.c`, `include/linux/susfs_def.h`, `net/unix/af_unix.c`: WildKernels
  hunks applied unchanged (zero offsets/fuzz beyond line shifts).
- `fs/susfs.c`: rewritten hunk for v2.4.0's `susfs_is_inode_sus_path()`
  (inserts the `S_ISSOCK` + `adbd` dentry check right after the `uid < 10000`
  guard, before `inode->i_mapping` check), using `susfs_is_current_app_uid()`
  already provided by `<linux/susfs_def.h>` via `<linux/susfs.h>`.

Effect for app UIDs (`uid % 100000 >= 10000`): hides `/dev/socket/adbd` and
abstract `jdwp-control` sockets from `readdir`, `AF_UNIX` bind/connect, and
`/proc/net/unix`. No effect on root/shell.

## SUSFS stealth Kconfig (`tools/stealth.fragment`)
- `CONFIG_KSU_SUSFS_ENABLE_LOG=n` — disables all SUSFS kernel logging (no
  `dmesg`/kmsg traces), overriding upstream default `y`.
- `CONFIG_KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS=y` — pins compile-time removal of
  ksu/susfs symbols from `/proc/kallsyms` (upstream default is already `y`).

Patch SHA-256: `80f1c1600ce3cc2dfc935456c4654588b25d5a038dd1c98e5515be0f3cc88f6e`

Verified with `git apply --check` against pristine 5.10.276 `fs/readdir.c` +
`net/unix/af_unix.c`, SUSFS v2.4.0 `fs/susfs.c` + `include/linux/susfs_def.h`,
and `fs/readdir.c` after the SUSFS common patch — zero warnings.
