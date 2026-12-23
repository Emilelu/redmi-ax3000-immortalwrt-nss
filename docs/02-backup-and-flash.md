# 02 · 备份与刷机

## 〇、刷机前：原厂固件解锁 SSH（XMiR-Patcher）

本机原厂固件为 Redmi AX3000（RA81）`1.0.68`，默认没有开启 SSH。刷机、读取分区和备份都依赖 SSH，因此第一步必须先用 [XMiR-Patcher](https://github.com/openwrt-xiaomi/xmir-patcher) 解锁原厂 SSH。

> 原理：XMiR-Patcher 先登录原厂 Web 管理后台，再利用旧固件 API 的命令注入执行临时命令，开启 dropbear，并把 `ssh_en`、`telnet_en`、`uart_en`、`boot_wait` 等写入 `nvram` / `bdata`。只应在自己的路由器与可信局域网内使用，不要把原厂管理口或 SSH 暴露到公网。

### 1. 准备

- 下载 XMiR-Patcher：<https://github.com/openwrt-xiaomi/xmir-patcher>；Windows 直接运行根目录的 `run.bat`（自带 `python/` 环境）
- 电脑接到路由器 LAN 口或原厂 Wi-Fi，确认能访问原厂管理地址 `192.168.31.1`（原厂 LAN 默认 `192.168.31.0/24`）
- 准备原厂 Web 管理后台的管理员密码（工具会提示 `Enter device WEB password:`）
- 如果电脑不在 `192.168.31.0/24` 网段，先把网卡设为同网段静态 IP（例如 `192.168.31.100/24`，网关 `192.168.31.1`）
- 确认路由器仍是原厂固件、尚未升级到修复漏洞的新版本；本机是在 `1.0.68` 上完成解锁的

### 2. 连接并开启临时 SSH

在 XMiR-Patcher 目录运行 `run.bat`，按菜单操作：

1. `1 - Set IP-address`：保持默认 `192.168.31.1`，或填入路由器实际地址
2. `2 - Connect to device (install exploit)`：输入原厂 Web 管理密码；工具会自动登录，并依次尝试 `connect6`（`arn_switch` / `start_binding` / `set_mac_filter` / `datacenter7`）、`connect5`（`smartcontroller`）、`connect7`（`get_icon`）等漏洞
3. 成功后终端会出现类似 `SSH server are activated!`（或兜底方案 `XMiR-SSH server are activated!`）

这一步会在原厂系统里：

- 修改 `/etc/init.d/dropbear` 的 `release` 判断，并执行 `nvram set ssh_en=1`、`boot_wait=on`、`bootdelay=3`
- 临时把 `root` 密码设为 `root`
- 启动 22 端口的 dropbear；若原厂 dropbear 无法启动，会安装 XMiR 自带的 `dropbearmulti` 作为兜底

### 3. 读取设备信息并做原厂备份

仍在 XMiR-Patcher 菜单中：

1. `3 - Read full device info`：生成 `full_info.txt` 与 `outdir/`（分区表、NVRAM、`bdata` 等）
2. `4 - Create full backup`：导出全部分区到 `backups/`；也可以只备份关键分区（`mtd1` MIBIB、`mtd10` APPSBLENV、`mtd11/12` APPSBL、`mtd13` ART、`mtd15` bdata 等）
3. 建议在下一步写 `bdata` 之前先完成备份，保留原厂最原始的分区内容

本机的 `outdir/` 保留了 `full_info.txt`、`mtd_fdt.txt`、`mtd_info.txt`、`nvram.txt`、`mtd15_bdata.bin` 等；完整分区备份（`mtd0`–`mtd17`、`mtd21`）整理在本地 `router_backup_20261216/partitions/`，均不提交仓库（见 10 文档）。

### 4. 安装永久 SSH（写入 bdata）

菜单 `6 - Install permanent SSH`：

- 工具读取 `bdata` 中的 `telnet_en`、`ssh_en`、`uart_en`、`boot_wait`；只要有一项不是 `1`/`on`，就会按内核版本和架构加载 `kmod/xmir_patcher-*.ko`（RA81 为 Linux `4.4.60` PREEMPT `armv7`，对应 `xmir_patcher-4.4-armv7-preempt.ko`），临时把 `bdata` 分区设为可写
- 写入 `bdata set telnet_en=1`、`ssh_en=1`、`uart_en=1`、`boot_wait=on`，然后 `bdata commit`
- 在 `/etc/crontabs/patches/ssh_patch.sh` 放置补丁脚本，并加入 `firewall.auto_ssh_patch` include（原厂系统每次防火墙重载都会确保 SSH 开启）
- 成功时输出 `Ready! The Permanent SSH patch installed.`

完成后 `bdata` / `nvram` 的关键值应类似：

```text
bdata: telnet_en=1 ssh_en=1 uart_en=1 boot_wait=on
nvram: ssh_en=1 boot_wait=on bootdelay=3 bootmenu_delay=5 uart_en=1
```

### 5. 验证并修改 root 密码

```sh
ssh root@192.168.31.1
# 首次密码为 XMiR-Patcher 设置的 root；登录后立即修改
passwd
```

> 这些原厂侧的 `auto_ssh_patch`、`/etc/crontabs/patches` 和 dropbear 配置在刷入 ImmortalWrt 后都不再使用，新固件会生成自己的 `/etc/dropbear`。但 `uart_en=1`、`boot_wait=on` 等已写入 `bdata`/`nvram`，会保留下来，为 [09-recovery.md](09-recovery.md) 的 U-Boot 中断/TTL 救砖提供窗口。

### 6. 如果 Connect 失败

- 确认路由器还是原厂固件、管理地址是 `192.168.31.1`，且输入的是原厂 Web 管理员密码；密码错误会报 `WEB password is not correct!`
- 优先用网线接 LAN 口，并临时关闭电脑上的代理/VPN/Clash TUN，避免 `192.168.31.1` 的流量被代理劫持
- 工具按 `connect6 → connect5 → connect7` 顺序尝试漏洞；若全部失败会提示 `Exploits ... not working!!!`，此时不要继续刷机，先确认固件版本和网络环境

## 一、刷前备份

刷机前至少备份以下内容（全部只读操作）：

### 1. 原厂配置

通过 SSH 导出：

```sh
cat /etc/config/wireless > /tmp/bak_wireless
cat /etc/config/network  > /tmp/bak_network
cat /etc/config/dhcp     > /tmp/bak_dhcp
cat /etc/config/macbind  > /tmp/bak_macbind
cat /etc/config/ddns     > /tmp/bak_ddns
cat /tmp/dhcp.leases     > /tmp/bak_leases
```

说明：

- 原厂 WAN（PPPoE）配置在 `/etc/config/network`。
- `/etc/config/dhcp` 的 `config host` 才是 dnsmasq 实际加载的静态租约；`/etc/config/macbind` 是小米保存的 MAC/IP 绑定表，包含历史/重复 MAC。
- 设备名在 `/data/etc/xqDb`（SQLite，表 `DEVICE_INFO`，字段 `MAC / ONAME / NICKNAME / COMPANY / OWNNERID`）。
- 这些文件含明文密码，不要直接提交到 Git 或发到论坛；本仓库只保留脱敏模板。

### 2. 关键 NAND 分区

至少备份 `mtd0`–`mtd17` 和 `mtd21`（约 11.5MB），其中最重要的是：

- `mtd13` = `0:ART`（Wi-Fi 校准，丢失会导致无线异常）
- `mtd1` = `0:MIBIB`（分区表）
- `mtd10` = `0:APPSBLENV`（U-Boot 环境变量 / NVRAM）
- `mtd11` / `mtd12` = `0:APPSBL` / `0:APPSBL_1`
- `mtd15` = `bdata`

示例（按需 dump 到 `/tmp` 后立即取回本机，避免占满内存）：

```sh
mkdir -p /tmp/pbak
for i in 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 21; do
  nanddump -f /tmp/pbak/mtd${i}.bin /dev/mtd${i} || exit 1
done
# 在 PC 上通过 ssh/scp 取回后，及时清理 /tmp/pbak
```

> 原厂 1.0.68 固件本身也可从官方 CDN 下载作为恢复兜底：`miwifi_ra81_firmware_0c1ca_1.0.68.bin`（约 22.4MB）。本仓库不提交固件文件。

### 3. 原厂系统槽与配置分区

原厂双槽布局：

- 当前系统槽：`rootfs`（mtd18），由 `/proc/cmdline` 中的 `ubi.mtd=rootfs` 可知
- 另一个槽：`rootfs_1`（mtd19），供新固件写入
- 独立配置分区：`overlay`（mtd20），原厂 Wi-Fi/PPPoE/DDNS/DHCP 等配置都在这里

只写 mtd19，不碰 mtd18 与 mtd20，原厂系统和配置都保留。

## 二、刷机脚本

脚本见 [scripts/flash-zcop-nss-r6.sh](../scripts/flash-zcop-nss-r6.sh) 与 [scripts/flash-zcop-nss-r6-run.sh](../scripts/flash-zcop-nss-r6-run.sh)。

### 脚本做了什么

1. 校验 `/tmp/zcop_nss_r6_factory.ubi` 的 MD5
2. 校验 `/proc/mtd` 中 `rootfs` 必须为 `mtd18`、`rootfs_1` 必须为 `mtd19`
3. 从 `/proc/cmdline` 的 `ubi.mtd=` 判断当前槽；并检查 `flag_boot_rootfs`、`flag_last_success` 与当前槽一致
4. 计算目标槽：当前 `rootfs` → 写 `/dev/mtd19`；当前 `rootfs_1` → 写 `/dev/mtd18`
5. `ubiformat <目标> -y -f /tmp/zcop_nss_r6_factory.ubi`
6. 写入 U-Boot/NVRAM 启动标志：
   - `flag_ota_reboot=0`
   - `flag_boot_success=1`
   - `flag_try_sys1_failed=0`
   - `flag_try_sys2_failed=0`
   - `flag_last_success=<目标槽>`
   - `flag_boot_rootfs=<目标槽>`
7. `nvram commit` → `sync` → `reboot`

### 两个实际踩过的坑

- **必须加 `ubiformat -y`**：否则非交互 SSH 下可能卡在确认提示。
- **必须脱离 SSH 执行**：PC 通过 Wi-Fi SSH 连接，写 NAND 时若 Wi-Fi 断开，会话进程可能被终止；因此用：

```sh
start-stop-daemon -S -b -x /tmp/flash_zcop_nss_r6_run.sh
```

包装脚本内容：

```sh
#!/bin/sh
exec /tmp/flash_zcop_nss_r6.sh --run
```

主脚本在 `--run` 模式下把日志写到 `/tmp/flash_zcop_nss_r6.log`，状态写到 `/tmp/flash_zcop_nss_r6.status`。

### 执行步骤

在路由器 SSH 中：

```sh
cd /tmp
# 上传 factory.ubi 与两个脚本到 /tmp 后：
md5sum /tmp/zcop_nss_r6_factory.ubi
# 期望：90f95ed90aadf8137057632396a6b2c2

chmod +x /tmp/flash_zcop_nss_r6.sh /tmp/flash_zcop_nss_r6_run.sh
/tmp/flash_zcop_nss_r6.sh        # check 模式：只检查，不刷写

rm -f /tmp/flash_zcop_nss_r6.status /tmp/flash_zcop_nss_r6.log
start-stop-daemon -S -b -x /tmp/flash_zcop_nss_r6_run.sh

# 轮询状态
cat /tmp/flash_zcop_nss_r6.status
tail -n 20 /tmp/flash_zcop_nss_r6.log
```

状态变为 `done; rebooting` 后路由器会重启；原厂槽与 `overlay` 分区未动。

## 三、为什么只写另一个槽相对安全

- 当前运行槽 mtd18（原厂）保持不变，新固件写入空闲的 mtd19（`rootfs_1`）。
- 原厂配置在独立的 mtd20，不会被覆盖。
- 如果新槽启动失败，U-Boot 的失败计数/回退逻辑会把启动切回原槽（前提是 bootloader 分区没被动过；本脚本不写 MIBIB/APPSBL）。
- 但双槽回退不是绝对保险：如果新系统卡死且不重启，需要手动断电重启多次触发计数回退，或使用 UART/TTL 救砖；详见 09 文档。

## 四、大分区 U-Boot（未采用，仅说明）

社区的大分区 U-Boot（如 qaqal 版本）会改写 `MIBIB/APPSBL/APPSBL_1`，把两个 36MB 系统槽与 31MB overlay 合并成一个大 rootfs（约 80–120MB），方便装大量插件。代价：

- 需要对应主板版本（M79/M81）的文件与分区备份；
- 失去原厂双槽回退；
- 必须刷按大分区布局编译的固件（当前的 zcop factory.ubi 是按原厂双槽布局构建的）；
- 只解决闪存空间，不增加 RAM。

本次为了稳定性与原厂回退能力，未使用大分区。
