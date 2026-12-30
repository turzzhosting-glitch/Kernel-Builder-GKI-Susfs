# NTSync (5.10 backport — WildKernels)

`ntsync_5.10.patch` is the concatenation of the community-tested WildKernels
patches for `android12-5.10`, adding the NTSync driver (`/dev/ntsync`) for Wine /
Proton emulation of Windows NT synchronization primitives (semaphores, mutexes,
events, wait-any / wait-all).

## Provenance
Source: [WildKernels/kernel_patches](https://github.com/WildKernels/kernel_patches)
`common/ntsync/`:
1. `ntsync_base.patch` — driver core (`drivers/misc/ntsync.c`) and UAPI header
   (`include/uapi/linux/ntsync.h`), based on upstream Linux `6.14` by Elizabeth
   Figura, with WildKernels' Android SEPolicy permission worker
   (`gpu_device` context + `0666` on `/dev/ntsync`).
2. `ntsync_compat_android12-5.10.patch` — `drivers/misc/Kconfig`,
   `drivers/misc/Makefile`, plus the `lockdep_assert()` / `LOCK_STATE_*`
   compatibility macros in `include/linux/lockdep.h` and
   `kernel/locking/lockdep.c`.

Patched in that same order (base, then compat), matching WildKernels' usage.

## Notes
- The compat patch updates core lockdep macros; no GKI KMI symbol lists or
  struct layouts are changed, and the driver exports no symbols. Verified to
  apply cleanly alongside `tools/adios/adios_5.10.patch` on `android12-5.10-lts`
  `5.10.276`.
- The base patch's delayed worker sets `security.selinux` to
  `u:object_r:gpu_device:s0` and mode `0666` on `/dev/ntsync` 2 seconds after
  registration — this is upstream WildKernels behavior, kept intact.

## Scope and configuration
Touches `drivers/misc/Kconfig`, `drivers/misc/Makefile`, `drivers/misc/ntsync.c`,
`include/uapi/linux/ntsync.h`, `include/linux/lockdep.h`, and
`kernel/locking/lockdep.c`. It does not modify
`arch/arm64/configs/gki_defconfig`; Kconfig is supplied by `tools/ntsync.fragment`
via `scripts/configure_kconfigs.sh` when `enable_ntsync` is enabled.

Patch SHA-256: `3d937240e096bddab497c7e92b313d9681b225ba8feed7d2eed26b55e4f57149`

Verified with `git apply --check` and `git apply` against pristine
`android12-5.10-lts` `5.10.276` reference files, both alone and after the ADIOS patch.
