# 09 · 救砖与恢复原厂

## 原厂双槽回退

本方案只写 mtd19（原厂 `rootfs_1`），原厂系统仍在 mtd18（`rootfs`），原厂配置仍在独立分区 mtd20（`overlay`）。因此：

- 如果新槽启动失败，U-Boot 的失败计数/回退逻辑可能自动切回 mtd18；切换后原厂 Wi-Fi/PPPoE/DDNS/DHCP 配置仍在。
- 但双槽回退不是 100% 保险：如果新系统卡死且不重启，需要手动断电重启多次；如果 boot 环境异常或误写了 bootloader 分区，则需要 UART/TTL 或 TFTP 恢复。

## 先备好：UART/TTL 连接

### 工具

- USB 转 TTL 模块：**必须 3.3V 电平**（CH340G / CP2102 / FT232RL 推荐；CH341A 只能当 USB-TTL 的 UART 模式使用，它的编程器模式不支持 RA81 的 NAND，不能直接读写 bootloader 闪存）
- 杜邦线/排针（主板右上角 UART 焊盘，可焊 2.54mm 排针，也可用探针/回形针临时接触）
- 十字螺丝刀（拆后盖两颗螺丝）、撬片
- 电脑串口终端：PuTTY / Tera Term，参数 **115200 8N1、无流控**
- 网线、TFTP 工具（Tftpd64）或官方 MIWIFIRepairTool

### 接线

只接 3 根线，**绝对不要接 VCC**：

- USB-TTL GND → 主板 UART GND
- USB-TTL TXD → 主板 UART RXD
- USB-TTL RXD → 主板 UART TXD

主板供电使用原装 12V 电源。先用万用表确认 GND，TX 空闲约 3.3V；CH341A 使用前确认 TX/RX 电平为 3.3V，避免 5V 损坏 SoC。

本机原厂/刷机前已经设置 `uart_en=1`、`boot_wait=on`，U-Boot 启动时会留出中断窗口。

## 方法 A：U-Boot 命令行切回原厂槽

接好 TTL，打开终端，上电时按回车打断 U-Boot，进入命令行后执行：

```text
setenv flag_last_success 0
setenv flag_boot_rootfs 0
setenv flag_ota_reboot 0
setenv flag_try_sys1_failed 0
setenv flag_try_sys2_failed 0
saveenv
reset
```

重启后应回到 mtd18 的原厂系统，原厂配置在 mtd20 保持完整。

> 说明：原厂启动槽是 `rootfs`（mtd18），对应槽位索引 0；若之前改过槽位，请先用 `printenv` 确认 `flag_boot_rootfs` 与 `flag_last_success`。

## 方法 B：官方 MIWIFIRepairTool（TFTP 恢复）

如果 U-Boot 仍能进原厂恢复模式，可不用 TTL：

1. 准备官方 Redmi AX3000 原厂固件（例如 `1.0.68`，本仓库不含固件）
2. 打开 MIWIFIRepairTool，按提示选择固件与网卡
3. 按住 Reset 键上电，直到 system 灯闪烁后等待自动 TFTP 刷写
4. 刷完重启；原厂配置可能需要重新导入备份

## 方法 C：U-Boot + TFTP 重新刷 OpenWrt

PC 网卡设为 `192.168.1.1/24`，网线接 LAN 口，Tftpd64 根目录放 `factory.ubi`，U-Boot 内：

```text
setenv ipaddr 192.168.1.2
setenv serverip 192.168.1.1
tftpboot openwrt-...factory.ubi
```

后续的 `flash rootfs_1` / 环境变量命令可参考 hzyitc/openwrt-redmi-ax3000 仓库的 README。救砖场景下优先使用方法 A 回原厂槽。

## 关键备份提醒

- `mtd13`（ART）包含 Wi-Fi 校准；不要覆盖，除非你确定有可用备份
- `mtd1`（MIBIB）、`mtd11/12`（APPSBL）、`mtd10`（APPSBLENV）不要随意写入
- 刷机脚本不会写这些分区；只有大分区 U-Boot 方案才会改动它们
- 本仓库不包含任何分区备份二进制；请把原始备份保存在离线安全位置
