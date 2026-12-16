# 06 · 系统优化

## 内存现实：256MB 里 Linux 只看到约 163MB

NSS 固件下 dmesg 显示：

```text
Memory: 164128K/262144K available ... 96376K reserved
```

保留区主要来自：

| 保留区 | 大小 | 用途 |
| --- | --- | --- |
| `wcss@4b000000` | 48MB | Wi-Fi/Q6 固件与缓冲 |
| `memory@40000000` | 16MB | NSS 核心专用 DDR（硬件加速） |
| `tz_apps@4a400000` | 4MB | TrustZone |
| `bootloader` | 2MB | 启动 |
| `sbl` / `smem` / `tz` | 1+1+2MB | 启动/安全 |
| 内核、initrd、其他碎片 | 约 22MB | 内核与内存碎片 |

因此 `MemTotal` 约 166728K；这是 NSS 硬解的内存代价，不是固件“不认识 256MB”。zcop 文档中 AX3000 测试最低可用内存约 28.8MiB，空载默认 `MemAvailable` 约 28MB 属于正常。

## 最终采用的优化

| 项目 | 调整 | 说明 |
| --- | --- | --- |
| 主机名 | `RA81` | 便于识别 |
| 时区 | `CST-8` / `Asia/Shanghai` | 日志、LuCI、DDNS 时间正确 |
| NTP | `ntp.aliyun.com`、`ntp.tencent.com`、`time.ustc.edu.cn`、`cn.pool.ntp.org` | 国内低延迟 |
| DNS 上游 | dnsmasq `noresolv=1`，固定 `223.5.5.5`、`223.6.6.6`、`119.29.29.29` | 绕过运营商 DNS，低延迟 |
| dnsmasq 缓存 | `cachesize 2000`（原 8000），`min_cache_ttl 60`（原 3600） | 省内存 + 避免 DDNS 旧缓存；保留 `use_stale_cache 3600` |
| 内存水位 | `vm.min_free_kbytes=8192`（原 16384），`vm.vfs_cache_pressure=150` | 释放约 8MB 可用内存；不再低于 8192 |
| CPU | 保持 `schedutil`（1.2GHz） | 有 NSS 卸载，空载/轻载足够，无需强制 performance |
| NSS/防火墙 | `flow_offloading=0`、`flow_offloading_hw=0`；`nss_wan_qos` 保持关闭 | 按 zcop 文档由 NSS ECM 接管，避免软件 offload 冲突；不误加上传限速 |
| 2.4G Wi-Fi | 信道 1 / HE20 / CN | 避开拥挤信道 6 |
| 5G Wi-Fi | 信道 149 / HE80 / CN | 非 DFS、无 CAC、邻区最少 |
| `/tmp` | 清理旧固件和扫描临时文件 | 释放 tmpfs 内存 |

调整后观测值：`MemAvailable` 从约 28MB 提升到约 42–44MB；overlay 装完插件后约剩 5.5MB。

## 为什么 min_cache_ttl 从 3600 改成 60

- dnsmasq 的 `min-cache-ttl` 本意是“把短 TTL 延长到至少 N 秒”，dnsmasq 官方文档明确说一般不建议人为延长 TTL。
- ImmortalWrt 默认 3600 会带来 DDNS 更新后旧 IP 仍被缓存、CDN 调度变慢等问题（见 issue #1915）。
- 设为 60 既避免 0/极短 TTL 的抖动，又不会长期锁死旧记录；同时保留 `use_stale_cache=3600`，上游故障时可返回旧缓存。

## 为什么保留 fullcone 与关闭 flow_offloading

- zcop 构建的 ROM 默认 `flow_offloading=1`、`flow_offloading_hw=1`、`fullcone=1`；该 Release 首次启动后把 Linux flow offloading 置为 0，由 NSS/ECM 负责硬件加速；继续保存为 0 即可。
- `fullcone=1` 是 zcop 默认设置，对游戏/NAT 类型友好；实测 357Mbps 下载、52Mbps 上传时 NSS ECM 加速计数工作正常，因此保留。
- 没有启用 `nss_wan_qos`（默认 disabled），避免在未确认宽带实际上传上限前把上传限速。

## 配置持久化

- `/etc/sysctl.conf` 追加了 `vm.min_free_kbytes=8192` 与 `vm.vfs_cache_pressure=150`。OpenWrt 的 `/etc/init.d/sysctl` 启动时会先应用默认值，再加载 `/etc/sysctl.d/*.conf` 和 `/etc/sysctl.conf`，所以写在 `/etc/sysctl.conf` 可以覆盖启动默认值。
- 时区通过 `uci system` 设置，再写 `/etc/TZ` 为 `CST-8`；重启后由系统配置重新生成。
- 所有 UCI 配置已 commit；本仓库提供的示例模板均在 `configs/` 下。
