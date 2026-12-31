# GKI 5.10 Kernel Builder CI
### (Pure GKI 2.0 — locked to `common-android12-5.10-lts`)

This repository is a GitHub Actions CI pipeline for compiling custom GKI **kernel 5.10** kernels from the AOSP `android12-5.10-lts` manifest branch.

The target is fixed: the workflow always syncs `common-android12-5.10-lts` and builds the legacy Hermetic Make `5.10` kernel (`build/build.sh`). Kernel versions other than `5.10` are intentionally not supported.

## ⚙️ Features
* **Fixed Target:** Kernel `5.10` on manifest branch `common-android12-5.10-lts` only.
* **Multiple Root Managers:** Native integration support for `KernelSU-Next`, `SukiSU-Nova`, `BakaSU`, and `KernelSU`.
* **Automatic KPM Injection (SukiSU-Nova):** Extracts `kpimg`, compiles `kptools` from source, and patches the compiled kernel `Image` for KernelPatch Module (KPM) support.
* **Smart Stock Isolation:** Select `Stock` to build from a pristine Google source tree without root source code — ideal for APatch or Magisk users who want custom Kconfigs or network tweaks baked in.
* **Three Build Channels:** Build from verified, safe forks by default (`stable`), pull bleeding-edge upstream commits on demand (`dynamic`), or build kernel root without SuSFS (`main`).
* **SuSFS Integration:** Automated common-side SuSFS patching (`gki-android12-5.10-dev`) and rejection handling for 5.10.
* **NoMount VFS:** Pulls the latest NoMount kernel source, compiles it into the kernel, and bundles the matching flashable `NoMount-KSU-Module` artifact.
* **Network Optimizations:** One-click injection of BBR congestion control, CAKE queuing, TCP FastOpen, and ECN, along with `5.10` user patches.
* **ADIOS I/O Scheduler (Optional):** Applies a validated ADIOS `3.3.0` backport for kernel `5.10` and builds it in as `CONFIG_MQ_IOSCHED_ADIOS=y`. Optionally enables it as the default scheduler via `CONFIG_MQ_IOSCHED_DEFAULT_ADIOS=y`.
* **NTSync (Optional):** Backports the upstream Linux `6.14` NTSync driver to `5.10` (`/dev/ntsync`) and builds it in as `CONFIG_NTSYNC=y` for Windows NT synchronization primitives (Wine/Proton).
* **EROFS & Ext4 Optimizations (Optional):** Backports Linux `7.3` / `android18-7.3` EROFS ACL-cache and ext4 `ext4_mb_prefetch()` optimizations to `5.10`, and pins the EROFS/Ext4 GKI performance configs.
* **Security Hardening (Always On):** Applies WildKernels' ptrace `ptrace_message` leak fix and Unicode normalization bypass / font leak fix, and integrates Baseband Guard (`CONFIG_BBG=y`) for partition protection.
* **Root/Kernel Stealth (Always On):** Hides `/dev/socket/adbd` and `jdwp-control` sockets from app UIDs, disables SUSFS logging, pins `CONFIG_KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS=y` + `CONFIG_SECURITY_DMESG_RESTRICT=y` (block unprivileged `dmesg`), and hardens `scripts/kallsyms.c` so Clang/ThinLTO-suffixed KSU/SUSFS symbols stay hidden.
* **Neutron Clang KMI Compatibility (Always On):** Keeps `__stack_chk_guard` exported on arm64 5.10 when `CONFIG_STACKPROTECTOR_PER_TASK` is auto-enabled by Neutron Clang 24, preserving stock GKI KMI symbol list.
* **Generic Memory & F2FS Boost (Always On):** arm64 `memcpy` prefetch, `clear_page` 16B alignment, scalar `memcmp`, 64B kernfs stack buffer, lower `vfs_cache_pressure`, faster `int_sqrt`; F2FS ATGC + GC_MERGE by default, `min_fsync_blocks=20`, congestion timeout 6ms, GC urgent sleep 50ms.
* **FPS / Frame-Drop Optimization (Always On):** PELT half-life 32→16ms (faster utilization ramp for 60/90/120Hz), `sched_migration_cost=0`, reduced needless task migrations, Bytedance idle-CPU scan order, and `-O3` on scheduler hotpaths + EROFS.
* **Modern ZRAM Compression (Always On):** Backports upstream **ZSTD 1.5.7** (replacing the legacy 1.4.x `lib/zstd` in 5.10) plus **LZ4K / LZ4KD** crypto compressors, all built-in (`=y`) to keep stock GKI KMI and `modules.order` intact. ZSTD's compression level is tunable at runtime via `/sys/module/zstd/parameters/compression_level` (default `3`); the stock ZRAM default compressor and vendor `zram.ko` remain unchanged.
* **BBRv3 TCP Congestion Control (Always On):** KABI-safe backport of **BBRv3** + TCP PLB to `5.10` (fatalcoder524's `android12-5.10` backport with `__GENKSYMS__` placeholders so vendor TCP symbols keep their exact layouts), built-in and set as the default congestion control (`bbr3`).
* **Custom `uname` Identity:** Optionally override the kernel release suffix (`uname -r`) and build timestamp (`uname -v`), or leave blank to preserve the official Google kernel commit hash and timestamp.
* **Flexible Packaging:** Outputs a ready-to-flash `AnyKernel3` (AK3) zip by default. Supply a direct full OTA ZIP URL to extract the stock `boot.img`, swap in the compiled `Image` with `magiskboot`, and package both the repacked `boot.img` and an AK3 zip.

---

## 🛠️ How to Use

### 1. Enable GitHub Actions
In your forked repository, navigate to the **Actions** tab and click **"I understand my workflows, go ahead and enable them"**.

### 2. Add Your Custom Files (Optional)
If you want to customize the build beyond the workflow toggles, place your files in these directories before triggering a run:
* **Custom Kconfigs:** Edit or uncomment flags in `tools/net_opts.fragment` (e.g., `CONFIG_TCP_CONG_BBR=y`).
* **User Patches:** Drop `.patch` files into `tools/user_patches/` (applied when **Inject Network Optimizations** is enabled). Patches prefixed with `5.10-` apply to this branch; unprefixed patches apply generically.
* **User Source:** Drop raw driver files or source overrides into `tools/user_source/` (injected into `common/` when **Inject nomount VFS module** or **Inject Network Optimizations** is enabled). *(Note: NoMount source files are fetched automatically when NoMount is enabled.)*

### 3. Trigger a Build
1. On the **Actions** tab, select **Universal GKI Kernel Builder CI** from the left sidebar.
2. Click the **Run workflow** dropdown on the right side of the screen.
3. Configure your build parameters:

| Parameter | Description |
| :--- | :--- |
| **Build Channel** | Choose `stable` (default — verified fork branches with SuSFS), `dynamic` (bleeding-edge upstream commits with SuSFS), or `main` (kernel root without SuSFS). |
| **Build Name** | A custom label for the workflow run and OTA-repacked artifact zip (e.g., `Pixel_5_5.10`). |
| **Root Environment** | Choose `KernelSU-Next`, `SukiSU-Nova`, `BakaSU`, `KernelSU`, or `Stock`. |
| **Integrate Root Manager and SUSFS?** | Enabled by default. Injects the selected root manager and SuSFS *(ignored when `Stock` is selected; select the `main` channel to integrate root without SuSFS)*. |
| **Inject Network Optimizations (BBR, CAKE, FastOpen, ECN)** | Enables network optimization configs, injects `tools/user_source/`, and applies matching patches from `tools/user_patches/`. |
| **Inject ADIOS I/O Scheduler** | Applies `tools/adios/adios_5.10.patch` (ADIOS `3.3.0` 5.10 backport) and builds ADIOS as a built-in I/O scheduler (`CONFIG_MQ_IOSCHED_ADIOS=y`). Disabled by default. |
| **Set ADIOS as default I/O scheduler** | Additionally sets ADIOS as the default MQ I/O scheduler (`CONFIG_MQ_IOSCHED_DEFAULT_ADIOS=y`). Requires **Inject ADIOS I/O Scheduler** to be enabled. |
| **Inject NTSync** | Applies `tools/ntsync/ntsync_5.10.patch` (upstream `6.14` NTSync backport) and builds `/dev/ntsync` in as `CONFIG_NTSYNC=y`. Disabled by default. |
| **Inject EROFS & Ext4 Optimizations** | Applies `tools/fs_opts/fs_erofs_ext4_5.10.patch` (Linux `7.3` / `android18-7.3` EROFS + ext4 optimizations backported to `5.10`) and pins `tools/fs_opts.fragment`. Disabled by default. |
| **Inject nomount VFS module** | Fetches the latest NoMount kernel source, compiles it into the kernel, and downloads the latest `NoMount-KSU-Module` release artifact. |
| **Full OTA ZIP URL (Optional)** | Leave blank to output a standalone `AnyKernel3` zip (`<RootManager>-5.10-AK3`). Provide a direct full OTA ZIP URL to output a repacked `boot.img`, an AK3 zip, and `repack_metadata.txt`. |
| **Custom `uname -r` (Optional)** | Override the kernel release hash/build suffix (e.g., `5.10.276-android12-11-g9dd05ae3a1de-ab16261587`). Leave blank to use the synced Google commit hash. |
| **Custom `uname -v` (Optional)** | Override the kernel build timestamp using a `uname -v` string (e.g., `#1 SMP PREEMPT Thu Sep  3 03:59:00 UTC 2026`) or Unix epoch. Leave blank to use the synced Google commit date. |
| **Fast Build Defaults** | Uses **Neutron Clang** (latest Clang 24 release) for both host tools and kernel, GKI-compatible ThinLTO (CFI kept), `-j8` make parallelism, `-j12` repo sync, compressed/time-bounded API downloads, and skips OTA validation when the OTA URL is blank. |

4. Click **Run workflow**.

### 4. Download Your Artifacts
Once the workflow completes, scroll to the **Artifacts** section at the bottom of the run summary page:
* **Kernel Artifact:** Either `<RootManager>-5.10-AK3` (standalone AnyKernel3 zip) or `<BuildName>` (containing the repacked `boot.img`, AK3 zip, and `repack_metadata.txt` when an OTA URL is provided).
* **Manager APK (`<RootManager>-Manager`):** The matching Manager APK for your chosen root environment.
* **NoMount Module (`NoMount-KSU-Module`):** Included whenever NoMount VFS is enabled.

Download your artifacts, flash via Kernel Flasher, custom recovery, or fastboot, and enjoy!
