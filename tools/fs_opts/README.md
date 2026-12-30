# EROFS & Ext4 Filesystem Optimizations (5.10 backport)

`fs_erofs_ext4_5.10.patch` backports three small, upstream-reviewed filesystem
optimizations from the Linux `7.0` / `7.3` (`android18-7.3`) lineage to
`android12-5.10-lts` `5.10.276`.

## Provenance
1. **EROFS** — adapted from Gao Xiang's
   `erofs: mark inodes without acls in erofs_read_inode()`
   (commit `1729f7c67544b31569836f48f142e8f7c0952b26`, Linux `7.0-rc1`, part of
   `android18-7.3`): calls `cache_no_acl(inode)` when an inode has no inline
   xattrs, avoiding ACL lookups and enabling the RCU lookup fast path.
   - 5.10 adaptation: 5.10 EROFS has no xattr name filter
     (`h_name_filter` / `erofs_sb_has_xattr_filter()` arrived later), so the
     helper conservatively checks only `xattr_isize < sizeof(struct
     erofs_xattr_ibody_header)` (i.e. zero inline xattrs ⇒ no ACL). Guarded by
     `CONFIG_EROFS_FS_POSIX_ACL` (enabled by default).
2. **Ext4** — exact upstream Linux `7.3-rc1` patches by Bohdan Trach:
   - `ext4: avoid RWM atomic in EXT4_MB_GRP_TEST_AND_SET_READ`
     (`0e364a030229b3b06b858dbe4b7412d87d9d86ce`): `test_bit()` before
     `test_and_set_bit()` to avoid unconditional atomic RMW on every group scan.
   - `ext4: get ext4_group_desc in ext4_mb_prefetch only when necessary`
     (`a6a1e7e569dcbf3269b731c05189dbc64532e137`): defer `ext4_get_group_desc()`
     until after the cheap `ext4_group_info` checks pass.
   - 5.10 adaptation: preserves 5.10's extra `EXT4_BG_BLOCK_UNINIT` condition
     and `bh && !IS_ERR(bh)` check inside the moved block.

## Scope and safety
Touches `fs/erofs/inode.c`, `fs/erofs/xattr.c`, `fs/erofs/xattr.h`,
`fs/ext4/ext4.h`, and `fs/ext4/mballoc.c`. No struct layout changes, no new
exported symbols, no core VFS/lockdep changes — GKI KMI / vendor modules are
unaffected. `tools/fs_opts.fragment` pins the EROFS/Ext4 GKI performance configs
(all already stock `=y` in `android12-5.10-lts` `gki_defconfig`).

Verified with `git apply --check` and `git apply` against pristine `5.10.276`
reference files, alone and together with `tools/adios/adios_5.10.patch` and
`tools/ntsync/ntsync_5.10.patch` (zero file overlap).

Patch SHA-256: `c2bfa86f6ccc086df828424270161f850322b3495312a47f7389e9e222f2bb0e`
