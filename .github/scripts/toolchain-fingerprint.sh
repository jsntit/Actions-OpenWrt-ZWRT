#!/usr/bin/env bash
#
# 计算工具链指纹
#
# ⚠ 这个脚本被两个 workflow 共用：
#     .github/workflows/toolchain-builder.yml   （独立编工具链）
#     .github/workflows/openwrt-builder.yml     （编固件）
#   两边必须用同一份算法，否则 cache key 对不上，工具链永远命中不了。
#   —— 所以千万不要把这段逻辑复制进 yml 里，只改这里。
#
# 用法：toolchain-fingerprint.sh <openwrt 源码目录>
#
# 输出：
#   stdout          key=value（便于本地调试）
#   $GITHUB_OUTPUT  若已设置，额外写入 fingerprint=（供 workflow 取用）
#

set -euo pipefail

TOPDIR="${1:-.}"

if [ ! -d "$TOPDIR" ]; then
	echo "::error::目录不存在: $TOPDIR" >&2
	exit 1
fi
cd "$TOPDIR"

if [ ! -f .config ]; then
	echo "::error::$TOPDIR/.config 不存在，无法计算工具链指纹（需要先 make defconfig）" >&2
	exit 1
fi

# ---------------------------------------------------------------
# 1) 决定性的工具链参数
# ---------------------------------------------------------------
get_cfg() {
	grep -E "^CONFIG_${1}=" .config | head -1 | cut -d'"' -f2
}

GCCV=$(get_cfg GCC_VERSION)
BINV=$(get_cfg BINUTILS_VERSION)
LIBC=$(get_cfg LIBC)
SUFFIX=$(get_cfg TARGET_SUFFIX)

for pair in "GCC_VERSION=$GCCV" "BINUTILS_VERSION=$BINV" "LIBC=$LIBC"; do
	if [ -z "${pair#*=}" ]; then
		echo "::error::${pair%%=*} 为空（.config 可能没生成好，或用了不完整的配置）" >&2
		exit 1
	fi
done

BUILDER=$(head -1 toolchain/build_version 2>/dev/null | tr -d '[:space:]')
BUILDER=${BUILDER:-0}

# ---------------------------------------------------------------
# 2) toolchain/ 目录内容指纹
# ---------------------------------------------------------------
if [ -d toolchain ]; then
	TREE_HASH=$(find toolchain -type f ! -path '*/.*' \
		! -name '*.orig' ! -name '*.rej' ! -name '*~' \
		-exec md5sum {} + | awk '{print $1}' | LC_ALL=C sort | md5sum | cut -c1-16)
else
	echo "::error::$TOPDIR/toolchain 目录不存在" >&2
	exit 1
fi

if [ -z "$TREE_HASH" ]; then
	echo "::error::toolchain/ 目录哈希计算失败" >&2
	exit 1
fi

# ---------------------------------------------------------------
# 3) 拼指纹（不含具体机型与可选包，全部 zx279133 机型共用同一份缓存）
# ---------------------------------------------------------------
FPRINT="${GCCV}-${BINV}-${LIBC}-${BUILDER}-${TREE_HASH}"

ARCH=$(get_cfg ARCH)
CPU=$(get_cfg CPU_TYPE)

echo "gcc=${GCCV} binutils=${BINV} libc=${LIBC} build_version=${BUILDER}"
echo "toolchain 目录哈希=${TREE_HASH}"
echo "工具链目录名=toolchain-${ARCH}_${CPU}_gcc-${GCCV}_${LIBC}"
echo "指纹=${FPRINT}"

if [ -n "${GITHUB_OUTPUT:-}" ]; then
	echo "fingerprint=${FPRINT}" >>"$GITHUB_OUTPUT"
fi
