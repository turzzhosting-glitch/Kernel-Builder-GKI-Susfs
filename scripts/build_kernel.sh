#!/usr/bin/env bash
# scripts/build_kernel.sh
set -euo pipefail

ENABLE_NOMOUNT=${ENABLE_NOMOUNT:-false}
ENABLE_NET_OPTS=${ENABLE_NET_OPTS:-false}
ENABLE_ADIOS=${ENABLE_ADIOS:-false}
ENABLE_NTSYNC=${ENABLE_NTSYNC:-false}
ENABLE_FS_OPTS=${ENABLE_FS_OPTS:-false}
USE_NEUTRON_CLANG=${USE_NEUTRON_CLANG:-false}
BASE_VER=${BASE_VER:-5.10}

if [ "$BASE_VER" != "5.10" ]; then
    echo "[-] Error: This builder is locked to kernel 5.10 (android12-5.10-lts). Got BASE_VER=${BASE_VER}." >&2
    exit 1
fi

echo "=== Initializing Execution Engine (Kernel ${BASE_VER} / android12-5.10-lts) ==="

cd kernel_workspace
mkdir -p ../out out/dist

# Format exact UTC timestamp string (e.g. "Thu Sep  3 03:59:00 UTC 2026")
BUILD_TIMESTAMP="$(LC_ALL=C date -u -d "@${OFFICIAL_DATE}" '+%a %b %e %H:%M:%S UTC %Y')"
echo ">>> Target Build Timestamp: ${BUILD_TIMESTAMP}"
echo ">>> Target Release Suffix : -g${OFFICIAL_HASH}"

echo ">>> Hard-stamping release suffix and timestamp into Kleaf & Kbuild scripts (BASE_VER=${BASE_VER})..."

# 1. Release Suffix (-g<hash>-ab<id>) for 5.10 Kbuild
if [ -f "common/scripts/setlocalversion" ]; then
    sed -i 's/echo "\$res"/res="${res%%-g*}"; res="${res%-maybe-dirty}"; res="${res%-dirty}"; echo "${res}-g'"${OFFICIAL_HASH}"'"/g' common/scripts/setlocalversion
    sed -i 's/echo "\${res}"/res="${res%%-g*}"; res="${res%-maybe-dirty}"; res="${res%-dirty}"; echo "${res}-g'"${OFFICIAL_HASH}"'"/g' common/scripts/setlocalversion
    echo "  -> Patched setlocalversion tail for $BASE_VER:"
    tail -n 3 common/scripts/setlocalversion || true
fi

# 2. Build Timestamp (uname -v): common/init/Makefile & mkcompile_h (5.10 uses mkcompile_h)
if [ -f "common/init/Makefile" ] && grep -q "^build-timestamp =" common/init/Makefile; then
    sed -i "s|^build-timestamp = .*|build-timestamp = ${BUILD_TIMESTAMP}|g" common/init/Makefile
    echo "  -> Patched common/init/Makefile:"
    grep -n "build-timestamp =" common/init/Makefile || true
elif [ -f "common/scripts/mkcompile_h" ]; then
    sed -i "s|TIMESTAMP=\$KBUILD_BUILD_TIMESTAMP|TIMESTAMP=\"${BUILD_TIMESTAMP}\"|g" common/scripts/mkcompile_h
    sed -i "s|TIMESTAMP=\`date\`|TIMESTAMP=\"${BUILD_TIMESTAMP}\"|g" common/scripts/mkcompile_h
    echo "  -> Patched common/scripts/mkcompile_h for $BASE_VER"
fi

echo ">>> Marking repo as clean (sanitizes all custom configuration & source modifications)..."
# Dynamically safeguards all modifications 
git -C common ls-files -m | xargs -r git -C common update-index --assume-unchanged

# Build method: 5.10 uses the legacy Hermetic Make build.sh orchestrator
echo ">>> Legacy Hermetic Make ecosystem detected (5.10 / android12-5.10-lts)..."

mkdir -p out/dist
export DIST_DIR="out/dist"

# Export standard environment variables for legacy build.sh
export KERNEL_DIR="common"
export BUILD_CONFIG="common/build.config.gki.aarch64"
export SOURCE_DATE_EPOCH="$OFFICIAL_DATE"
export KBUILD_BUILD_TIMESTAMP="$BUILD_TIMESTAMP"

# Inject official hash and Make overrides
export EXTRA_LINUX_VERSION="-g${OFFICIAL_HASH}"

