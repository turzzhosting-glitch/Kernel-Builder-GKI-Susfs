# Modern ZRAM Compression Backport (5.10 GKI)

Patch: `zram_modern_5.10.patch` (92 diff sections, applies cleanly to pristine `android12-5.10-lts` with `git apply --check --whitespace=error`).
Kconfig fragment: `../zram.fragment` (unconditionally merged in `scripts/configure_kconfigs.sh`).

## Provenance
* **ZSTD 1.5.7** — `Anything-at-25-00/android_kernel_common_android12-5.10` (Mahiru Kernel, co-maintained by Pzqqt), commits `8017800a58` ("lib: zstd: Upgrade to latest upstream zstd version v1.5.7") + `910970649fe9c63f8c85189dba8b941b9d99dfc8` ("lib: zstd: Fix compilation after merging zstd v1.5.7"). Regenerated as a full before/after diff against pristine `android12-5.10-lts` so it applies cleanly without intermediate 1.5.3/1.5.5/1.5.6 steps.
  * Replaces the old flat `lib/zstd/*.c` layout (1.4.x) with upstream 1.5.7 `common/`, `compress/`, `decompress/`, adds `CONFIG_ZSTD_COMMON`, and converts `crypto/zstd.c` + `lib/decompress_unzstd.c` to the new `zstd_*` kernel API.
  * Adds a runtime module parameter `/sys/module/zstd/parameters/compression_level` (default `3`, clamped to `zstd_min_clevel()..zstd_max_clevel()`).
  * Converts all in-tree legacy ZSTD API consumers to the new `zstd_*` kernel API: `crypto/zstd.c`, `lib/decompress_unzstd.c`, `fs/incfs/data_mgmt.c`, `fs/squashfs/zstd_wrapper.c`, `fs/btrfs/zstd.c`, and `fs/f2fs/compress.c`.
* **LZ4K / LZ4KD** — `SukiSU-Nova/SukiSU_patch` `other/zram/zram_patch/5.10/lz4kd.patch` + `other/zram/lz4k/` codec sources (Huawei LZ4K / LZ4KD).
  * The `kernel/module.c` hunk (CRC/blacklist bypass) is **intentionally excluded** — it would weaken GKI module verification and conflict with root/stealth patches.
  * `lz4k_oplus` (OPlus-specific variant) is intentionally excluded to avoid redundant crypto algorithms and gcov flags.

## GKI KMI / ABI safety
* `android12-5.10-lts` has `TRIM_NONLISTED_KMI=1`, `KMI_SYMBOL_LIST_STRICT_MODE=1`, `KMI_ENFORCED=1`, `MODULES_ORDER=android/gki_aarch64_modules` (empty: GKI 5.10 is built-in only).
* Verified against all 28 `ADDITIONAL_KMI_SYMBOL_LISTS` (7,256 symbols) and `android/abi_gki_aarch64.xml`: **zero** `ZSTD_*`, `zstd_*`, `LZ4*` or `lz4*` symbols are in the KMI lists or ABI definition. Stock 5.10 already exports 61 uppercase `ZSTD_*` symbols from built-in `crypto/zstd.c`, all trimmed by `TRIM_UNUSED_KSYMS`; 1.5.7 exports lowercase `zstd_*` (+ 6 GPL aliases), likewise trimmed. No KMI symbol is removed or added.
* All new crypto/configs are built-in (`CONFIG_CRYPTO_LZ4K=y`, `CONFIG_CRYPTO_LZ4KD=y`, `CONFIG_CRYPTO_ZSTD=y`): no new `.ko`, so `modules.order` remains unchanged.
* `CONFIG_ZRAM` is **not** enabled in the GKI build; the vendor `zram.ko` (with `pages_prefilter` param and stock backends `lzo lzo-rle lz4 zstd`) is untouched. It automatically picks up the built-in ZSTD 1.5.7 `scomp` backend via crypto API. ZRAM default compressor is unchanged.
