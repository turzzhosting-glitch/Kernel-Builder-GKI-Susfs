# FPS / Frame-Drop Optimizations (5.10, always on)

`fps_5.10.patch` targets kernel-side causes of dropped frames (scheduling
latency, slow utilization ramp-up, I/O read latency). Zero struct layout
changes, no new exported symbols → GKI KMI-safe.

## Provenance & changes
1. **WildKernels `fair_5.10.patch`** (port of Sultan Alsawaf's
   kerneltoast sched/fair + PELT series for android12-5.10), adapted to
   `5.10.276`:
   - PELT half-life **32 ms → 16 ms** (new default 16 ms table in
     `sched-pelt.h`, `pelt.c`, with runtime selection preserved). Android /
     LKML measurements show higher min/avg FPS for 60/90/120 Hz display
     pipelines with a 16 ms half-life.
   - `sysctl_sched_migration_cost` 500000 → 0 (DSU shared cache).
   - Remove big-CPU throughput lock & lone-task migration that delay
     interactive tasks; remove unnecessary `check_cpu_capacity` ILB kick.
2. **Bytedance / upstream `adjust_cpu_scan_order.patch`**: start
   `select_idle_capacity()` scan at `target + 1` (target CPU was already
   checked), reducing idle-CPU selection latency.
3. **`-O3` on hotpaths** (from GKI 5.10.276 KMI-safe optimization PR):
   `CFLAGS_core.o/fair.o/rt.o/pelt.o += -O3` in `kernel/sched/Makefile` and
   `ccflags-y += -O3` in `fs/erofs/Makefile` (EROFS backs system/vendor APK,
   `.odex`, `.so` reads; scheduler hotpaths decide frame deadlines).

Deliberately skipped: `schedutil_5.10.patch` (5 of 10 hunks diverge on
5.10.276 and would require a risky manual rewrite) and
`cpufreq_force_schedutil_5.10.patch` (redirecting vendor `walt` governor can
break Qualcomm WALT/core_ctl/input boost on some devices).

Patch SHA-256: `252c483d1ca71e1362e34f91131e5bc507a05fedf935803335a6827768ad27f6`

Verified with `git apply --check --verbose` on pristine `5.10.276` files
(zero warnings); zero file overlap with ADIOS, NTSync, FS opts,
ptrace/unicode, KMI, stealth and memory/F2FS patches.
