#!/bin/bash
# 验证原厂 aic8800 bsp+fdrv 驱动：加载模块 -> 关联 qb -> 静态 IP -> ping 网关
LOG=/tmp/wifi_vendor.log
SSID=qb
PSK=qingqing
GW=192.168.2.1
IP=192.168.2.30/24
MODDIR=/lib/modules/7.1.0

exec > >(tee -a $LOG) 2>&1
echo "===== $(date '+%F %T') vendor wifi probe ====="
echo "md5 aic8800_fdrv.ko: $(md5sum $MODDIR/aic8800_fdrv.ko)"

dmesg -C
modprobe rfkill 2>/dev/null
modprobe cfg80211 2>/dev/null
modprobe aic8800_fdrv
RC=$?
sleep 6
echo "--- modprobe rc=$RC ---"
echo "--- dmesg (aic/sdio/mmc) ---"
dmesg | grep -iE "aic|bsp|fdrv|rwnx|sdio|mmc1" | tail -100

if ! ip link show wlan0 >/dev/null 2>&1; then
  echo "*** NO wlan0 ***"
  echo "--- full dmesg tail ---"
  dmesg | tail -60
  exit 1
fi

nmcli dev set wlan0 managed no 2>/dev/null
ip link set wlan0 up
cat > /tmp/wpa_vendor.conf <<'WPA'
ctrl_interface=/run/wpa_supplicant
network={
	ssid="qb"
	psk="qingqing"
}
WPA
pkill wpa_supplicant 2>/dev/null
sleep 1
wpa_supplicant -B -i wlan0 -c /tmp/wpa_vendor.conf -f /tmp/wpa_vendor.log
sleep 6
echo "--- iw link ---"
(iw dev wlan0 link 2>/dev/null || /usr/sbin/iw dev wlan0 link 2>/dev/null) | head -12
echo "--- ip link stats ---"
ip -s link show wlan0 | head -12
ip addr flush dev wlan0 2>/dev/null
ip addr add $IP dev wlan0
echo "--- ping $GW ---"
if ping -c 5 -W 2 $GW; then
  echo "*** PING OK ***"
  ip neigh show dev wlan0
  exit 0
else
  echo "*** PING FAILED ***"
  ip neigh show dev wlan0
  dmesg | grep -iE "aic|fdrv|rwnx|error|timeout" | tail -40
  exit 1
fi
