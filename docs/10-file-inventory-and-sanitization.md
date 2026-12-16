# 10 · 原始产物清单与脱敏说明

## 折腾过程中产生的本地文件

| 路径/文件 | 内容 | 是否收入仓库 |
| --- | --- | --- |
| `full_info.txt` | XMiR-Patcher 采集的设备信息（含序列号、Wi-Fi/管理密码等） | 否，含敏感信息 |
| `outdir/` | XMiR-Patcher 导出的原厂信息与部分分区/ NVRAM 备份 | 否，含敏感信息 |
| `router_backup_20261216/` | 原厂配置备份（wireless/network/dhcp/ddns/macbind/nvram） | 否，仅生成脱敏示例 |
| `router_backup_20261216/partitions/` | mtd0–17、mtd21 分区备份（含 ART/MIBIB/APPSBL） | 否，二进制且敏感 |
| `firmware/zcop_nss_r6/` | zcop NSS R6 factory/sysupgrade 镜像、刷机脚本、准备说明 | 仅收入脱敏后的脚本与文档；固件按官方链接自行下载 |
| `firmware/stock_1.0.68/` | 原厂 1.0.68 恢复固件 | 否，二进制可从官方获取 |
| `router_config_summary.txt` | 原厂配置可读摘要 | 否，仅化用为文档 |
| `dhcp_static_backup.txt` / `dhcp_static_final.txt` / `dhcp_static_editable.csv` | 原厂静态 DHCP 清单及整理后的最终列表 | 否，含真实 MAC/设备名；仓库仅含匿名模板 |
| `dhcp_static_immortalwrt.config` | 最终 10 条静态租约配置 | 否，含真实 MAC；仓库仅含匿名示例 |
| `xqDb` | 原厂设备数据库（含设备名与 MAC） | 否，含敏感信息 |
| `router_optimized_20261217.tar` | 优化后 `/etc/config`、`/etc/sysctl.conf`、`/etc/TZ` 快照 | 否，含账号/密钥 |
| `router_optimized_packages_20261217.txt` | apk 包清单 | 否（包名已整理到文档） |
| 扫描输出 `/tmp/scan24.txt`、`/tmp/scan5g.txt` | 邻区 Wi-Fi 扫描结果 | 否，仅保留统计结论 |
| `flash_zcop_nss_r6.sh` / `flash_zcop_nss_r6_run.sh` | 刷机脚本 | 是，收入 `scripts/`（仅公开的固件哈希/检查逻辑，无密钥） |
| `wifi-scan.sh` | 扫描辅助脚本（由扫描命令整理） | 是 |

## 已脱敏/移除的信息

仓库中不包含以下真实信息：

- 路由器管理密码、Wi-Fi SSID/密码
- PPPoE 宽带账号与密码
- DDNS 域名、用户名、密码（模板中为 `<DDNS_*>` 占位符）
- 设备序列号、miot key、NVRAM 完整内容
- 原厂/最终静态 DHCP 的真实 MAC、真实设备名、真实主机名
- 任何真实手机/电脑 MAC 地址
- 固件二进制、分区备份、NVRAM 备份、xqDb 数据库

所有配置示例中的 `<...>` 占位符需要替换成自己的值后再使用。

## 参考链接

- zcop ImmortalWrt：<https://github.com/zcop/immortalwrt>
- zcop NSS 特性矩阵：<https://github.com/zcop/immortalwrt/blob/master/docs/nss-feature-matrix.md>
- zcop AX3000 QinQ/NSS 文档：<https://github.com/zcop/immortalwrt/blob/master/docs/ax3000/qinq-bringup.md>
- hzyitc 开源移植：<https://github.com/hzyitc/openwrt-redmi-ax3000>
- kuncy7 NSS：<https://github.com/kuncy7/openwrt-nss-edma>
- ImmortalWrt dnsmasq min_cache_ttl issue：<https://github.com/immortalwrt/immortalwrt/issues/1915>
- NaiLink：<https://github.com/slobys/NaiLink>
