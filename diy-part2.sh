#!/bin/bash
#
# 基于 Actions-OpenWrt-Pon 模板改造
# File name: diy-part2.sh
# Description: ZWRT DIY script part 2（在 .config 加载之后运行，cwd = ZWRT 源码根目录）
#
# 本仓库（main 分支）原则：除默认时区外，其余（LAN 地址 / 主机名 / Design 主题 / NPU & PON 默认配置）
# 全部保持 fxfall/ZWRT 上游默认。
#

set -euo pipefail

echo "=========================================="
echo "默认值定制：时区 (diy-part2.sh)"
echo "=========================================="

CFG="package/base-files/files/bin/config_generate"

if [ -f "$CFG" ]; then
  # 兼容 ImmortalWrt 25.12 / ZWRT 的 uci batch 语法以及传统 option 语法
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

echo "=========================================="
echo "diy-part2.sh 完成"
echo "=========================================="
