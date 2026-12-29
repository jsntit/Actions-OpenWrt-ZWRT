#!/bin/bash
#
# 基于 Actions-OpenWrt-Pon (for-maym) 适配 fxfall/ZWRT
# File name: diy-part2.sh
# Description: ZWRT DIY script part 2（在 .config 加载之后运行，cwd = ZWRT 根目录）
#
#   1) 时区 Asia/Shanghai (CST-8)
#   2) 默认 LAN 地址 192.168.1.1 -> 10.0.0.1/24
#   3) failsafe 预启动网络同步为 10.0.0.1/24（同步改 image-config.in default + .config）
#   4) 默认 LuCI 语言 zh_cn（固定简体中文，不跟随浏览器；刷机后仍可手动改回）
#

set -euo pipefail

echo "=========================================="
echo "默认值定制：时区 + LAN 地址 + failsafe 地址 + 默认中文 (diy-part2.sh / for-maym)"
echo "=========================================="

CFG="package/base-files/files/bin/config_generate"

# 1. 默认时区 -> CST-8 / Asia/Shanghai
if [ -f "$CFG" ]; then
  sed -i "s|set system\.@system\[-1\]\.timezone=.*|set system.@system[-1].timezone='CST-8'|" "$CFG"
  sed -i "s|set system\.@system\[-1\]\.zonename=.*|set system.@system[-1].zonename='Asia/Shanghai'|" "$CFG"
  sed -i "s|option timezone.*|option timezone 'CST-8'|" "$CFG"
  sed -i "s|option zonename.*|option zonename 'Asia/Shanghai'|" "$CFG"
  if grep -q "CST-8" "$CFG" && grep -q "Asia/Shanghai" "$CFG"; then
    echo "✅ config_generate 默认时区 -> CST-8 / Asia/Shanghai"
  else
    echo "::warning::未在 $CFG 中匹配到时区行，请检查上游结构"
  fi
else
  echo "::warning::未找到 $CFG，跳过时区修改"
fi

# 2. 默认 LAN 地址 -> 10.0.0.1/24
if [ -f "$CFG" ]; then
  sed -i 's|lan) ipad=\${ipaddr:-"192.168.1.1"} ;;|lan) ipad=\${ipaddr:-"10.0.0.1"} ;;|' "$CFG"
  if grep -q 'lan) ipad=\${ipaddr:-"10.0.0.1"}' "$CFG"; then
    echo "✅ config_generate 默认 LAN -> 10.0.0.1/24"
  else
    echo "::error::默认 LAN 地址替换失败，上游 config_generate 结构可能已变"
    grep -n 'lan) ipad' "$CFG" | sed 's/^/::error::  /' || true
    exit 1
  fi
fi

# 3a. 同步 .config 中的 PREINIT 变量（兼容极简 .config 尚未展开时的 upsert）
if [ -f .config ]; then
  sed -i -E '/^CONFIG_TARGET_PREINIT_IP=|^CONFIG_TARGET_PREINIT_BROADCAST=/d' .config
  {
    echo 'CONFIG_TARGET_PREINIT_IP="10.0.0.1"'
    echo 'CONFIG_TARGET_PREINIT_BROADCAST="10.0.0.255"'
  } >> .config
  echo "✅ .config 写入 failsafe 预启动地址 -> 10.0.0.1 / 10.0.0.255"
fi

# 3b. 同步修改 package/base-files/image-config.in 中 PREINIT 的 Kconfig default
#     否则在 PREINITOPT 未启用时，make defconfig 会把不可见符号重置回 192.168.1.1
IMGIN="package/base-files/image-config.in"
if [ -f "$IMGIN" ]; then
  sed -i 's|^\([[:space:]]*default \)"192\.168\.1\.1"$|\1"10.0.0.1"|' "$IMGIN"
  sed -i 's|^\([[:space:]]*default \)"192\.168\.1\.255"$|\1"10.0.0.255"|' "$IMGIN"
  if grep -q 'default "10.0.0.1"' "$IMGIN" && grep -q 'default "10.0.0.255"' "$IMGIN"; then
    echo "✅ image-config.in：PREINIT_IP / PREINIT_BROADCAST default -> 10.0.0.1 / 10.0.0.255"
  else
    echo "::error::$IMGIN 中 PREINIT default 替换失败，上游结构可能已变"
    grep -n 'TARGET_PREINIT_IP\|TARGET_PREINIT_BROADCAST\|default "192\.168' "$IMGIN" | sed 's/^/::error::  /' || true
    exit 1
  fi
else
  echo "::error::未找到 $IMGIN，无法保证 defconfig 后 failsafe 地址为 10.0.0.1"
  exit 1
fi

# 4. 默认 LuCI 语言 -> zh_cn（不跟随浏览器语言；首次开机后仍可在网页端手动切换回 auto/en）
DS_LANG="package/emortal/default-settings/files/99-default-settings"
if [ -f "$DS_LANG" ]; then
  sed -i 's|set luci\.main\.lang="auto"|set luci.main.lang="zh_cn"|g' "$DS_LANG"
  sed -i "s|set luci\.main\.lang='auto'|set luci.main.lang='zh_cn'|g" "$DS_LANG"
  if grep -qE 'set luci\.main\.lang=.zh_cn.' "$DS_LANG"; then
    echo "✅ 99-default-settings 默认语言 -> zh_cn"
  else
    echo "::warning::未在 $DS_LANG 中匹配到 luci.main.lang 行，请检查上游结构"
  fi
else
  echo "::warning::未找到 $DS_LANG，跳过 default-settings 语言修改"
fi

LUCI_CFG="feeds/luci/modules/luci-base/root/etc/config/luci"
if [ -f "$LUCI_CFG" ]; then
  sed -i -E "s|^([[:space:]]*option[[:space:]]+lang[[:space:]]+)'?auto'?|\1'zh_cn'|" "$LUCI_CFG"
  if grep -qE "^[[:space:]]*option[[:space:]]+lang[[:space:]]+'?zh_cn'?" "$LUCI_CFG"; then
    echo "✅ luci-base 默认配置语言 -> zh_cn"
  else
    echo "::warning::未在 $LUCI_CFG 中匹配到 option lang 行，请检查上游结构"
  fi
else
  echo "::warning::未找到 $LUCI_CFG，跳过 luci-base 语言修改"
fi

echo "=========================================="
echo "diy-part2.sh 完成"
echo "=========================================="
