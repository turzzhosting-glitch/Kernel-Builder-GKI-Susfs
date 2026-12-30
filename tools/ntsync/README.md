# NTSync (5.10 backport)

`ntsync_5.10.patch` adds the upstream Linux NTSync driver (`/dev/ntsync`) to the
locked `common-android12-5.10-lts` (Linux `5.10`) GKI kernel tree, for Wine /
Proton emulation of Windows NT synchronization primitives (semaphores, mutexes,
events, wait-any / wait-all).

## Provenance
- Upstream driver: `torvalds/linux` tag `v6.14` — `drivers/misc/ntsync.c` and
  `include/uapi/linux/ntsync.h` (original author Elizabeth Figura). The full
  driver with mutexes, events and multi-object waits landed in `6.14`; `6.11`
  only contained the initial semaphore-only stub.
- Kconfig/Makefile entries follow upstream `drivers/misc/Kconfig` and
  `drivers/misc/Makefile`.

## 5.10-specific adaptation
Only one local compatibility shim is added inside `drivers/misc/ntsync.c`:

```c
#define LOCK_STATE_NOT_HELD	0
#define lockdep_assert(cond)	WARN_ON_ONCE(debug_locks && !(cond))
```

`lockdep_assert()` and `LOCK_STATE_*` were introduced in `6.x`; on `5.10`
`lockdep_is_held()` returns `0` when not held and `1` when held or when lockdep
is disabled, so the shim preserves upstream semantics **without touching**
`include/linux/lockdep.h` or `kernel/locking/lockdep.c`. All other APIs used by
the driver (`compat_ptr_ioctl`, `anon_inode_getfile`, `schedule_hrtimeout_range_clock`,
`atomic_try_cmpxchg`, `array_size`, `struct_size`, `check_add_overflow`,
`module_misc_device`, `overflow.h`) already exist in `5.10`.

No SELinux label override or core struct changes are applied — the patch is
purely additive (4 files), so GKI KMI / vendor modules remain unaffected. Android
SELinux policy on the device may still need an allow rule for `/dev/ntsync` for
userspace Wine/Proton access.

## Scope and configuration
Touches `drivers/misc/Kconfig`, `drivers/misc/Makefile`, `drivers/misc/ntsync.c`,
and `include/uapi/linux/ntsync.h`. It deliberately does not modify
`arch/arm64/configs/gki_defconfig`; Kconfig is supplied by `tools/ntsync.fragment`
via `scripts/configure_kconfigs.sh` when `enable_ntsync` is enabled.

Patch SHA-256: `60d4e19c266f4f0b67610e57c8b46c72bd47851a4975773023cd79cf34fc7420`

Verified with `git apply --check` and `git apply` against pristine
`android12-5.10-lts` `5.10.276` `drivers/misc/Kconfig` / `Makefile`.
