# Redmi AX3000 (RA81) ImmortalWrt NSS 折腾记录

从原厂固件解锁 SSH，到刷入社区 NSS 固件、Wi-Fi 调优、DDNS/DHCP 迁移、内存与 DNS 优化、轻量插件安装，再到排错与救砖的完整记录。

> 硬件：Redmi AX3000（型号 RA81），IPQ5018/IPQ5000 + QCN6122，256MB RAM，128MB NAND  
> 固件：`zcop/immortalwrt` · `v26-ipq50xx-20261127-nss-beta-r6`（Linux 6.18.60，NSS 12.2，2026-11-27）  
> 目标：保留 NSS 硬件加速 + 原厂双槽回退能力，同时补齐 DDNS、静态 DHCP、轻量插件与日常优化

## 最终配置概览

| 项目 | 值 |
| --- | --- |
| LAN 地址 | `192.168.2.1/24` |
| 2.4G Wi-Fi | SSID `<WIFI_2G_SSID>`，信道 1，HE20，CN，WPA2/WPA3 混合（`sae-mixed`） |
| 5G Wi-Fi | SSID `<WIFI_5G_SSID>`，信道 149，HE80，CN，WPA2/WPA3 混合（`sae-mixed`） |
| Wi-Fi 密码 | `<WIFI_PASSWORD>`（两个频段共用） |
| 路由器登录 | `root` / `<ROUTER_PASSWORD>` |
| DNS 上游 | `223.5.5.5`、`223.6.6.6`、`119.29.29.29`（dnsmasq `noresolv=1`） |
| DDNS | no-ip.com，`<DDNS_DOMAIN>`，用户名 `<DDNS_USERNAME>`，密码 `<DDNS_PASSWORD>` |
| 静态 DHCP | 10 条最终租约（示例见 [configs/dhcp_static_hosts.example](configs/dhcp_static_hosts.example)） |
| 主机名/时区 | `RA81` / `Asia/Shanghai (CST-8)` |
| 内存调优 | `vm.min_free_kbytes=8192`，`vm.vfs_cache_pressure=150` |
| 插件 | DDNS、UPnP、ttyd、WoL、Commands、vnstat2 |

## 文档目录

- [01-hardware-and-firmware.md](docs/01-hardware-and-firmware.md)：硬件确认、固件选型与对比
- [02-backup-and-flash.md](docs/02-backup-and-flash.md)：原厂固件解锁 SSH（XMiR-Patcher）、原厂备份、刷机脚本与安全回退
- [03-first-boot.md](docs/03-first-boot.md)：首次启动、默认值、WAN 与 Wi-Fi 恢复
- [04-wifi-tuning.md](docs/04-wifi-tuning.md)：信道扫描、160MHz 限制、Windows 自动重连排查
- [05-ddns-dhcp.md](docs/05-ddns-dhcp.md)：DDNS 与静态 DHCP 迁移
- [06-optimization.md](docs/06-optimization.md)：时区/NTP、DNS、内存与 NSS 优化
- [07-plugins.md](docs/07-plugins.md)：轻量插件与 Clash Verge 共享方案
- [08-decisions-and-rejected-options.md](docs/08-decisions-and-rejected-options.md)：ShellClash、NaiLink、SmartDNS、大分区 U-Boot 等决策
- [09-recovery.md](docs/09-recovery.md)：TTL/UART、TTL 参数、救砖与恢复原厂
- [10-file-inventory-and-sanitization.md](docs/10-file-inventory-and-sanitization.md)：原始产物清单与脱敏说明

## 配置文件模板

- [configs/wireless.example](configs/wireless.example)
- [configs/dhcp_static_hosts.example](configs/dhcp_static_hosts.example)
- [configs/ddns.example](configs/ddns.example)
- [configs/dnsmasq.example](configs/dnsmasq.example)
- [configs/network.example](configs/network.example)
- [configs/sysctl.conf.example](configs/sysctl.conf.example)

## 脚本

- [scripts/flash-zcop-nss-r6.sh](scripts/flash-zcop-nss-r6.sh)：双槽安全刷写脚本（支持 check / run 模式）
- [scripts/flash-zcop-nss-r6-run.sh](scripts/flash-zcop-nss-r6-run.sh)：通过 `start-stop-daemon` 脱离 SSH 执行的包装脚本
- [scripts/wifi-scan.sh](scripts/wifi-scan.sh)：临时停无线并扫描 2.4G/5G 邻区的脚本（会短暂断 Wi-Fi）

> 上传到路由器时请按脚本内引用的路径改名：`scripts/flash-zcop-nss-r6.sh` → `/tmp/flash_zcop_nss_r6.sh`，`scripts/flash-zcop-nss-r6-run.sh` → `/tmp/flash_zcop_nss_r6_run.sh`。

## 脱敏与使用说明

本仓库所有密钥、账号、密码、序列号、MAC 地址和设备名均已替换为占位符或匿名示例；原始固件二进制、分区备份、NVRAM、设备数据库与含明文的备份均**未**提交。详见 [10-file-inventory-and-sanitization.md](docs/10-file-inventory-and-sanitization.md)。

刷机有风险。脚本与配置仅针对 Redmi AX3000（RA81）与 `zcop/immortalwrt` NSS R6 验证过思路，不同硬件版本/固件版本请先阅读对应文档并自行校验。
