#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
校验 ZWRT 构建产物（sysupgrade.bin）的格式是否与目标分区布局匹配。

背景：
  fxfall/ZWRT 有两个源码线：
    - master（旧线，Linux 7.3.8）：zte_g7615 走 Device/zte-xgpon-onu-nand-ubi，
      IMAGE := sysupgrade-tar，tar 里的 root 是“裸 SquashFS”（以 hsqs 开头）。
    - next（当前主线，Linux 7.3.10）：zte_g7615 / zte_g7615a / zte_hx5_fm1pro /
      cmdc_hx5-fm1pro 走 Device/zte-zx279132-onu-syzygy（prod-single-104：
      12M FIT kernel + 104M 单卷 UBI rootfs + 125M rootfs_data），
      IMAGE := ubinize-rootfs-tar，tar 里的 root 必须是 UBI 容器（以 UBI# 开头）。

  把旧线（裸 SquashFS root）产物刷进 Syzygy 设备，内核找不到 ubi0:rootfs，
  会一直无法启动。因此这里在发布前硬校验，不匹配就直接失败。

用法：
  verify-artifacts.py <固件输出目录>
"""

import glob
import os
import sys
import tarfile

# 必须使用 Syzygy 双 UBI（prod-single-104）布局的机型（按 CONTROL 里的 BOARD 匹配）
SYZYGY_BOARDS = {
    "zte_g7615",
    "zte_g7615a",
    "zte_hx5_fm1pro",
    "cmdc_hx5-fm1pro",
}
# Syzygy kernel 槽位上限（12 MiB）
SYZYGY_KERNEL_LIMIT = 12 * 1024 * 1024

# 常见镜像魔数（十六进制）
MAGIC = {
    "d00dfeed": "FIT",
    "55424923": "UBI#",
    "68737173": "squashfs(hsqs)",
    "27051956": "uImage",
    "1f8b08": "gzip",
}


def describe_magic(raw: bytes) -> str:
    h = raw.hex()
    if h in MAGIC:
        return MAGIC[h]
    # 宽松匹配前缀
    for k, v in MAGIC.items():
        if h.startswith(k):
            return v
    try:
        return "ascii:" + raw.decode("ascii")
    except Exception:
        return "hex:" + h


def inspect_sysupgrade(path: str):
    """返回 dict：board / kernel size / root size / root 魔数 / 错误信息"""
    info = {"file": path, "error": None}
    try:
        t = tarfile.open(path, "r:")
    except Exception as e:
        info["error"] = "不是 tar 格式: %s" % e
        return info

    with t:
        names = t.getnames()
        ctrl = next((n for n in names if n.endswith("/CONTROL")), None)
        root = next((n for n in names if n.endswith("/root") or n.endswith("/root.ubi")), None)
        kern = next((n for n in names if n.endswith("/kernel")), None)
        if not (ctrl and root and kern):
            info["error"] = "tar 缺少必要成员（CONTROL/kernel/root），实际成员: %s" % names
            return info

        board = ""
        txt = t.extractfile(ctrl).read().decode("utf-8", "replace")
        for line in txt.splitlines():
            if line.startswith("BOARD="):
                board = line.split("=", 1)[1].strip()
        info["board"] = board
        info["kernel_size"] = t.getmember(kern).size
        info["root_size"] = t.getmember(root).size
        khead = t.extractfile(kern).read(8)
        rhead = t.extractfile(root).read(8)
        info["kernel_magic"] = describe_magic(khead)
        info["root_magic"] = describe_magic(rhead)
        info["kernel_is_fit"] = khead[:4].hex() == "d00dfeed"
        info["root_is_ubi"] = rhead[:4] == b"UBI#"
        info["kernel_name"] = os.path.basename(kern)
        info["root_name"] = os.path.basename(root)
        return info


def main() -> int:
    out_dir = sys.argv[1] if len(sys.argv) > 1 else "."
    files = sorted(glob.glob(os.path.join(out_dir, "*-sysupgrade.bin")))
    if not files:
        print("::notice::目录 %s 里没有 sysupgrade.bin（该机型/源码分支可能仅产出 initramfs.itb）" % out_dir)
        return 0

    fail = False
    for path in files:
        name = os.path.basename(path)
        print("=== 检查 %s (%d 字节) ===" % (name, os.path.getsize(path)))
        info = inspect_sysupgrade(path)
        if info.get("error"):
            print("::error::%s %s" % (name, info["error"]))
            fail = True
            continue

        board = info.get("board", "")
        ks = info["kernel_size"]
        rs = info["root_size"]
        print("  BOARD=%s" % board)
        print("  kernel: %d B (%.2f MiB)  magic=%s" % (ks, ks / 1048576.0, info["kernel_magic"]))
        print("  root  : %d B (%.2f MiB)  magic=%s  member=%s" % (rs, rs / 1048576.0, info["root_magic"], info["root_name"]))

        bad = False
        if board in SYZYGY_BOARDS:
            if not info["root_is_ubi"]:
                print("::error::%s : %s 是 Syzygy 双 UBI（prod-single-104）机型，root 必须是 UBI 容器（UBI#），实际为 %s"
                      % (name, board, info["root_magic"]))
                print("::error::这通常说明源码用了 master 旧线（旧 nand-ubi 模板 → 裸 SquashFS root），刷入后无法启动！"
                      "请把 workflow 的 branch 设为 next 重新编译。")
                bad = True
            if not info["kernel_is_fit"]:
                print("::error::%s : %s 的 kernel 应为 FIT（d00dfeed），实际为 %s" % (name, board, info["kernel_magic"]))
                bad = True
            if ks > SYZYGY_KERNEL_LIMIT:
                print("::error::%s : kernel %d B 超过 Syzygy 12 MiB 槽位上限（%d B）"
                      % (name, ks, SYZYGY_KERNEL_LIMIT))
                bad = True
            if bad:
                fail = True
            else:
                print("  [OK] %s : Syzygy prod-single-104 校验通过（FIT kernel + UBI# root，尺寸均在槽位内）" % board)
        else:
            # 非 Syzygy 机型：只提示，不做强校验（各机型模板不同）
            print("  说明: %s 不属于 Syzygy 双 UBI 机型，跳过 UBI# 强校验" % board)

    if fail:
        print("::error::产物格式校验失败，已阻止上传与发布：请检查源码分支（Syzygy 机型必须 next）")
        return 1
    print("[OK] 产物格式校验全部通过")
    return 0


if __name__ == "__main__":
    sys.exit(main())
