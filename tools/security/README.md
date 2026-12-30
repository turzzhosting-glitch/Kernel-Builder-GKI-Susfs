# Security Hardening (always on)

`ptrace_unicode_5.10.patch` is the concatenation of two community-tested
WildKernels patches for kernels `< 5.16` (our `5.10.276`), with trailing
whitespace stripped from 3 added blank lines (no code change).

## Provenance
Source: [WildKernels/kernel_patches](https://github.com/WildKernels/kernel_patches)
1. `gki_ptrace.patch` — passes `ptrace_message` through `ptrace_notify()` and
   clears `child->ptrace_message` on attach/detach/signale to prevent stale
   event data (e.g. zygote PID) leaking via ptrace.
   Files: `include/linux/ptrace.h`, `include/linux/tracehook.h`,
   `kernel/signal.c`, `kernel/ptrace.c`.
2. `common/unicode_bypass_fix_6.1-.patch` — fixes empty Unicode decomposition
   (zero-width characters) handling in `fs/unicode/utf8-norm.c` to prevent
   Unicode normalization bypass / filename-font spoofing leaks.

## Baseband Guard (BBG) / Partition Protection
Wired by the `Setup Baseband Guard (BBG)` workflow step from
[vc-teahouse/Baseband-guard](https://github.com/vc-teahouse/Baseband-guard):
- Clones BBG into `kernel_workspace/common/Baseband-guard` (full clone so the
  BBG Makefile's `git fetch --unshallow` is a no-op).
- Symlinks `security/baseband-guard -> ../Baseband-guard`, appends
  `obj-$(CONFIG_BBG) += baseband-guard/` to `security/Makefile`, and inserts
  `source "security/baseband-guard/Kconfig"` before the last `endmenu` in
  `security/Kconfig`.
- Adds `baseband_guard` to the `CONFIG_LSM` defaults in `security/Kconfig`
  (required by BBG's Makefile because 5.10 has `DEFINE_LSM`).
- `tools/bbg.fragment` sets `CONFIG_BBG=y` unconditionally via
  `scripts/configure_kconfigs.sh`.

Device-specific allowlist bypasses (e.g. WildKernels' OPlus `efisp` cmdline
patches) are intentionally **not** included, to keep full partition protection.

Patch SHA-256: `1fb753cf936703c75b4f480c225e21c70c38eb6ec984f1ba777965d1f81b27b8`

Verified with `git apply --check` and `git apply` against pristine
`android12-5.10-lts` `5.10.276` reference files, both alone and together with
ADIOS, NTSync and EROFS/Ext4 patches (zero overlap, zero warnings).
