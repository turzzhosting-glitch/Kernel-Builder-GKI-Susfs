# Generic Memory & F2FS Optimizations (5.10, always on)

`mem_f2fs_5.10.patch` bundles proven, KMI-safe memory and F2FS optimizations
for `android12-5.10-lts` `5.10.276`. No struct layout changes, no new exported
symbols.

## Generic memory
- `arch/arm64/lib/copy_template.S` (WildKernels `mem_opt_prefetch.patch`):
  `prfm pldl1strm` prefetch in `memcpy`/`memmove` (~15% faster).
- `arch/arm64/lib/clear_page.S` (WildKernels `clear_page_16bytes_align.patch`):
  `.p2align 4` on `clear_page()`.
- `arch/arm64/lib/memcmp.S`
  (WildKernels `common/Samsung/optimise_noneon_memcmp_android12_5.10.patch`):
  scalar-only GPR `memcmp` rewrite from ARM optimized-routines; NEON loop
  deliberately omitted for kernel-mode FPSIMD safety.
- `fs/kernfs/file.c` (WildKernels `kernfs_stackbuf_5.10.patch`, ported for
  android12-5.10): 64 B on-stack buffer for small `write_iter()` sysfs writes,
  avoiding `kmalloc`.
- `fs/dcache.c` (WildKernels `reduce_cache_pressure.patch`): default
  `vm.vfs_cache_pressure` 100 → 50 (more inode/dentry cache retention;
  runtime-adjustable via sysctl).
- `lib/math/int_sqrt.c` (WildKernels `int_sqrt.patch`): faster integer sqrt.

Skipped on purpose: `optimized_mem_operations.patch` (generic `lib/string.c`
fallback unused on arm64), `file_struct_8bytes_align.patch` (changes `struct
file` layout → KMI risk).

## F2FS boost
- `fs/f2fs/super.c`: enable `ATGC` + `GC_MERGE` by default in
  `default_options()` (explicit `nogc_merge` still honored).
- `fs/f2fs/segment.h` (WildKernels `f2fs_enlarge_min_fsync_blocks.patch`):
  `DEF_MIN_FSYNC_BLOCKS` 8 → 20 (OPPO/Huawei production tuning).
- `fs/f2fs/f2fs.h`: `DEFAULT_IO_TIMEOUT` 20 ms → 6 ms (adapted from WildKernels
  `f2fs_reduce_congestion.patch` to 5.10.276).
- `fs/f2fs/gc.h`: `DEF_GC_THREAD_URGENT_SLEEP_TIME` 500 ms → 50 ms.

Patch SHA-256: `cee922c103dee31f3019a47e8c9bc7725c6a997ca32a90f2c9aa886d6270d1b2`

Verified with `git apply --check --verbose` on pristine `5.10.276` reference
files (zero warnings); zero file overlap with ADIOS, NTSync, FS opts,
ptrace/unicode, KMI and stealth patches.
