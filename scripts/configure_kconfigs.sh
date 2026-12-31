#!/usr/bin/env bash
# scripts/configure_kconfigs.sh
set -euo pipefail

ENABLE_NOMOUNT=${ENABLE_NOMOUNT:-false}
ENABLE_NET_OPTS=${ENABLE_NET_OPTS:-false}
ENABLE_ADIOS=${ENABLE_ADIOS:-false}
ADIOS_DEFAULT=${ADIOS_DEFAULT:-false}
ENABLE_NTSYNC=${ENABLE_NTSYNC:-false}
ENABLE_FS_OPTS=${ENABLE_FS_OPTS:-false}
BASE_VER=${BASE_VER:-5.10}

if [ "$BASE_VER" != "5.10" ]; then
    echo "[-] Error: This builder is locked to kernel 5.10 (android12-5.10-lts). Got BASE_VER=${BASE_VER}." >&2
    exit 1
fi

if [ "$ADIOS_DEFAULT" = "true" ] && [ "$ENABLE_ADIOS" != "true" ]; then
    echo "[-] Error: ADIOS_DEFAULT=true requires ENABLE_ADIOS=true." >&2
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
    # Baseband Guard / Partition Protection is always enabled
    if [ ! -f "../../tools/bbg.fragment" ]; then
        echo "[-] Error: tools/bbg.fragment not found." >&2
        exit 1
    fi
    echo ">>> Appending Baseband Guard Kconfig..."
    cat "../../tools/bbg.fragment" >> "$COMBINED_FRAG"
    echo "" >> "$COMBINED_FRAG"

    if [ ! -f "../../tools/stealth.fragment" ]; then
        echo "[-] Error: tools/stealth.fragment not found." >&2
        exit 1
    fi
    echo ">>> Appending Root/Kernel Stealth Kconfigs..."
    cat "../../tools/stealth.fragment" >> "$COMBINED_FRAG"
    echo "" >> "$COMBINED_FRAG"

    if [ ! -f "../../tools/zram.fragment" ]; then
        echo "[-] Error: tools/zram.fragment not found." >&2
        exit 1
    fi
    echo ">>> Appending Modern ZRAM Compression Kconfigs..."
    cat "../../tools/zram.fragment" >> "$COMBINED_FRAG"
    echo "" >> "$COMBINED_FRAG"

    if [ ! -f "../../tools/bbr3.fragment" ]; then
        echo "[-] Error: tools/bbr3.fragment not found." >&2
        exit 1
    fi
    echo ">>> Appending BBRv3 TCP Congestion Kconfigs..."
    cat "../../tools/bbr3.fragment" >> "$COMBINED_FRAG"
    echo "" >> "$COMBINED_FRAG"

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

    if [ "$ENABLE_ADIOS" = "true" ]; then
        if [ ! -f "../../tools/adios.fragment" ]; then
            echo "[-] Error: tools/adios.fragment not found." >&2
            exit 1
        fi
        echo ">>> Appending ADIOS I/O scheduler Kconfigs..."
        cat "../../tools/adios.fragment" >> "$COMBINED_FRAG"
        if [ "$ADIOS_DEFAULT" = "true" ]; then
            echo ">>> Enabling ADIOS as the default I/O scheduler..."
            echo "CONFIG_MQ_IOSCHED_DEFAULT_ADIOS=y" >> "$COMBINED_FRAG"
        fi
        echo "" >> "$COMBINED_FRAG"
    fi

    if [ "$ENABLE_NTSYNC" = "true" ]; then
        if [ ! -f "../../tools/ntsync.fragment" ]; then
            echo "[-] Error: tools/ntsync.fragment not found." >&2
            exit 1
        fi
        echo ">>> Appending NTSync Kconfigs..."
        cat "../../tools/ntsync.fragment" >> "$COMBINED_FRAG"
        echo "" >> "$COMBINED_FRAG"
    fi

    if [ "$ENABLE_FS_OPTS" = "true" ]; then
        if [ ! -f "../../tools/fs_opts.fragment" ]; then
            echo "[-] Error: tools/fs_opts.fragment not found." >&2
            exit 1
        fi
        echo ">>> Appending EROFS & Ext4 optimization Kconfigs..."
        cat "../../tools/fs_opts.fragment" >> "$COMBINED_FRAG"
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
        # Legacy build.sh does not consume EXTRA_DEFCONFIG_FRAGMENTS, and ignores
        # POST_DEFCONFIG_CMDS failures. Replace check_defconfig with an explicit
        # fragment merge that aborts immediately if it cannot be applied.
        if ! grep -q 'custom_legacy.fragment' build.config.gki.aarch64; then
            cat >> build.config.gki.aarch64 <<'EOF'

# Merge custom Kconfig fragment into the legacy GKI .config (fail fast on error)
POST_DEFCONFIG_CMDS='(cd ${OUT_DIR} && KCONFIG_CONFIG=${OUT_DIR}/.config ${ROOT_DIR}/${KERNEL_DIR}/scripts/kconfig/merge_config.sh -m -y ${OUT_DIR}/.config ${ROOT_DIR}/${KERNEL_DIR}/arch/arm64/configs/custom_legacy.fragment && make "${TOOL_ARGS[@]}" O=${OUT_DIR} "${MAKE_ARGS[@]}" olddefconfig) || { echo "FATAL: custom Kconfig fragment merge failed" >&2; exit 1; }'
EOF
        fi
    fi

cd ../..
echo ">>> Configuration complete."