# Run the legacy orchestration script
if [ -f "build/build.sh" ]; then
    echo "[+] Invoking build/build.sh..."
    if [ "$USE_NEUTRON_CLANG" = "true" ]; then
        # Neutron Clang 24 crashes on host tools under the legacy hermetic
        # --sysroot HOSTCFLAGS; build host tools with system GCC instead.
        # Kernel targets still use Neutron Clang via LLVM=1 (CC=clang).
        bash build/build.sh HOSTCC=gcc HOSTCXX=g++ HOSTCFLAGS= HOSTLDFLAGS=
    else
        bash build/build.sh
    fi
else
    echo "[-] ERROR: Legacy build/build.sh orchestrator not found!" >&2
    exit 1
fi

IMAGE_PATH="$(find out/dist -type f -name 'Image' -print -quit)"
if [ -z "${IMAGE_PATH}" ] || [ ! -f "${IMAGE_PATH}" ]; then
  echo "[-] No compilation Image produced!" >&2
  exit 1
fi

echo ">>> Selected Image: ${IMAGE_PATH}"

cp -f "${IMAGE_PATH}" ../out/Image

echo ">>> Extracting kernel runtime version string..."
# Try matching the standard format first, then fall back to a looser grep for legacy banners
KERNEL_VERSION_STRING=$(strings ../out/Image | grep -E "Linux version [0-9]" | head -n 1 || true)

if [ -z "$KERNEL_VERSION_STRING" ]; then
    KERNEL_VERSION_STRING=$(strings ../out/Image | grep -i "Linux version" | head -n 1 || true)
fi

if [ -n "$KERNEL_VERSION_STRING" ]; then
    echo "    $KERNEL_VERSION_STRING"
else
    echo "    [!] Notice: Could not read raw banner string directly from compiled Image binary."
fi

# --- DYNAMIC KCONFIG VALIDATION REPORT ---
if [ "$ENABLE_NOMOUNT" = "true" ] || [ "$ENABLE_NET_OPTS" = "true" ] || [ "$ENABLE_ADIOS" = "true" ] || [ "$ENABLE_NTSYNC" = "true" ] || [ "$ENABLE_FS_OPTS" = "true" ]; then
    echo "::group::Custom Kconfig Integration Report"
    echo ""
    echo "=============================================="
    echo " CUSTOM KCONFIG VALIDATION REPORT             "
    echo "=============================================="

    FRAGMENT_FILE="../tools/custom_combined.fragment"
    
    if [ ! -f "$FRAGMENT_FILE" ]; then
        echo "[-] Notice: tools/custom.fragment not found. Skipping validation."
    else
        # Locate the definitive compiled configuration source
        CONFIG_SRC=""
        if [ -f "out/dist/config.gz" ]; then
            CONFIG_SRC="out/dist/config.gz"
        elif [ -f "out/dist/.config" ]; then
            CONFIG_SRC="out/dist/.config"
        else
            CONFIG_SRC=$(find out/ -type f \( -name "config.gz" -o -name ".config" \) 2>/dev/null | head -n 1 || true)
        fi

        if [ -z "$CONFIG_SRC" ]; then
            echo "[!] WARN: Could not locate compiled kernel configuration target."
        else
            echo ">>> Extracting definitions from: $CONFIG_SRC"
            echo "----------------------------------------------"
            
            # Extract requested configs from fragment, ignoring comments and empty lines
            REQUESTED_CONFIGS=$(grep -E '^CONFIG_' "$FRAGMENT_FILE" | cut -d'=' -f1 || true)
            
            if [ -z "$REQUESTED_CONFIGS" ]; then
                echo "  [-] No active custom configs found in fragment."
            else
                for CFG in $REQUESTED_CONFIGS; do
                    # Search compiled config for the requested variable
                    if [[ "$CONFIG_SRC" == *.gz ]]; then
                        VAL=$(zgrep -E "^${CFG}=" "$CONFIG_SRC" | cut -d'=' -f2 || true)
                    else
                        VAL=$(grep -E "^${CFG}=" "$CONFIG_SRC" | cut -d'=' -f2 || true)
                    fi

                    # Print clean validation status
                    if [ "$VAL" = "y" ]; then
                        printf "  [ PASS ] %-40s = %s\n" "$CFG" "$VAL"
                    elif [ "$VAL" = "m" ]; then
                        printf "  [ WARN ] %-40s = %s (Module)\n" "$CFG" "$VAL"
                    else
                        printf "  [ DROP ] %-40s = MISSING/OVERRIDDEN\n" "$CFG"
                    fi
                done
            fi
        fi
    fi

    echo "=============================================="
    echo "::endgroup::"
fi

cd ..
echo ">>> Build execution loop completed"
