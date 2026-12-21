#!/bin/bash
#
# 基于 Actions-OpenWrt-Pon (for-maym) 适配 fxfall/ZWRT
# File name: diy-part1.sh
# Description: ZWRT DIY script part 1（在 feeds update 之前运行，cwd = ZWRT 根目录）
#
# 本分支（for-maym）插件组合：
#   - feeds 自带：luci-app-homeproxy / sing-box-tiny、curl / libcurl
#   - ZWRT 仓库内置：luci-app-zte-iptv（替代 ponwrt 的 luci-app-iptv）
#   - 本脚本拉取：whzhni1/luci-app-tailscale（新版自包含界面 + 在线内核下载器）
#

set -o pipefail

echo "=========================================="
echo "拉取可选插件 (diy-part1.sh / for-maym)"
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

ADD_TAILSCALE_WHZHNI=true   # luci-app-tailscale（whzhni1 新版，自包含 init.d/config/内核下载器）
ADD_HOMEPROXY=false         # 默认使用 ZWRT feeds 自带的 luci-app-homeproxy
ADD_PASSWALL2=false
ADD_OPENCLASH=false
ADD_MOSDNS=false
ADD_LUCKY=false
ADD_RTP2HTTPD=true      # rtp2httpd（官方 openwrt-support，使用 pinned Makefile.versioned）

# ---------------------------------------------------------
# rtp2httpd（组播 RTP/UDP/RTSP 转 HTTP，官方 openwrt-support）
# 使用 Makefile.versioned 固定版本，避免普通 Makefile 依赖 ../.. 源码目录
# ---------------------------------------------------------
if [ "$ADD_RTP2HTTPD" = "true" ]; then
  RTP_TMP="$(mktemp -d)/rtp2httpd"
  if clone https://github.com/stackia/rtp2httpd "$RTP_TMP" main && \
     [ -f "$RTP_TMP/openwrt-support/rtp2httpd/Makefile.versioned" ] && \
     [ -f "$RTP_TMP/openwrt-support/luci-app-rtp2httpd/Makefile.versioned" ]; then
    rm -rf "$PKG_DIR/rtp2httpd" "$PKG_DIR/luci-app-rtp2httpd"
    cp -r "$RTP_TMP/openwrt-support/rtp2httpd" "$PKG_DIR/rtp2httpd"
    cp -r "$RTP_TMP/openwrt-support/luci-app-rtp2httpd" "$PKG_DIR/luci-app-rtp2httpd"
    cp -f "$PKG_DIR/rtp2httpd/Makefile.versioned" "$PKG_DIR/rtp2httpd/Makefile"
    cp -f "$PKG_DIR/luci-app-rtp2httpd/Makefile.versioned" "$PKG_DIR/luci-app-rtp2httpd/Makefile"
    echo "✅ 已展平: rtp2httpd + luci-app-rtp2httpd（pinned Makefile.versioned）"
    grep -m1 '^RELEASE_VERSION' "$PKG_DIR/rtp2httpd/Makefile"
  else
    echo "::error::rtp2httpd 拉取失败或仓库结构变化"
    rm -rf "$(dirname "$RTP_TMP")"
    exit 1
  fi
  rm -rf "$(dirname "$RTP_TMP")"
fi

# ---------------------------------------------------------
# tailscale 管理界面（whzhni1/luci-app-tailscale）
# ⚠ 与 feeds 自带的 tailscale / luci-app-tailscale-community 互斥（/etc/init.d/tailscale 冲突）
# ---------------------------------------------------------
if [ "$ADD_TAILSCALE_WHZHNI" = "true" ]; then
  TS_TMP="$(mktemp -d)/ts"
  if clone https://github.com/whzhni1/luci-app-tailscale "$TS_TMP" main      && [ -f "$TS_TMP/luci-app-tailscale/Makefile" ]; then
    rm -rf "$PKG_DIR/luci-app-tailscale"
    mv "$TS_TMP/luci-app-tailscale" "$PKG_DIR/luci-app-tailscale"
    echo "✅ 已展平: luci-app-tailscale"
    echo "   版本: $(grep -m1 '^PKG_VERSION' "$PKG_DIR/luci-app-tailscale/Makefile" 2>/dev/null)"
  else
    echo "::error::luci-app-tailscale 拉取失败或仓库结构变化"
    rm -rf "$(dirname "$TS_TMP")"
    exit 1
  fi
  rm -rf "$(dirname "$TS_TMP")"
fi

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
  if clone https://github.com/sbwml/luci-app-mosdns "$MD_TMP" v5      && [ -f "$MD_TMP/luci-app-mosdns/Makefile" ]; then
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

if [ "$ADD_RTP2HTTPD" = "true" ]; then
  for d in rtp2httpd luci-app-rtp2httpd; do
    if [ ! -f "$PKG_DIR/$d/Makefile" ]; then
      echo "::error::$d 未拉到，config 里的 =y 会被 defconfig 剔除"
      exit 1
    fi
  done
fi

if [ "$ADD_TAILSCALE_WHZHNI" = "true" ] && [ ! -f "$PKG_DIR/luci-app-tailscale/Makefile" ]; then
  echo "::error::luci-app-tailscale 未拉到（或没展平），config 里的 =y 会被 defconfig 剔除"
  exit 1
fi

echo "=========================================="
echo "diy-part1.sh 完成"
echo "=========================================="
