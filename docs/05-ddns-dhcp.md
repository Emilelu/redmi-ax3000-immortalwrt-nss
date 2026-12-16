# 05 · DDNS 与静态 DHCP 迁移

## 一、DDNS（no-ip.com）

### 安装的包

```sh
apk update
apk add ddns-scripts ddns-scripts-noip luci-app-ddns
```

安装后占用约 200KB overlay。

### 配置

模板见 [configs/ddns.example](../configs/ddns.example)，关键项：

| 选项 | 值 |
| --- | --- |
| 服务 | `no-ip.com` |
| 域名 | `<DDNS_DOMAIN>` |
| 用户名 | `<DDNS_USERNAME>` |
| 密码 | `<DDNS_PASSWORD>` |
| IP 来源 | `network` / `wan` |
| 协议 | IPv4，`use_ipv6=0`，`use_https=0`（no-ip 的 HTTP 更新 URL） |
| 检查间隔 | 60 分钟 |
| 强制更新 | 3 小时 |

启动与验证：

```sh
/etc/init.d/ddns enable
/etc/init.d/ddns restart
sleep 3
cat /var/run/ddns/noip.dat             # 例如：good <你的公网IP>
nslookup <DDNS_DOMAIN> 223.5.5.5      # 解析应返回当前 WAN IP
```

### 注意：dnsmasq 的 min_cache_ttl

ImmortalWrt 默认 `min_cache_ttl 3600`，会把短 TTL 强制延长到 1 小时；对于 DDNS 或切换 CDN 的域名容易造成旧 IP 缓存过久（参考：<https://github.com/immortalwrt/immortalwrt/issues/1915>）。因此优化时改为 `min_cache_ttl=60`，同时保留 `use_stale_cache=3600` 作为上游故障兜底。

## 二、静态 DHCP 迁移

### 原厂数据来源

- `/etc/config/dhcp` 的 `config host`：dnsmasq 实际加载的 16 条静态租约
- `/etc/config/macbind`：35 条 MAC/IP 绑定（26 个不同 IP，含重复/历史 MAC）
- `/data/etc/xqDb` 的 `DEVICE_INFO`：设备名来源（字段 `MAC / ONAME / NICKNAME / COMPANY / OWNNERID`）
- 最终由用户手动整理 CSV，删除了 6 条不需要的租约，保留 10 条，并调整了部分 IP 与设备名

### 迁移步骤

1. 在 [configs/dhcp_static_hosts.example](../configs/dhcp_static_hosts.example) 模板中替换成自己的 MAC / IP / 设备名
2. 追加到路由器 `/etc/config/dhcp` 末尾（先确认没有旧的 `config host` 段）：

```sh
cat /tmp/dhcp_hosts.conf >> /etc/config/dhcp
/etc/init.d/dnsmasq restart
```

3. 验证 dnsmasq 运行配置：

```sh
grep -c '^dhcp-host=' /var/etc/dnsmasq.conf.*
# 应为自己的条数（本次为 10）
```

4. 注意网段：原厂静态 IP 在 `192.168.31.0/24`，ImmortalWrt 默认 LAN 是 `192.168.2.1/24`。本方案保持默认 LAN，所以把所有静态 IP 第三段改为 `2`（如 `<旧IP>` → `192.168.2.x`）。
5. DHCP 动态池为 `192.168.2.100–249`；`192.168.2.253` / `.254` 在池外，`.2`–`.22` 也在池外，`192.168.2.109` 等落在池内的地址由 dnsmasq 静态租约优先分配。

### 设备名与旧租约

- dnsmasq 的 `option name` 会作为租约主机名显示，建议用合法主机名（空格/引号/括号替换为连字符；重名设备加 `-2` 后缀）。
- 设备如果还持有迁移前的旧租约（例如 iOS 设备），重连一次 Wi-Fi 或等续租后才会拿到新静态 IP；dnsmasq 日志里会看到 `DHCPNAK ... static lease available` 后重新 DHCPDISCOVER/DHCPACK。
