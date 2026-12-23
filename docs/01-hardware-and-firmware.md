# 01 · 硬件确认与固件选型

## 硬件确认

通过 XMiR-Patcher 在解锁 SSH 后读取的原厂信息（脱敏后）：

- 型号：Redmi AX3000，型号标识 `RA81`
- 平台：Qualcomm IPQ5000/IPQ5018 + QCN6122
- 内存：256MB RAM（NSS 固件下 Linux 可见约 163MB，原因见 06 文档）
- 闪存：128MB NAND，原厂双系统槽：
  - `mtd18` = `rootfs`（36MB）
  - `mtd19` = `rootfs_1`（36MB）
  - `mtd20` = `overlay`（约 31MB）
- 原厂固件版本：`1.0.68`
- 已通过 XMiR-Patcher 解锁 SSH，`uart_en=1`、`boot_wait=on` 等调试参数已开启（解锁步骤见 [02-backup-and-flash.md](02-backup-and-flash.md)）

原厂分区布局（关键项，尺寸为十六进制）：

| MTD | 偏移 | 大小 | 名称 |
| --- | --- | --- | --- |
| mtd1 | 0x00080000 | 0x00080000 | 0:MIBIB |
| mtd10 | 0x00480000 | 0x00080000 | 0:APPSBLENV |
| mtd11 | 0x00500000 | 0x00140000 | 0:APPSBL |
| mtd12 | 0x00640000 | 0x00140000 | 0:APPSBL_1 |
| mtd13 | 0x00780000 | 0x00100000 | 0:ART（只读，Wi-Fi 校准） |
| mtd15 | 0x00900000 | 0x00080000 | bdata |
| mtd18 | 0x00A80000 | 0x02400000 | rootfs |
| mtd19 | 0x02E80000 | 0x02400000 | rootfs_1 |
| mtd20 | 0x05280000 | 0x01F00000 | overlay |

## 官方 OpenWrt / ImmortalWrt 主线为什么不能直接用

在固件选择器里找不到 RA81：OpenWrt main 与 ImmortalWrt master 的 `target/linux/qualcommax/image/ipq50xx.mk` 收录了 Xiaomi AX6000、Redmi AX5400 等，但没有 Redmi AX3000（RA81）。RA81 能刷的是社区分支或第三方构建。

## 候选固件对比

| 项目 | 特点 | 结论 |
| --- | --- | --- |
| `zcop/immortalwrt` NSS beta R6 | Linux 6.18.60 + NSS 12.2；有线/Wi-Fi NSS 硬件加速、PPPoE、VLAN/QinQ、WAN QoS；LuCI + 主题；提供 factory.ubi，可直接写原厂双槽 | **采用** |
| `kuncy7/openwrt-nss-edma` | 2026-12 仍在更新；NSS 跑在上游 stmmac + DSA 上，不依赖 qca-nss-dp/ssdk；提供 `xiaomi_cr8806` 与 `redmi-ax3000-ubootmod` sysupgrade 镜像 | 更激进、安装更麻烦（需要先有 OpenWrt 或大分区 U-Boot，默认无 LuCI），未采用 |
| `kmiit/Redmi_AX3000_immortalwrt` / `cljy86/...` | 普通 ImmortalWrt 构建，带 LuCI 中文，factory.ubi 可直刷；**无 NSS 硬件加速** | 备用/求稳方案 |
| `hzyitc/openwrt-redmi-ax3000` | RA81 移植鼻祖，源码有更新但 Release 固件停留在 2024 年，旧 OpenWrt 21.02/23.05，无 NSS NAT | 参考/救砖，不建议当主力 |

## 采用的固件信息

- 仓库：<https://github.com/zcop/immortalwrt>
- Release：`v26-ipq50xx-20261127-nss-beta-r6`（2026-11-27）
- 设备：`redmi_ax3000_nss`
- 内核：Linux 6.18.60
- NSS：12.2（`nss-firmware-ipq50xx`，LOW NSS 内存配置，ath11k 256MiB profile）
- 默认 LAN：`192.168.2.1/24`
- 默认登录：`root`，空密码
- 首次启动默认 Wi-Fi：`ImmortalWrt`（开放，无密码，2.4G/5G 同名；首次启动脚本还会把 5G 设成 149 信道 / HE160）

下载文件与校验值（**本仓库不包含二进制**，请从 Release 下载后自行校验）：

| 文件 | 用途 | SHA256 |
| --- | --- | --- |
| `immortalwrt-nss-beta-2026.11.27-r6-r0+43994-61c3505670-qualcommax-ipq50xx-redmi_ax3000_nss-squashfs-factory.ubi` | 原厂分区首次刷入 | `8fb1c266bc2172e7d56f690bb4bf5e9f3089d5cebf99afe9c1841c0e72cca500` |
| `immortalwrt-nss-beta-2026.11.27-r6-r0+43994-61c3505670-qualcommax-ipq50xx-redmi_ax3000_nss-squashfs-sysupgrade.bin` | 以后在 LuCI 内升级 | `9f7f5d74547d3d844e78f08b8e50ca3a74b02f3b618d17fe27b4e8a29a31f42e` |

> 该版本为 beta：NSS/QinQ 属于实验性增强，作者文档说明 AX3000/QCA8337 的日常使用基线已验证，但不等同于长期稳定性认证。正式使用前请保留原厂槽与分区备份。
