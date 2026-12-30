#!/usr/bin/env bash
# scripts/configure_kconfigs.sh
set -euo pipefail

ENABLE_NOMOUNT=${ENABLE_NOMOUNT:-false}
ENABLE_NET_OPTS=${ENABLE_NET_OPTS:-false}
BASE_VER=${BASE_VER:-5.10}

if [ "$BASE_VER" != "5.10" ]; then
    echo "[-] Error: This builder is locked to kernel 5.10 (android12-5.10-lts). Got BASE_VER=${BASE_VER}." >&2
    exit 1
fi

COMBINED_FRAG="$(pwd)/tools/custom_combined.fragment"
> "$COMBINED_FRAG" # Initialize empty file

echo "=== Configuring Kconfigs & ABI Neutralization for Kernel $BASE_VER ==="

cd kernel_workspace

# 1. NEUTRALIZE LEGACY ABI PROTECTED EXPORTS (modpost bypass for 5.10-6.6)
for f in common/android/abi_gki_protected_exports* android/abi_gki_protected_exports*; do
    [ -f "$f" ] && > "$f" || true
done

cd common

    # 2. 5.10 keeps stock ABI/KMI strictness (untouched to prevent bootloops)
    echo ">>> Maintaining stock ABI/KMI strictness for 5.10..."
    
    # 3. DYNAMIC FRAGMENT ASSEMBLY
    if [ "$ENABLE_NOMOUNT" = "true" ] && [ -f "../../tools/nomount.fragment" ]; then
        echo ">>> Appending NoMount Kconfigs..."
        cat "../../tools/nomount.fragment" >> "$COMBINED_FRAG"
        echo "" >> "$COMBINED_FRAG"
    fi

    if [ "$ENABLE_NET_OPTS" = "true" ] && [ -f "../../tools/net_opts.fragment" ]; then
        echo ">>> Appending Network Optimization Kconfigs..."
        cat "../../tools/net_opts.fragment" >> "$COMBINED_FRAG"
        echo "" >> "$COMBINED_FRAG"
    fi
    
    # 4. INTEGRATE COMBINED KCONFIG FRAGMENT
    if [ -s "$COMBINED_FRAG" ]; then
        
        if [ "$ENABLE_NOMOUNT" = "true" ]; then
            echo ">>> Dynamically wiring NoMount hooks into VFS tree..."
            grep -q "nomount" fs/Makefile || echo 'obj-$(CONFIG_NOMOUNT)		+= nomount/' >> fs/Makefile
            grep -q "nomount" fs/Kconfig || echo 'source "fs/nomount/Kconfig"' >> fs/Kconfig
        fi

        echo ">>> Injecting Legacy 5.10 Kconfig Fragment..."
        cp "$COMBINED_FRAG" arch/arm64/configs/custom_legacy.fragment
        if ! grep -q 'custom_legacy.fragment' build.config.gki.aarch64; then
            echo 'EXTRA_DEFCONFIG_FRAGMENTS="custom_legacy.fragment"' >> build.config.gki.aarch64
        fi
    fi

cd ../..
echo ">>> Configuration complete."
