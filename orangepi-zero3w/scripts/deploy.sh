#!/bin/bash
# Deploy linux-cubie 7.1 (E902 remoteproc + AIC8800 WiFi) to Orange Pi Zero 3W
# Safe: backs up original /boot artifacts first; run rollback.sh to revert.
set -e
D=/root/e902-deploy
B=/boot
DTB="$B/dtb/allwinner/sun60i-a733-orangepi-zero3w.dtb"

echo "=== 1. Backup original /boot (only once) ==="
[ -f "$B/uImage.bsp-backup" ] || cp -a "$B/uImage" "$B/uImage.bsp-backup"
[ -f "$DTB.bsp-backup" ] || cp -a "$DTB" "$DTB.bsp-backup"
[ -f "$B/orangepiEnv.txt.bsp-backup" ] || cp -a "$B/orangepiEnv.txt" "$B/orangepiEnv.txt.bsp-backup"
ls -lh "$B/uImage.bsp-backup" "$DTB.bsp-backup" "$B/orangepiEnv.txt.bsp-backup"

echo "=== 2. Wrap Image as legacy uImage (matching original load addr 0x41000000) ==="
mkimage -A arm -O linux -T kernel -C none -a 0x41000000 -e 0x41000000 \
  -n "linux-cubie-7.1-e902" -d "$D/Image" "$D/uImage"

echo "=== 3. Install kernel / dtb / overlay / firmware ==="
cp "$D/uImage" "$B/uImage"
cp "$D/sun60i-a733-orangepi-zero3w.dtb" "$DTB"
mkdir -p "$B/overlay-user"
cp "$D/orangepi-zero3w-rproc.dtbo" "$B/overlay-user/"
cp "$D/e902-firmware.elf" "$D/testPing.elf" /lib/firmware/
[ -d /lib/firmware/aic8800 ] || cp -r /usr/lib/firmware/aic8800d80 /lib/firmware/aic8800

sed -i '/^user_overlays=/d' "$B/orangepiEnv.txt"
echo 'user_overlays=orangepi-zero3w-rproc' >> "$B/orangepiEnv.txt"
sync

echo "=== 4. Final check ==="
mkimage -l "$B/uImage" | head -n 8
cat "$B/orangepiEnv.txt"
echo "DEPLOY OK -- reboot now; if SSH does not come back, use serial console or rollback.sh"
