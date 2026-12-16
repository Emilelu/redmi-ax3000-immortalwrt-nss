# 03 · 首次启动与基础配置

## 默认值（zcop ImmortalWrt NSS R6）

| 项目 | 首次启动默认值 |
| --- | --- |
| Wi-Fi SSID | `ImmortalWrt`（2.4G/5G 同名） |
| Wi-Fi 密码 | 无（开放网络） |
| 管理地址 | `http://192.168.2.1` |
| 用户名 / 密码 | `root` / 空 |
| 5G 默认 | 首次启动脚本设置 country=US、149 信道、HE160 |

> 默认 Wi-Fi 是开放的，只适合首次配置；连上后应立即设置管理员密码并修改 Wi-Fi 加密。新固件不会继承原厂 Wi-Fi 配置。

## 恢复原厂 Wi-Fi 配置

原厂 Wi-Fi 特性：2.4G/5G 同名不同后缀、`psk2+ccmp` 且同时开启 SAE（即 WPA2/WPA3 过渡），Wi-Fi 6 开启，2.4G 原厂 HT40，5G 原厂 HT80。

在 ImmortalWrt 中对应配置：

```sh
uci set wireless.radio0.channel='1'
uci set wireless.radio0.htmode='HE20'
uci set wireless.radio0.country='CN'
uci set wireless.default_radio0.ssid='<WIFI_2G_SSID>'
uci set wireless.default_radio0.key='<WIFI_PASSWORD>'
uci set wireless.default_radio0.encryption='sae-mixed'
uci set wireless.default_radio0.ieee80211w='1'

uci set wireless.radio1.channel='149'
uci set wireless.radio1.htmode='HE80'
uci set wireless.radio1.country='CN'
uci set wireless.default_radio1.ssid='<WIFI_5G_SSID>'
uci set wireless.default_radio1.key='<WIFI_PASSWORD>'
uci set wireless.default_radio1.encryption='sae-mixed'
uci set wireless.default_radio1.ieee80211w='1'

uci commit wireless
wifi reload
```

说明：

- OpenWrt/ImmortalWrt 的 `encryption 'sae-mixed'` 即 WPA2/WPA3 混合（`auth_type=psk-sae`），默认 `ieee80211w=1`（PMF 可选）。
- 日志中可以看到 WPA3 客户端以 `auth_alg=sae` 接入，WPA2 客户端以 `auth_alg=open` + WPA2 四次握手接入，说明混合模式生效。
- 信道/频宽选择依据见 04 文档。

## WAN（PPPoE）

在 LuCI 或 UCI 中配置 WAN 为 PPPoE：

```sh
uci set network.wan.proto='pppoe'
uci set network.wan.device='wan'
uci set network.wan.username='<PPPOE_USER>'
uci set network.wan.password='<PPPOE_PASSWORD>'
uci set network.wan.norelease='1'
uci commit network
```

注意：

- 首次配置 WAN 接口后遇到过“接口一直起不来、重启才好”的情况；重启后 `pppd`/`pppoe-wan` 正常拨号。之后修改 WAN 配置若遇到同样现象，应用后重启一次即可。
- 实测 WAN 物理口为千兆协商（1000Mbps），PPPoE 接口默认 MTU 1492。
- 本次未改 WAN 的 IPv6 自动配置；DHCPv6/RA 仍工作。
- 为 DNS 提速，最终在 dnsmasq 侧固定了国内公共 DNS（见 06 文档），不依赖运营商下发的 DNS。

## 首次联网检查

```sh
ifstatus wan | head -30                  # 看 up / ipv4-address
ip -br link                              # pppoe-wan 存在且 UP
ping -c 3 223.5.5.5                      # 外网连通
nslookup www.baidu.com                   # DNS 解析正常
```

## 静态 DHCP 迁入时机

如果先设置 DHCP 静态租约再改 Wi-Fi，设备重连后会自动拿到新 IP；如果设备之前已有旧租约，可能继续用旧 IP 直到续租或重新连接。出现这种情况时让设备重连一次 Wi-Fi 即可。
