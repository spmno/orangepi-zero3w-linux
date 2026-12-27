#!/bin/bash
LOG=/tmp/nm_setup.log
exec > $LOG 2>&1
echo "=== $(date) NM setup start ==="
echo "=== NM enabled: $(systemctl is-enabled NetworkManager 2>/dev/null) ==="
# 确保开机自动加载 fdrv 模块
mkdir -p /etc/modules-load.d
echo aic8800_fdrv > /etc/modules-load.d/aic8800.conf
# 停掉手动验证脚本产生的进程
pkill -f '/tmp/wpa_vendor.conf' 2>/dev/null
pkill -f 'dhclient.*wlan0' 2>/dev/null
sleep 1
ip addr flush dev wlan0
ip link set wlan0 down
sleep 1
# 交回 NetworkManager 托管
nmcli dev set wlan0 managed yes
nmcli con delete qb 2>/dev/null
nmcli con add type wifi con-name qb ifname wlan0 ssid qb
nmcli con modify qb wifi-sec.key-mgmt wpa-psk
nmcli con modify qb wifi-sec.psk qingqing
nmcli con modify qb connection.autoconnect yes
nmcli con modify qb ipv4.method auto
echo "=== con show ==="
nmcli -t -f NAME,AUTOCONNECT,IP4.METHOD,802-11-wireless-security.key-mgmt con show qb
echo "=== con up ==="
nmcli con up qb
sleep 8
echo "=== nmcli dev ==="
nmcli -t -f DEVICE,STATE,CONNECTION dev
echo "=== ip addr ==="
ip -4 addr show dev wlan0
echo "=== route ==="
ip route
echo "=== ping gw ==="
ping -c 5 -W 2 192.168.2.1
echo "=== wpa supplicant ==="
ps aux | grep wpa_supplicant | grep -v grep
echo "=== DONE $(date) ==="
