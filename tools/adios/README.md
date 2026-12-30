# ADIOS I/O Scheduler (5.10 backport)

`adios_5.10.patch` integrates the Adaptive Deadline I/O Scheduler (ADIOS) `3.3.0`
into the locked `common-android12-5.10-lts` (Linux `5.10`) GKI kernel tree.

## Provenance
- Upstream scheduler: [firelzrd/adios](https://github.com/firelzrd/adios) —
  `patches/stable/0001-linux6.12.44-ADIOS-3.3.0.patch` (ADIOS `3.3.0`).
- 5.10 adaptation base: OneFeiFan's tested ADIOS `3.2.0` port for
  `gki-kernel-5.10-xiaomi-pad6max` (including the `blk-mq` ctx/hctx mapping
  prerequisite and the flush/FUA completion guard).
- Delta applied on top of the 5.10 base: upstream `3.2.0 -> 3.3.0` changes
  (removal of the scheduler-internal `REQ_OP_FLUSH` barrier queue; barriers are
  handled by the 5.10 block flush state machine).

## 5.10-specific adaptations retained
- `to_word_depth()` and `sbitmap_queue_min_shallow_depth(tags->bitmap_tags, 1)`
  for 5.10's per-word shallow-depth semantics.
- `op_is_flush(rq->cmd_flags) || !rd` guard in `adios_completed_request()`.
- 5.10 APIs: 2-argument `blk_mq_sched_try_insert_merge()`, `bool at_head`,
  `del_timer_sync()`, `blk_queue_nonrot()`, `abs()` from `<linux/kernel.h>`,
  and no 6.x-only `QUEUE_FLAG_SQ_SCHED`, `blk_stat_disable_accounting()`, or
  `timer_shutdown_sync()`.

## Scope and configuration
Touches `block/Kconfig.iosched`, `block/Makefile`, `block/adios.c`,
`block/blk-mq.c`, and `block/elevator.c` (`elevator_get_default()` hook behind
`CONFIG_MQ_IOSCHED_DEFAULT_ADIOS`). It deliberately does not modify
`arch/arm64/configs/gki_defconfig`; Kconfig options are supplied by
`tools/adios.fragment` via `scripts/configure_kconfigs.sh`.

- `CONFIG_MQ_IOSCHED_ADIOS=y` — builds ADIOS into the kernel (default off in the
  workflow; enabled by `enable_adios`).
- `CONFIG_MQ_IOSCHED_DEFAULT_ADIOS=y` — selects ADIOS as the default MQ I/O
  scheduler (enabled by `adios_default`, requires `enable_adios`).

Patch SHA-256: `18b7b72284d6769155df70acb5f34eb9a39bc20acd0051eca9d9cec08f1faabc`

Verified with `git apply --check` and `git apply` against pristine
`android12-5.10-lts` `5.10.276` block source files. The SUSFS common-side patch
only touches `block/ioprio.c`, so it does not conflict with this patch.
