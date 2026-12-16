#!/bin/sh
# 临时关闭目标射频、扫描邻区、再恢复射频。
# 注意：会短暂中断该频段的 Wi-Fi；不要通过被扫描频段的 Wi-Fi SSH 在前台运行。
# 用法：sh wifi-scan.sh radio1   # 扫 5G -> /tmp/scan5g.txt
#       sh wifi-scan.sh radio0   # 扫 2.4G -> /tmp/scan24.txt
set -e

RADIO="${1:-radio1}"

case "$RADIO" in
	radio0)
		PHY=phy0
		IFACE=scan0
		OUT=/tmp/scan24.txt
		;;
	radio1)
		PHY=phy1
		IFACE=scan1
		OUT=/tmp/scan5g.txt
		;;
	*)
		echo "usage: $0 radio0|radio1" >&2
		exit 1
		;;
esac

cleanup() {
	ip link set "$IFACE" down 2>/dev/null || true
	iw dev "$IFACE" del 2>/dev/null || true
	wifi up "$RADIO" 2>/dev/null || true
}
trap cleanup EXIT

wifi down "$RADIO"
sleep 2
iw phy "$PHY" interface add "$IFACE" type managed 2>/dev/null || true
ip link set "$IFACE" up
sleep 1

timeout 25 iw dev "$IFACE" scan > "$OUT" 2>/tmp/scan.err || true
echo "scan saved: $OUT ($(wc -l < "$OUT" 2>/dev/null || echo 0) lines)"

cleanup
trap - EXIT
echo "radio restored: $RADIO"
