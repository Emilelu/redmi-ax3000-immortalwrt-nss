# 07 · 轻量插件与代理共享

## 已安装并启用的插件

最终 overlay 使用约 3.5MB，剩约 5.5MB；可用内存约 42–44MB。

| 插件 | 安装包 | 配置/作用 |
| --- | --- | --- |
| DDNS | `luci-app-ddns`、`ddns-scripts`、`ddns-scripts-noip` | no-ip.com，模板见 [configs/ddns.example](../configs/ddns.example) |
| UPnP | `luci-app-upnp`、`miniupnpd-nftables` | 启用 UPnP IGD + NAT-PMP/PCP，external_iface 自动解析为 `pppoe-wan`，internal `lan`，`secure_mode=1`，监听 5000/TCP、5351/UDP |
| Web 终端 | `luci-app-ttyd`、`ttyd` | `port=7681`，`interface=@lan`，命令 `/bin/login`（需 root 密码），`check_origin=1`；只监听 `192.168.2.1:7681` |
| 网络唤醒 | `luci-app-wol`、`etherwake` | LuCI 里对局域网设备发送 Wake-on-LAN 魔术包 |
| 自定义命令 | `luci-app-commands` | LuCI 中保存/执行自定义命令 |
| 流量统计 | `luci-app-vnstat2`、`vnstat2` | 监控 `eth0`（WAN 侧）与 `br-lan` |

### UPnP 配置命令

```sh
uci set upnpd.config.enabled=1
uci set upnpd.config.enable_upnp=1
uci set upnpd.config.enable_natpmp=1
uci set upnpd.config.secure_mode=1
uci commit upnpd
/etc/init.d/miniupnpd enable
/etc/init.d/miniupnpd restart
```

### ttyd 配置

默认配置为匿名 section，使用 `uci set "ttyd.@ttyd[0].port=7681"` 而不是 `ttyd.ttyd.port`：

```sh
uci set "ttyd.@ttyd[0].port=7681"
uci set "ttyd.@ttyd[0].check_origin=1"
uci commit ttyd
/etc/init.d/ttyd enable
/etc/init.d/ttyd restart
```

### vnstat2 配置

```sh
uci add_list vnstat.@vnstat[0].interface=eth0
uci add_list vnstat.@vnstat[0].interface=br-lan
uci commit vnstat
/etc/init.d/vnstat enable
/etc/init.d/vnstat restart
```

> 说明：NSS 硬件加速流量是否完整反映在 netdev/vnstat 计数中取决于驱动统计路径；如需精确核对，以 NSS/ECM 的调试统计为准。


### LuCI WoL 插件兼容修复：`network.fetchHostHints is not a function`

**现象**：打开「服务 → Wake on LAN」报 `TypeError: network.fetchHostHints is not a function`。

**原因**：`luci-app-wol`（26.344 附近版本）期望调用 `network.fetchHostHints()`，但当前 ImmortalWrt LuCI 的 `network.js` 只提供 `network.getHostHints()`，返回的是 `Hosts` 对象（提供 `getMACHints()` 方法）。此外，旧 LuCI 标签页/浏览器模块缓存会继续使用已加载的旧 `view.wol` 模块。

**最终修复（三层，全部在路由器上完成）**：

1. 修补 `/www/luci-static/resources/view/wol.js`：
   - `network.fetchHostHints()` → `network.getHostHints()`
   - 渲染主机提示时兼容 `Hosts` 对象与原始 dict：
     ```js
     (hosts && typeof hosts.getMACHints === 'function'
       ? hosts.getMACHints()
       : L.sortedKeys(hosts || {}).map(function(mac) {
           const h = hosts[mac] || {};
           return [mac, h.name || L.toArray(h.ipaddrs || h.ipv4)[0] ||
                         L.toArray(h.ip6addrs || h.ipv6)[0] || null];
         })
     ).forEach(function(h) {
       const mac = h[0], hint = h[1];
       o.value(mac, hint ? '%s (%s)'.format(mac, hint) : mac);
     });
     ```
