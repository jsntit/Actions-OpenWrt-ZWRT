#!/bin/bash
#
# 基于 Actions-OpenWrt-Pon (for-zhangbin) 适配 fxfall/ZWRT
# File name: diy-part1.sh
# Description: ZWRT DIY script part 1（在 feeds update 之前运行，cwd = ZWRT 根目录）
#
# 本分支（for-zhangbin）插件组合：
#   - feeds 自带：luci-app-frpc / frpc、luci-app-zerotier / zerotier、
#                 luci-app-homeproxy / sing-box-tiny
#   - ZWRT 仓库内置：luci-app-zte-iptv（替代 ponwrt 的 luci-app-iptv）
#   - 本脚本拉取：gecoosac + luci-app-gecoosac（集客 AC 控制器 JS 增强版）
#

set -o pipefail

echo "=========================================="
echo "拉取可选插件 (diy-part1.sh / for-zhangbin)"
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

ADD_GECOOSAC=true      # gecoosac + luci-app-gecoosac：集客 AC 控制器（JS 增强版）
ADD_HOMEPROXY=false    # 默认使用 ZWRT feeds 自带的 luci-app-homeproxy
ADD_PASSWALL2=false
ADD_OPENCLASH=false
ADD_MOSDNS=false
ADD_LUCKY=false
ADD_RTP2HTTPD=true      # rtp2httpd（官方 openwrt-support，使用 pinned Makefile.versioned）
ADD_KMS=true            # vlmcsd + luci-app-vlmcsd（KMS 服务器）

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
# KMS（vlmcsd + luci-app-vlmcsd，gaoderby/luci-app-kms feed）
# ---------------------------------------------------------
if [ "$ADD_KMS" = "true" ]; then
  KMS_TMP="$(mktemp -d)/kms"
  if clone https://github.com/gaoderby/luci-app-kms "$KMS_TMP" main && \
     [ -f "$KMS_TMP/package/network/vlmcsd/Makefile" ] && \
     [ -f "$KMS_TMP/luci/applications/luci-app-vlmcsd/Makefile" ]; then
    rm -rf "$PKG_DIR/vlmcsd" "$PKG_DIR/luci-app-vlmcsd"
    cp -r "$KMS_TMP/package/network/vlmcsd" "$PKG_DIR/vlmcsd"
    cp -r "$KMS_TMP/luci/applications/luci-app-vlmcsd" "$PKG_DIR/luci-app-vlmcsd"
    echo "✅ 已展平: vlmcsd + luci-app-vlmcsd"
  else
    echo "::error::KMS 拉取失败或仓库结构变化"
    rm -rf "$(dirname "$KMS_TMP")"
    exit 1
  fi
  rm -rf "$(dirname "$KMS_TMP")"
fi

# ---------------------------------------------------------
# gecoosac（集客 AC 控制器，laipeng668 JS 增强版）
# ZWRT zx279133 同样是 aarch64_cortex-a53 -> ac_linux_arm64
# ---------------------------------------------------------
if [ "$ADD_GECOOSAC" = "true" ]; then
  GECO_TMP="$(mktemp -d)/gecoosac"
  if clone https://github.com/laipeng668/luci-app-gecoosac "$GECO_TMP" main      && [ -f "$GECO_TMP/gecoosac/Makefile" ]      && [ -f "$GECO_TMP/luci-app-gecoosac/Makefile" ]      && [ -f "$GECO_TMP/LICENSE" ]; then
    rm -rf "$PKG_DIR/gecoosac" "$PKG_DIR/luci-app-gecoosac"
    cp -r "$GECO_TMP/gecoosac" "$PKG_DIR/"
    cp -r "$GECO_TMP/luci-app-gecoosac" "$PKG_DIR/"

    # 展平后把 ../LICENSE 改为 $(CURDIR)/LICENSE，防止 Build/Prepare 找不到 LICENSE
    cp -f "$GECO_TMP/LICENSE" "$PKG_DIR/gecoosac/LICENSE"
    sed -i 's|\.\./LICENSE|$(CURDIR)/LICENSE|' "$PKG_DIR/gecoosac/Makefile"
    if grep -q '\.\./LICENSE' "$PKG_DIR/gecoosac/Makefile"; then
      echo "::error::gecoosac Makefile 里的 ../LICENSE 没替换成功，上游结构可能变了"
      exit 1
    fi
    echo "   gecoosac 版本: $(grep -m1 '^PKG_VERSION' "$PKG_DIR/gecoosac/Makefile" 2>/dev/null)"
  else
    echo "::error::gecoosac 拉取失败或仓库结构变化"
    exit 1
  fi
  rm -rf "$(dirname "$GECO_TMP")"
fi

if [ "$ADD_RTP2HTTPD" = "true" ]; then
  for d in rtp2httpd luci-app-rtp2httpd; do
    if [ ! -f "$PKG_DIR/$d/Makefile" ]; then
      echo "::error::$d 未拉到，config 里的 =y 会被 defconfig 剔除"
      exit 1
    fi
  done
fi

if [ "$ADD_KMS" = "true" ]; then
  for d in vlmcsd luci-app-vlmcsd; do
    if [ ! -f "$PKG_DIR/$d/Makefile" ]; then
      echo "::error::$d 未拉到，config 里的 =y 会被 defconfig 剔除"
      exit 1
    fi
  done
fi

if [ "$ADD_GECOOSAC" = "true" ]; then
  for d in gecoosac luci-app-gecoosac; do
    if [ ! -f "$PKG_DIR/$d/Makefile" ]; then
      echo "::error::$d 未拉到，config 里的 =y 会被 defconfig 剔除"
      exit 1
    fi
  done
fi

echo "=========================================="
echo "diy-part1.sh 完成"
echo "=========================================="
