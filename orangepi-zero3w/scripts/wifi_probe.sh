#!/bin/bash
# AIC8800 WiFi 一键验证：自动轮换候选驱动，直到 ping 网关通
# 用法: bash /root/wifi_probe.sh [auto|A|B|C]
LOG=/tmp/wifi_probe.log
SSID=qb
PSK=qingqing
GW=192.168.2.1
IP=192.168.2.30/24
MODDIR=/lib/modules/7.1.0
CAND=$MODDIR/candidates

choose="${1:-auto}"
echo "===== $(date '+%F %T') wifi_probe mode=$choose ====="
nmcli dev set wlan0 managed no 2>/dev/null
pkill wpa_supplicant 2>/dev/null
sleep 1
cat > /tmp/wpa.conf << 'WPA'
ctrl_interface=/run/wpa_supplicant
network={
	ssid="qb"
	psk="qingqing"
}
WPA

try_one() {
  local tag="$1"
  echo "----- TRY $tag ($(md5sum $CAND/aic8800_fdrv_$tag.ko | awk '{print $1}')) -----"
  rmmod aic8800_fdrv 2>/dev/null
  sleep 1
  cp -f "$CAND/aic8800_fdrv_$tag.ko" "$MODDIR/aic8800_fdrv.ko" || return 1
  if ! modprobe aic8800_fdrv 2>&1; then
    modprobe cfg80211 2>/dev/null; modprobe rfkill 2>/dev/null
    modprobe aic8800_fdrv 2>&1 || { echo "[$tag] modprobe FAILED"; dmesg | tail -8; return 1; }
  fi
  sleep 2
  ip link show wlan0 >/dev/null 2>&1 || { echo "[$tag] NO wlan0"; dmesg | grep -iE 'aic|fdrv|error|fail' | tail -12; return 1; }
  ip link set wlan0 up
  pkill wpa_supplicant 2>/dev/null
  sleep 1
  wpa_supplicant -B -i wlan0 -c /tmp/wpa.conf
  sleep 5
  echo "[$tag] link:"; (iw dev wlan0 link 2>/dev/null || /usr/sbin/iw dev wlan0 link 2>/dev/null) | head -8
  ip addr flush dev wlan0 2>/dev/null
  ip addr add $IP dev wlan0
  echo "[$tag] ping $GW:"
  if ping -c 5 -W 2 $GW; then
    echo "[$tag] *** PING OK ***"
    echo "[$tag] DHCP test:"
    (dhclient -v -r wlan0 2>/dev/null; timeout 20 dhclient -v wlan0 2>&1 | tail -6) || true
    ip -br addr show wlan0
    return 0
  fi
  echo "[$tag] ping FAILED"
  dmesg | grep -iE 'aic|sdio|mmc1|error|timeout' | tail -8
  return 1
}

if [ "$choose" = auto ]; then
  for t in A B C; do
    try_one "$t" && { echo "=== WINNER: $t ==="; exit 0; }
  done
  echo "=== ALL FAILED ==="; exit 1
else
  try_one "$choose"
fi
