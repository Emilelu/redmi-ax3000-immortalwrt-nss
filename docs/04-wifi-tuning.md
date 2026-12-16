# 04 · Wi-Fi 调优与信道实测

## 5GHz 在 CN 监管域下的频宽限制

- 5.2GHz 段：信道 36–64（36–48 非 DFS，52–64 为 DFS）。只有连续 8 个 20MHz 信道才能组成 160MHz，因此 **160MHz 只能落在 36–64**（或 100–128 等 DFS 段，但 CN 通常不开放 100–128）。
- 5.8GHz 段：CN 开放 149、153、157、161、165。149–161 只有 4 个连续 20MHz 信道，所以 **最大只能 80MHz**；165 为单独 20MHz。
- 因此在第三方固件中设置 5G `HE160` 时必须使用低信道（如 36–64）；若设置 `149 + HE160`，hostapd 认为组合不合法，5G AP 起不来，表现为 **5G 信号直接消失**。
- 使用 36–64 的 160MHz 时，由于包含 DFS 信道，每次重启/重载 Wi-Fi 需要约 60 秒 CAC（CAC 期间 5G SSID 不广播），并可能在检测到雷达后切信道。

## 实测方法

ath11k 在 AP 工作时不允许直接扫描（`iw dev ... scan` 返回 `Resource busy`）。因此扫描脚本 [scripts/wifi-scan.sh](../scripts/wifi-scan.sh) 的流程是：

1. `wifi down <radio>` 关闭目标射频
2. 创建临时 managed 接口（`iw phy <phy> interface add scanX type managed`）
3. 启动接口后扫描并保存到 `/tmp/scan24.txt` 或 `/tmp/scan5g.txt`
4. 删除临时接口并 `wifi up <radio>` 恢复

> 扫描 5G 时如果通过 5G Wi-Fi SSH 连接，会短暂断线；建议在本地终端执行或将其放到后台，等射频恢复后再操作。扫描 2.4G 时通过 5G 连接不受影响。

## 扫描结果（当时环境）

### 5GHz

- 总 BSS 数：13，最强邻居仅 -76 dBm，整体很干净
- 149–161 段：3 个 BSS，均在 -85 dBm 左右
- 36–48 段：10 个 BSS，最强 -76 dBm
- 52–64（DFS）段：3 个 BSS，-87 ~ -90 dBm
- 结论：**149–161（80MHz）最干净且非 DFS**，作为日常首选；160MHz 虽然干净，但收益对 350Mbps 宽带无意义且要承受 CAC/DFS 风险

### 2.4GHz

- 总 BSS 数：50
- 信道 6：33 个 BSS，其中 18 个 ≥ -75 dBm，最强 -47 dBm（非常拥挤）
- 信道 1：2 个 BSS，最强 -66 dBm（1/6/11 中最干净）
- 信道 11：3 个 BSS，最强 -69 dBm
- 结论：**2.4G 固定信道 1 + HE20**；40MHz 会覆盖 3–9 的拥挤区域，实际会回落到 20MHz，不如固定 20MHz 稳定

### 最终选择

```text
2.4G : channel 1   HE20   CN
5G   : channel 149 HE80   CN
```

## 为什么 5G 不上 160MHz

- CN 下 160MHz 需要 36–64（含 DFS）；重启/改配置有 60 秒 CAC，期间 5G 不广播；雷达事件会切信道导致客户端掉线。
- 2x2 Wi-Fi 6 80MHz 理论 1201Mbps，实际约 600–800Mbps；160MHz 理论 2402Mbps，但需要极干净的环境和 160MHz 客户端；家用宽带 357Mbps 下行/52Mbps 上行场景，80MHz 已远超宽带。
- 160MHz 占用频谱更大，拥挤环境更容易掉到低 MCS，实际体验未必更好。

## Windows 不会自动重连 Wi-Fi 的排查

现象：把 5G 临时切到 64 信道 + HE160 做扫描后，电脑不会自动重连，需要手动点。

排查记录：

- Windows Wi-Fi profile XML：`<connectionMode>auto</connectionMode>`，连接模式正常
- WlanSvc 服务状态正常，启动类型 Automatic
- 网卡：Intel Wi-Fi 6 AX200 160MHz，驱动 24.20.2.1
- 事件日志：AP 因扫描+CAC 消失约 80 秒，驱动报告 `The network is disconnected by the driver` 后，Windows 在约 93 秒内没有发起自动连接尝试，直到手动连接
- 改装 **149 + HE80（非 DFS）** 并重载 Wi-Fi 后，路由器日志显示电脑在 AP 重启约 4 秒后自动重新关联并通过 WPA3 认证，无需人工操作

结论：Windows 的自动连接配置本身没问题；问题来自 DFS 160MHz 下 SSID 长时间消失（扫描停机 + 60s CAC），Windows 不会及时重试。使用非 DFS 的 149 + HE80 后自动重连恢复正常。

可选加固（如遇到睡眠后不自动重连）：Windows 电源选项中将无线适配器节能模式设为“最高性能”（交流/电池），并确认无线网卡“允许计算机关闭此设备以节约电源”关闭。
