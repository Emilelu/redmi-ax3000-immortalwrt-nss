# 02 · 备份与刷机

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
