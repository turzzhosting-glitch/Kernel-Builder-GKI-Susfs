# BBRv3 TCP Backport (5.10 GKI)

Patch: `bbrv3_5.10.patch` (17 diff sections, applies cleanly to pristine `android12-5.10-lts` with `git apply --check --whitespace=error`).
Kconfig fragment: `../bbr3.fragment` (unconditionally merged in `scripts/configure_kconfigs.sh`).

## Provenance
* `0001-net-tcp-backport-BBRv3-to-android12-5.10.patch` by fatalcoder524 (`Numbersf/Action-Build`, `patches/bbrv3/`), based on upstream Google BBRv3 + TCP PLB.
* Regenerated as a clean 5.10.276 diff (original used fuzz against an older 5.10 `sysctl_net_ipv4.c` context); trailing whitespace and space-before-tab cleaned on added lines.
* The two optional `sysctl_add_proc_dou8vec_minmax` / `sysctl_fix_data-races` prerequisite patches are **not needed**: `proc_dou8vec_minmax()` is already present in 5.10.276 (`include/linux/sysctl.h`).

## GKI KMI / ABI safety
* Struct layout changes in `include/linux/tcp.h`, `include/net/tcp.h` (`tcp_skb_cb.tx`, `enum tcp_tw_status`, `struct rate_sample`) and `include/uapi/linux/inet_diag.h` are wrapped in `#ifndef __GENKSYMS__` so genksyms/ABI generation sees the original KMI layouts; `icsk_ca_priv` stays 104 bytes (BBRv3 state is heap-allocated via a pointer stored in slot 0).
* The only new export is `EXPORT_SYMBOL_GPL(tcp_get_plb_ctx)` in `net/ipv4/sysctl_net_ipv4.c`, which is absent from all GKI KMI symbol lists and therefore removed by `TRIM_UNUSED_KSYMS`; no KMI symbol is removed or added.
* `CONFIG_TCP_CONG_BBR3=y` (built-in): no new `.ko`, `modules.order` unchanged.
* Enabled unconditionally with `CONFIG_DEFAULT_BBR3=y` / `CONFIG_DEFAULT_TCP_CONG="bbr3"` — no new user toggle.
