# Actions-OpenWrt-ZWRT

基于 [Actions-OpenWrt-Pon](https://github.com/jsntit/Actions-OpenWrt-Pon) 框架改造，用 GitHub Actions 编译 **[fxfall/ZWRT](https://github.com/fxfall/ZWRT)**（ImmortalWrt `v25.12.1` + Linux 7.3）的中兴 **ZX279133 / ZX279132** 路由与 10G PON 光猫固件，默认机型为 **STAR SG350H**（`star_sg350h`）。

源码、feeds、NPU/PON 驱动与机型定义全部来自上游 `fxfall/ZWRT`，本仓库负责「选机型 → 工具链复用 → 编译 → 校验产物 → 自动发 Release」。

> **源码分支默认用 `next`（当前主线，Linux 7.3.10）**。上游 `master` 是旧线（Linux 7.3.8）：它没有 Syzygy 双 UBI 模板，`zte_g7615` 等 ZX279132 机型编出来的 `root` 是裸 SquashFS，刷进 `prod-single-104` 设备后内核找不到 `ubi0:rootfs`，会一直无法启动。工作流已在克隆源码和校验产物两处做了硬拦截。

| Workflow | 作用 | 使用场景 |
|---|---|---|
| **Toolchain Builder** | 单独编译 `tools/` 与交叉工具链并写入缓存（约 20~40 分钟） | 首次编译前，或上游升级 GCC / 修改 `toolchain/` 时先跑一次 |
| **ZWRT Builder** | 编译指定机型固件并发布到 GitHub Release | 平时编固件都走这个（默认自动复用工具链缓存） |
| **Update Checker** | 每 6 小时检查 `fxfall/ZWRT` 是否有新提交（仅提醒，不自动消耗构建时长） | 自动运行 / 手动检查 |

---

## 分支说明（与 `Actions-OpenWrt-Pon` 三分支结构一致）

| 分支 | 定位 | 包含插件 / 定制项 | 默认 LAN / Failsafe |
|---|---|---|---|
| `main` | **纯净基线** | 仅 ZWRT 上游默认套件（NPU / PON / SQM / SEC / LuCI 中文 + Design 主题） | `192.168.1.1/24` |
| `for-zhangbin` | **定制版（含集客 AC & IPTV 列表）** | `frpc`、`zerotier`、`homeproxy`（`sing-box-tiny`）、`gecoosac`（集客 AC）、`luci-app-zte-iptv`、内嵌 `/www/iptv.m3u8`、`rtp2httpd`、`KMS（vlmcsd）` | `192.168.1.1/24` |
| `for-maym` | **定制版（含 Tailscale & 改网段）** | `homeproxy`（`sing-box-tiny`）、`whzhni1/luci-app-tailscale`、`luci-app-zte-iptv` | **`10.0.0.1/24`**（含 failsafe 同步校验） |

> 工具链缓存按分支继承默认分支（`main`）：在 `main` 上跑过一次 **Toolchain Builder** 后，`main`、`for-zhangbin`、`for-maym` 三个分支编译任意中兴机型时都会自动命中同一份工具链缓存。

---

## 快速开始

### 1. 首次使用（推荐先预编工具链）
1. 打开 **Actions** → 左侧选择 **Toolchain Builder** → 点击 **Run workflow**（在默认分支 `main` 上运行）。
2. 等待完成，工具链会以指纹 `zwrt-toolchain-v3-<fingerprint>` 存入仓库缓存。

### 2. 编译固件（如 STAR SG350H）
1. 打开 **Actions** → 左侧选择 **ZWRT Builder** → 点击 **Run workflow**，按需选择：
   - **source**：`fxfall/ZWRT`（上游）或 `fork`（`jsntit/ZWRT`）
   - **branch**：源码分支，默认 **`next`**（当前主线；⚠ 不要用 `master` 旧线编 ZX279132/Syzygy 机型）
   - **profile**：下拉选择目标机型（默认 **`star_sg350h`**；选 `all` 可一次编译当前分支全部机型；`zx279132` 机型已单独列在最上方）
   - **profile_custom**：上游新增机型但下拉里还没有时，直接填 `Device/` 名称覆盖下拉选择
   - **build_initramfs**：默认 `true`，同时生成 `initramfs.itb` 内存引导镜像与 `squashfs-sysupgrade.bin`（`zte_g7615` / `zte_g7715v5` 始终强制开启）
   - **wifi_driver**：无 Wi-Fi 机型（如 SG350H / HX5-9saLite / F7005MV3）保持 `default`；`next` 主线已统一开源 `mt76`（`mtwifi` 已从上游移除，选它会直接报错）
   - **reuse_toolchain**：默认 `true`（自动命中缓存跳过工具链编译）
   - **upload_release**：默认 `true`（自动发布到 Releases 并保留最近 3 个版本）
2. 完成后前往 **Releases** 或当次 Run 页面底部 **Artifacts** 下载固件。

> 编完后工作流会自动执行 `校验产物`：Syzygy 双 UBI 机型（`zte_g7615` / `zte_g7615a` / `zte_hx5_fm1pro` / `cmdc_hx5-fm1pro`）会检查 tar 里 `kernel` 是 FIT、`root` 是 `UBI#` 容器、kernel ≤ 12 MiB；不满足就直接失败，不会上传也不会发 Release。

---

## 支持机型（与 `fxfall/ZWRT` `next` 主线对齐，target/linux/zte/zx279133 共 38 款）

> 上游只有一个 subtarget `zx279133`，ZX279132 机型也放在这个 target 里（DTS 为 `zx279132-*.dts`）。
> 从 `next` 起，固件文件名会自动把 ZX279132 机型前缀写成 `zx279132`（如 `zwrt-zte-zx279132-zte_g7615-squashfs-sysupgrade.bin`）。

### ZX279132 四核 / Syzygy 双 UBI（4 款，`prod-single-104`：12M kernel + 104M UBI rootfs + 125M rootfs_data）

| Profile 名称 | 设备型号 | 产物要求 |
|---|---|---|
| `zte_g7615` | ZTE ZXHN G7615（联通 / 电信） | `sysupgrade.bin`（FIT kernel + **UBI# root**）+ `initramfs.itb` |
| `zte_g7615a` | ZTE ZXHN G7615A | 同上 |
| `zte_hx5_fm1pro` | ZTE HX5-FM1Pro | 同上 |
| `cmdc_hx5-fm1pro` | CMDC HX5-FM1Pro | 同上 |

### ZX279133 双核 10G PON 光猫 / FTTR（31 款）

`star_sg350h`（默认）、`cmdc_hx5-9salite`、`zte_f7005mv3`、`zte_f7005tv3`、`zte_f7015mv3`、`zte_f7015tv3`、`zte_f7015uv3b`、`zte_f7615mv3`、`zte_f7615mv30`、`zte_f7615tv3`、`zte_f7615uv3b`、`zte_g100`、`zte_g100l-cu`、`zte_g100p-17n3-256m`、`zte_g100s-17n3`、`zte_g1615-cmcc`、`zte_g7606v6`、`zte_g7611v2`、`zte_g7615av5`、`zte_g7615v2`、`zte_g7715v5`、`skyworth_sk-d840l`、`skyworth_sk-d840n`、`skyworth_sk-d841n`、`skyworth_sk-d847n`、`skyworth_sk-d849l`、`skyworth_sk-d849n-cu`、`star_sg651h`、`star_sg659hz`、`cmdc_dcmg150`、`cmcc_fxm6000`

> 部分机型上游仅产出 `initramfs.itb`（无 `sysupgrade.bin`），属正常；详见上游 [README 机型适配状态](https://github.com/fxfall/ZWRT/blob/next/README.md)。

### 路由器（3 款，不含 PON 套件）

`zte_zxslc-sr1010`、`zte_zxslc-sr1010-max`、`zte_zxslc-sr7420`

> 刷机前请务必阅读上游对应的 TTL 刷机教程与分区红线：[`fxfall/ZWRT/docs/`](https://github.com/fxfall/ZWRT/tree/next/docs)（G7615 见 [`ttl-flash-g7615.md`](https://github.com/fxfall/ZWRT/blob/next/docs/flashing/ttl-flash-g7615.md)）。

---

## 目录说明

| 路径 | 作用 |
|---|---|
| `.github/workflows/openwrt-builder.yml` | **ZWRT Builder**：拉源码 → 校验机型/分支 → 工具链/下载缓存 → 编译 → 校验产物 → 发 Release |
| `.github/workflows/toolchain-builder.yml` | **Toolchain Builder**：独立编译 `tools/` + 交叉工具链并写入缓存 |
| `.github/workflows/update-checker.yml` | **Update Checker**：定时检查 `fxfall/ZWRT` 上游新提交 |
| `.github/actions/build-env/action.yml` | Ubuntu 24.04 编译环境准备（含 `clang`/`lld`/`llvm`/`zstd` 等 ZWRT 依赖） |
| `.github/scripts/toolchain-fingerprint.sh` | 工具链指纹算法（双 workflow 共用，保证 cache key 一致） |
| `.github/required-packages.txt` | 关键包硬校验清单（`defconfig` 后若被静默剔除则立刻报错终止） |
| `.github/scripts/verify-artifacts.py` | 产物格式硬校验：Syzygy 机型必须是 FIT kernel + `UBI#` root，且 kernel ≤ 12 MiB |
| `configs/zx279133.config` | 最小标准基准配置（也可新建 `configs/<profile>.config` 做单机型专属配置） |
| `configs/extra.config` | 可选附加包配置（如 `luci-app-zte-iptv`、`luci-app-prism`、`dae` 等，取消注释即可生效） |
| `diy-part1.sh` | 按需拉取第三方额外插件（默认全关） |
| `diy-part2.sh` | 仅将默认时区改为 `Asia/Shanghai (CST-8)`，其余保持上游默认 |

---

## 致谢

- [fxfall/ZWRT](https://github.com/fxfall/ZWRT) —— 中兴 ZX279133 / ZX279132 ImmortalWrt 源码与驱动
- [Actions-OpenWrt-Pon](https://github.com/jsntit/Actions-OpenWrt-Pon) / [P3TERX/Actions-OpenWrt](https://github.com/P3TERX/Actions-OpenWrt) —— GitHub Actions 编译与工具链缓存框架

## License

[MIT](./LICENSE)
