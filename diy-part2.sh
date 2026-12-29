#!/bin/bash
#
# 基于 Actions-OpenWrt-Pon (for-zhangbin) 适配 fxfall/ZWRT
# File name: diy-part2.sh
# Description: ZWRT DIY script part 2（在 .config 加载之后运行，cwd = ZWRT 根目录）
#
#   1) 时区 Asia/Shanghai (CST-8)
#   2) 默认 LuCI 语言 zh_cn（固定简体中文，不跟随浏览器；刷机后仍可手动改回）
#   3) 校验 files/www/iptv.m3u8 是否被带入（只校验，不生成）
#

set -euo pipefail

echo "=========================================="
echo "默认值定制：时区 + 默认中文 + IPTV 列表校验 (diy-part2.sh / for-zhangbin)"
echo "=========================================="

CFG="package/base-files/files/bin/config_generate"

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
  echo "::warning::未找到 $CFG，跳过默认值修改"
fi

# 2. 默认 LuCI 语言 -> zh_cn（不跟随浏览器语言；首次开机后仍可在网页端手动切换回 auto/en）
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

# 3. 校验 IPTV 列表已随 files/ 带入 -> 最终路径 /www/iptv.m3u8
IPTV="files/www/iptv.m3u8"

if [ -f "$IPTV" ]; then
  if head -n 1 "$IPTV" | grep -q '^#EXTM3U'; then
    echo "✅ IPTV 列表已带入: /www/iptv.m3u8 ($(grep -c '^#EXTINF' "$IPTV") 个频道, $(wc -c < "$IPTV") 字节)"
  else
    echo "::error::$IPTV 首行不是 #EXTM3U，文件可能损坏"
    exit 1
  fi
else
  echo "::warning::files/www/iptv.m3u8 不存在，固件将不含 IPTV 列表"
fi

echo "=========================================="
echo "diy-part2.sh 完成"
echo "=========================================="
