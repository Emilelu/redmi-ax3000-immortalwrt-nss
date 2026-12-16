# 08 · 方案决策与被放弃的选项

## ShellClash

**结论：不装。**

- ShellClash 脚本本身不大，但要下载 Clash/Mihomo 内核和 GeoIP/GeoSite 规则；内核常驻内存通常 40–100MB，规则越多越高。
- 本机 overlay 仅剩约 5.5MB，内存可用约 42MB，且 NSS 已将约 96MB 物理内存保留给 Wi-Fi/NSS；安装/运行容易 OOM，并影响 dnsmasq/pppd 稳定性。
- 代理流量会绕过 NSS 硬件加速，改由 CPU 处理；且 ShellClash 对 apk + fw4/nftables 新架构兼容性不如传统 iptables 固件。

## NaiLink（slobys/NaiLink）

**结论：不装，当前硬件/内核不满足。**

- 官方文档要求：现代 LuCI、Linux 5.17+、dae 需要 eBPF/JIT 和可用 BTF。
- 本机内核 6.18.60 满足版本，但 `/sys/kernel/btf/vmlinux` 不存在（缺少 BTF）；安装器官方备用 BTF 只提供 OpenWrt 25.12.6 的 rockchip-armv8 / x86-64，不匹配 zcop 自定义 qualcommax 内核。
- 空间：运行程序本体约 52–57MiB；最小 ARM64 APK 约 21.3MiB（压缩），sing-box/mihomo 内核另需 13–30MiB；overlay 仅 9.5MB（剩约 5.5MB）。
- 内存：42MB 可用无法承受 dae/sing-box/mihomo + 规则库 + LuCI 面板同时运行；且 dae 依赖 BTF/eBPF 内核能力。
- 结论：需要 x86_64/ARM64 软路由或至少几十 GB 磁盘、更大内存的常开设备，RA81 不适合。

## SmartDNS

**结论：没必要，未安装。**

- 包大小：`smartdns` 557KB + `luci-app-smartdns` 47KB，闪存放得下。
- 但它是额外守护进程 + 额外缓存层；默认/开大缓存和规则会占几 MB 到十几 MB。
- 当前 dnsmasq 已固定国内低延迟公共 DNS（223.5.5.5 / 223.6.6.6 / 119.29.29.29），缓存 2000 条，`min_cache_ttl=60`，`use_stale_cache=3600`；普通家用场景体感差异很小。
- 多上游并发测速/DoH/DoT 才体现价值；如果只想要加密 DNS，更轻的方案是 `https-dns-proxy`。

## 大分区 U-Boot

**结论：未采用。**

- 优点：合并两个 36MB 系统槽与 31MB overlay，可得到约 80–120MB 大 rootfs，装更多插件。
- 代价：需写 `MIBIB/APPSBL/APPSBL_1`，区分 M79/M81 主板，失去原厂双槽回退，必须刷对应布局的固件。
- 它只解决 flash，不解决 RAM（NSS 保留区不变）；本机当前内存已经足够运行轻量插件，没必要冒变砖风险。

## 为什么选 zcop NSS R6 而不是其他分支

- zcop 提供 `factory.ubi`，可直接在原厂双槽布局上刷写（双槽回退保留）。
- 自带 LuCI、NSS 硬件加速、Wi-Fi NSS、PPPoE/VLAN/QinQ、WAN QoS。
- kuncy7/openwrt-nss-edma 更偏上游 stmmac 栈，但没有 factory 镜像，且 RA81 需要 ubootmod 或先有 OpenWrt；对新手不友好。
- kmiit/cljy86 等普通 ImmortalWrt 无 NSS，性能不及；hzyitc 发布固件过旧。

## 2.4G 为什么不强行 40MHz

- 2.4G 40MHz（如 1+5）会覆盖信道 3–9 的拥挤区域，扫描时看到 6 信道有 33 个 BSS；hostapd 也会因 OBSS 自动回落到 20MHz。
- 固定 HE20 更稳定；2.4G 主要服务 IoT/远距离设备。