2. 在 `/www/luci-static/resources/network.js` 中增加兼容垫片，让仍被缓存的旧 `wol.js` 也能工作：
   ```js
   fetchHostHints(){return initNetworkState().then(function(){return _state.hosts;});},
   ```
3. 绕过旧的浏览器模块缓存：
   - 新建 `/www/luci-static/resources/view/wol_fixed.js`（修补后的 `wol.js` 副本）
   - 把 `/usr/share/luci/menu.d/luci-app-wol.json` 的菜单 `action.path` 从 `wol` 改成 `wol_fixed`
   - 删除 `/tmp/luci-indexcache*`

**备份**（都保留在路由器 `/root`，需要回滚时复制回去）：

- `/root/wol.js.bak`
- `/root/network.js.bak`
- `/root/luci-app-wol.json.bak`

**验证**：用无头 Chromium 登录 LuCI 打开 `http://192.168.2.1/cgi-bin/luci/admin/services/wol`，页面标题为 `RA81 | Wake on LAN`，页面正常渲染，无 `pageerror` / TypeError。

**使用注意**：

- 浏览器需要完全关闭旧的 LuCI 标签页后重新打开页面（或 Ctrl+F5 强制刷新）；SPA 页面内单纯点菜单可能继续使用内存里的旧模块。
- 这是插件与 LuCI 基础的 API 版本错位；升级 `luci-app-wol` 或 LuCI 后文件可能被覆盖，若再次报错按上述三步重做即可。

## 为什么不再装更多

这台机器只有：

- 9.5MB overlay（装完上面插件后剩约 5.5MB）
- Linux 可见约 163MB RAM（优化后可用约 42–44MB）
- NSS 需要保留约 96MB 物理内存

因此没有安装：

- AdGuardHome（几十 MB）
- sing-box / mihomo / xray 等完整代理核心（28–63MB 二进制）
- OpenClash / PassWall / HomeProxy（面板 + 核心 + 依赖远超 5.5MB）
- 大规则集广告过滤
- Docker / Samba / 下载器

## 代理共享方案

### 1. 电脑 Clash Verge 直接共享（实测可行）

如果电脑上已经运行 Clash Verge，并且满足：

- `allow-lan: true`
- `bind-address: '*'`
- 混合端口监听所有接口（示例端口 17890）

那么局域网设备可以直接把 HTTP/SOCKS5 代理设为：

```text
<PC_IP>:<MIXED_PORT>
```

实测从路由器访问 `192.168.2.2:17890` 可连（HTTP 400 是代理对根路径的正常响应），且电脑已配置静态 DHCP 租约，IP 稳定。

限制：

- Clash Verge 的 TUN 只接管电脑自身流量，不会代理局域网其他设备；其他设备必须手动设代理或做透明重定向。
- 电脑关机/睡眠/Clash 退出时，只有配置了代理的设备断网；其他直连设备、路由器 NAT/Wi-Fi/DNS 都正常。
- 不要把局域网 DNS 指向电脑的 Clash DNS（如 `192.168.2.2:1053`），否则电脑一关所有设备 DNS 都会断；路由器继续用自己的 dnsmasq 即可。
- Android 很多 App 不遵守系统 Wi-Fi 代理，设置代理后可能打不开；要彻底接管，优先在 Android 本机使用 **Clash Meta for Android / v2rayNG / sing-box** 的 VPN(TUN) 模式，导入同一订阅，不依赖电脑开机。

### 2. 路由器端透明转发（可行但仍是折中）

若坚持路由器端透明代理，可在路由器安装 `redsocks2`（约 128KB），把指定设备的 TCP 流量重定向到电脑 Clash 的 mixed-port。需要额外处理：

- 只对指定 MAC/IP 重定向
- 阻断/处理 UDP 443（QUIC），强制回落 TCP
- DNS/fake-ip：透明重定向后 Clash 看到的是 IP，依赖域名的规则可能失效；要么把重定向设备的 DNS 指到 Clash DNS（电脑关机则 DNS 断），要么接受基于 IP 的规则
- 健康检查脚本：检测不到电脑代理端口时删除重定向规则，回退直连
- 电脑必须保持开机，否则这些设备只能走直连或断网
