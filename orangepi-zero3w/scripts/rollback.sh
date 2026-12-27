#!/bin/bash
# Roll back to the original BSP 6.6.98 kernel / dtb / env
set -e
B=/boot
DTB="$B/dtb/allwinner/sun60i-a733-orangepi-zero3w.dtb"

echo "=== Restoring original /boot ==="
[ -f "$B/uImage.bsp-backup" ] && cp -a "$B/uImage.bsp-backup" "$B/uImage"
[ -f "$DTB.bsp-backup" ] && cp -a "$DTB.bsp-backup" "$DTB"
[ -f "$B/orangepiEnv.txt.bsp-backup" ] && cp -a "$B/orangepiEnv.txt.bsp-backup" "$B/orangepiEnv.txt"
rm -f "$B/overlay-user/orangepi-zero3w-rproc.dtbo"
sync
echo "ROLLBACK OK -- reboot now"
