# Actions-OpenWrt-ZWRT

基于 [Actions-OpenWrt-Pon](https://github.com/jsntit/Actions-OpenWrt-Pon) 框架改造，用 GitHub Actions 编译 **[fxfall/ZWRT](https://github.com/fxfall/ZWRT)**（ImmortalWrt `v25.12.1` + Linux 7.3）的中兴 **ZX279133 / ZX279132** 路由与 10G PON 光猫固件，默认机型为 **STAR SG350H**（`star_sg350h`）。

源码、feeds、NPU/PON 驱动与机型定义全部来自上游 `fxfall/ZWRT`，本仓库负责「选机型 → 工具链复用 → 编译 → 自动发 Release」。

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
   - **branch**：源码分支，默认 `master`
   - **profile**：下拉选择目标机型（默认 **`star_sg350h`**；选 `all` 可一次编译全部 14 款机型）
   - **profile_custom**：上游新增机型但下拉里还没有时，直接填 `Device/` 名称覆盖下拉选择
   - **build_initramfs**：默认 `true`，同时生成 `initramfs.itb` 内存引导镜像与 `squashfs-sysupgrade.bin`（`zte_g7615` / `zte_g7715v5` 会自动强制开启）
   - **wifi_driver**：无 Wi-Fi 机型（如 SG350H / HX5-9saLite / F7005MV3）保持 `default`；MT7916 Wi-Fi 6 机型可二选一 `mt76`（开源）或 `mtwifi`（MTK 闭源）
   - **reuse_toolchain**：默认 `true`（自动命中缓存跳过工具链编译）
   - **upload_release**：默认 `true`（自动发布到 Releases 并保留最近 3 个版本）
2. 完成后前往 **Releases** 或当次 Run 页面底部 **Artifacts** 下载固件。

---

## 支持机型（与 `fxfall/ZWRT` 对齐，共 14 款）

| 分类 | Profile 名称 | 设备型号 | 备注 |
|---|---|---|---|
| **10G PON 光猫** | `star_sg350h` | STAR SG350H（兼容 SG351 / SG350 v1.1） | **默认机型**，产 `sysupgrade.bin` + `initramfs.itb` |
| **10G PON 光猫** | `cmdc_hx5-9salite` | CMDC HX5-9saLite | 产 `sysupgrade.bin` + `initramfs.itb` |
| **10G PON 光猫** | `zte_f7005mv3` | ZTE ZXHN F7005MV3 | 产 `sysupgrade.bin` + `initramfs.itb` |
| **10G PON 光猫** | `zte_f7015tv3` | ZTE ZXHN F7015TV3 | 产 `sysupgrade.bin` + `initramfs.itb` |
| **10G PON 光猫** | `zte_f7015uv3b` | ZTE ZXHN F7015UV3b | 产 `sysupgrade.bin` + `initramfs.itb` |
| **10G PON 光猫** | `zte_f7615uv3b` | ZTE ZXHN F7615UV3b | Wi-Fi 6 测试机型 |
| **10G PON 光猫** | `zte_g7615` | ZTE ZXHN G7615 | 暂仅产 `initramfs.itb` |
| **10G PON 光猫** | `zte_g7615av5` | ZTE ZXHN G7615AV5 | Wi-Fi 6 测试机型 |
| **10G PON 光猫** | `zte_g7615v2` | ZTE ZXHN G7615V2 | Wi-Fi 6 测试机型 |
| **10G PON 光猫** | `zte_g7715v5` | ZTE ZXHN G7715V5 | Wi-Fi 7 测试，暂仅产 `initramfs.itb` |
| **10G PON 光猫** | `skyworth_sk-d840n` | Skyworth SK-D840N | 产 `sysupgrade.bin` + `initramfs.itb` |
| **10G PON 光猫** | `skyworth_sk-d849n-cu` | Skyworth SK-D849N CU | Wi-Fi 6 测试机型 |
| **路由器** | `zte_zxslc-sr1010` | ZTE ZXSLC SR1010 | 双槽固件切换，不含 PON 包 |
| **路由器** | `zte_zxslc-sr1010-max` | ZTE ZXSLC SR1010 Max | 路由器，不含 PON 包 |

> 刷机前请务必阅读上游对应的 TTL 刷机教程与分区红线：[`fxfall/ZWRT/docs/`](https://github.com/fxfall/ZWRT/tree/master/docs)（SG350H 见 [`ttl-flash-sg350h.md`](https://github.com/fxfall/ZWRT/blob/master/docs/ttl-flash-sg350h.md)）。

---

## 目录说明

| 路径 | 作用 |
|---|---|
| `.github/workflows/openwrt-builder.yml` | **ZWRT Builder**：拉源码 → 校验机型 → 工具链/下载缓存 → 编译 → 发 Release |
| `.github/workflows/toolchain-builder.yml` | **Toolchain Builder**：独立编译 `tools/` + 交叉工具链并写入缓存 |
| `.github/workflows/update-checker.yml` | **Update Checker**：定时检查 `fxfall/ZWRT` 上游新提交 |
| `.github/actions/build-env/action.yml` | Ubuntu 24.04 编译环境准备（含 `clang`/`lld`/`llvm`/`zstd` 等 ZWRT 依赖） |
| `.github/scripts/toolchain-fingerprint.sh` | 工具链指纹算法（双 workflow 共用，保证 cache key 一致） |
| `.github/required-packages.txt` | 关键包硬校验清单（`defconfig` 后若被静默剔除则立刻报错终止） |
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
