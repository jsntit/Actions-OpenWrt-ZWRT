#!/bin/bash
#
# 基于 Actions-OpenWrt-Pon 模板改造
# File name: diy-part1.sh
# Description: ZWRT DIY script part 1（在 feeds update 之前运行，cwd = ZWRT 源码根目录）
#
# 说明：
#   fxfall/ZWRT 已经内置了中兴 ZX279133/ZX279132 所需的全部核心套件：
#     - luci-app-zte-pon / luci-app-zte-sqm / luci-app-zte-iptv
#     - luci-app-prism / luci-app-flowproxy / dae / mcfast / luci-app-fwupdate
#   这些内置插件只需在 configs/extra.config 或 configs/<profile>.config 中启用即可，
#   无需在这里拉取。本脚本仅用于按需拉取第三方额外插件。
#

set -o pipefail

echo "=========================================="
echo "拉取可选第三方插件 (diy-part1.sh)"
echo "=========================================="

PKG_DIR="package/custom"
mkdir -p "$PKG_DIR"

clone() {  # clone <url> <dir> [branch]
  local url="$1" dir="$2" br="$3"
  [ -d "$dir" ] && { echo "已存在，跳过: $dir"; return 0; }
  echo "--- git clone $url -> $dir ---"
  if [ -n "$br" ]; then
    git clone --depth 1 -b "$br" "$url" "$dir" 2>&1 | tail -3
  else
    git clone --depth 1 "$url" "$dir" 2>&1 | tail -3
  fi
  if [ -d "$dir" ]; then
    echo "✅ 克隆成功: $dir"
    return 0
  fi
  echo "::error::克隆失败: $url"
  return 1
}

# ---------------------------------------------------------
# 第三方插件开关（默认全关，保持贴近 ZWRT 上游）
#
# ⚠ 开关只决定「是否拉取源码到 package/custom」，
#   还需在 configs/extra.config 或 configs/<profile>.config 里写 =y 才会编进固件。
# ---------------------------------------------------------
ADD_HOMEPROXY=false    # luci-app-homeproxy（immortalwrt/homeproxy）
ADD_PASSWALL2=false    # luci-app-passwall2（UI + openwrt-passwall-packages）
ADD_OPENCLASH=false    # luci-app-openclash（⚠ 依赖 Ruby/Rust，编译耗时较长）
ADD_MOSDNS=false       # luci-app-mosdns（v5）
ADD_LUCKY=false        # luci-app-lucky（DDNS + socat + 反向代理）

if [ "$ADD_HOMEPROXY" = "true" ]; then
  clone https://github.com/immortalwrt/homeproxy "$PKG_DIR/homeproxy" master
fi

if [ "$ADD_PASSWALL2" = "true" ]; then
  clone https://github.com/Openwrt-Passwall/openwrt-passwall2 "$PKG_DIR/openwrt-passwall2" main
  clone https://github.com/xiaorouji/openwrt-passwall-packages "$PKG_DIR/openwrt-passwall-packages" main
fi

if [ "$ADD_OPENCLASH" = "true" ]; then
  echo "::warning::OpenClash 会触发 Ruby/Rust 编译，耗时极长"
  clone https://github.com/vernesong/OpenClash "$PKG_DIR/OpenClash" master
  mv "$PKG_DIR/OpenClash/luci-app-openclash" "$PKG_DIR/luci-app-openclash" 2>/dev/null
  rm -rf "$PKG_DIR/OpenClash"
fi

if [ "$ADD_MOSDNS" = "true" ]; then
  MD_TMP="$(mktemp -d)/mosdns"
  if clone https://github.com/sbwml/luci-app-mosdns "$MD_TMP" v5 \
     && [ -f "$MD_TMP/luci-app-mosdns/Makefile" ]; then
    rm -rf "$PKG_DIR/luci-app-mosdns" "$PKG_DIR/geo2txt"
    cp -r "$MD_TMP/luci-app-mosdns" "$PKG_DIR/"
    if [ -f "$MD_TMP/geo2txt/Makefile" ]; then
      cp -r "$MD_TMP/geo2txt" "$PKG_DIR/"
      echo "✅ 已拷贝: geo2txt（luci-app-mosdns 依赖）"
    fi
    echo "✅ 已拷贝: luci-app-mosdns（本体用 feeds）"
  else
    echo "::error::luci-app-mosdns 拉取失败或结构变化"
  fi
  rm -rf "$MD_TMP"
fi

if [ "$ADD_LUCKY" = "true" ]; then
  clone https://github.com/sirpdboy/luci-app-lucky "$PKG_DIR/luci-app-lucky" main
fi

echo "=========================================="
echo "diy-part1.sh 完成"
echo "=========================================="
