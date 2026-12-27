# Orange Pi Zero 3W BSP · linux-cubie 7.1

English | [简体中文](README.md)

A complete **Linux 7.1** community mainline BSP for the **Orange Pi Zero 3W** (Allwinner A733 / `sun60iw2`). Built on the community `linux-cubie` kernel, it integrates the **XuanTie E902 coprocessor (remoteproc + RPMsg)** and **AIC8800D80 SDIO Wi-Fi 6**, with boot-time autostart, automatic network connection, and boot optimization — ready to use out of the box.

## Highlights

- **Community mainline 7.1 kernel**: Based on the `a7a_remoteproc_camera_usb` branch of `tcmichals/linux-cubie`, not an outdated vendor BSP kernel.
- **Working E902 coprocessor**: RV32EMC @ 200 MHz loaded via `remoteproc0`, autostarted at boot, with bidirectional RPMsg communication from the ARM host (verified 5/5 PONG).
- **Fully functional AIC8800D80 Wi-Fi**: Uses the vendor BSP + FullMAC driver adapted to 7.1, fixing the community rewritten driver's issue where WPA2 association succeeded but unicast/ARP/DHCP all failed. NetworkManager auto-connects Wi-Fi and obtains an IP via DHCP at boot.
- **Boot optimization**: Disables dwc3/xHCI which wasted 13.6 s on probe timeouts; boot time reduced from **30.009 s to 11.073 s** (kernel 1.929 s + userspace 9.143 s).
- **Complete delivery**: Kernel sources, board DTS, device-tree overlays, E902 firmware, Wi-Fi firmware load path, systemd services, and deploy/probe scripts are all included in this repository.

## Hardware Platform

| Item | Specification |
|---|---|
| Board | Orange Pi Zero 3W |
| SoC | Allwinner A733 / `sun60iw2`, 8-core ARM64, 1 GiB DDR |
| Coprocessor | XuanTie E902 (RV32EMC @ 200 MHz), SRAM A2 firmware window + 128 KB shared pool |
| Wi-Fi | AIC8800D80 U02, SDIO (`mmc1@4021000`, PG0–PG5), Wi-Fi 6 |
| UART | `uart0`, 115200n8 |
| Storage | TF card (SD0), U-Boot loads `uImage` (load addr `0x41000000`) |

## Feature Status

| Feature | Status | Notes |
|---|---|---|
| Beijing time / NTP | ✅ | `Asia/Shanghai`, synced at boot |
| E902 firmware execution | ✅ | `remoteproc0` + `sunxi_rproc` + `msgbox` + `virtio_rpmsg_bus` |
| E902 boot autostart | ✅ | `e902-rproc.service` with first-start self-healing retry |
| E902 ↔ ARM RPMsg | ✅ | Channel `rpmsg-ping-channel` (addr 1024), `/dev/rpmsg_ctrl0` + `/dev/rpmsgN` |
| AIC8800D80 SDIO Wi-Fi | ✅ | Vendor BSP+fdrv adapted to 7.1; scan/assoc/DHCP/unicast all working |
| Wi-Fi autoconnect at boot | ✅ | NetworkManager `autoconnect`, DHCP IP assignment |
| SSH access | ✅ | Available right after boot |
| Boot optimization | ✅ | `disable-dwc3.dtbo` removes USB3 probe wait |

## Directory Layout

```
linux-cubie/
├── arch/arm64/boot/dts/allwinner/
│   └── sun60i-a733-orangepi-zero3w.dts   # Board DTS (CPU, PMIC, SDIO Wi-Fi, UART, LED)
├── drivers/net/wireless/aic/
│   ├── aic8800_bsp/                       # Vendor SDIO bus and firmware download layer
│   └── aic8800_fdrv/                      # Vendor FullMAC WLAN driver (with 7.1 adaptations)
└── orangepi-zero3w/                       # Board-specific deliverables
    ├── overlays/
    │   ├── orangepi-zero3w-rproc.dtso     # E902 remoteproc overlay (incl. 128 KB SRAM pool)
    │   ├── orangepi-zero3w-rproc-wifi.dtso
    │   ├── orangepi-zero3w-wifi.dtso      # Wi-Fi power rails overlay (PM1 + AXP8191 1.8V)
    │   └── disable-dwc3.dts               # Disable dwc3 to shorten boot time
    ├── firmware/
    │   └── e902-firmware.elf              # E902 firmware (testPingRpmsg.elf)
    ├── scripts/
    │   ├── e902-rproc-start.sh            # Firmware start + self-healing check
    │   ├── e902-rproc.service             # systemd autostart unit
    │   ├── rpmsg_ping.c                   # Host-side RPMsg ping-pong test program
    │   ├── nm_setup_board.sh              # NetworkManager autoconnect setup script
    │   ├── wifi_vendor_probe.sh           # Wi-Fi end-to-end verification script
    │   ├── deploy.sh / rollback.sh        # Deploy and rollback
    │   └── wifi_probe.sh
    └── config/modules-load.d/
        ├── aic8800.conf                   # Load aic8800_fdrv at boot
        └── rpmsg_ctrl.conf                # Load rpmsg_ctrl at boot
```

## Building

Requires an `aarch64` cross-compilation toolchain and LLVM/Clang (verified with `LLVM=1`):

```bash
cd linux-cubie
make ARCH=arm64 LLVM=1 olddefconfig
make -j$(nproc) ARCH=arm64 LLVM=1 Image modules dtbs
```

The generated `arch/arm64/boot/Image` must be wrapped as a legacy `uImage` for U-Boot (load address `0x41000000`):

```bash
mkimage -A arm -O linux -T kernel -C none -a 0x41000000 -e 0x41000000 \
  -n "linux-cubie-7.1-e902" -d arch/arm64/boot/Image uImage
```

Wi-Fi firmware files (`fmacfw_8800d80_u02.bin`, etc.) must be placed in `/lib/firmware/aic8800d80/`, from which the vendor BSP driver loads them.

## Deployment

1. Back up the original `/boot/uImage`, `/boot/dtb/allwinner/sun60i-a733-orangepi-zero3w.dtb`, and `/boot/orangepiEnv.txt`.
2. Install `uImage` to `/boot/uImage` and the board DTB to `/boot/dtb/allwinner/`.
3. Compile the user overlays into `/boot/overlay-user/`:
   ```bash
   dtc -I dts -O dtb -o /boot/overlay-user/orangepi-zero3w-rproc.dtbo \
       orangepi-zero3w/overlays/orangepi-zero3w-rproc.dtso
   dtc -I dts -O dtb -o /boot/overlay-user/disable-dwc3.dtbo \
       orangepi-zero3w/overlays/disable-dwc3.dts
   ```
4. Enable the overlays in `/boot/orangepiEnv.txt`:
   ```ini
   user_overlays=orangepi-zero3w-rproc disable-dwc3
   ```
5. Install the E902 firmware and kernel modules:
   ```bash
   cp orangepi-zero3w/firmware/e902-firmware.elf /lib/firmware/
   cp orangepi-zero3w/config/modules-load.d/*.conf /etc/modules-load.d/
   ```
6. Install and enable the systemd service:
   ```bash
   cp orangepi-zero3w/scripts/e902-rproc-start.sh /usr/local/bin/
   chmod 755 /usr/local/bin/e902-rproc-start.sh
   cp orangepi-zero3w/scripts/e902-rproc.service /etc/systemd/system/
   systemctl daemon-reload
   systemctl enable e902-rproc.service
   ```
7. Reboot. If anything goes wrong, recover via the serial console or `orangepi-zero3w/scripts/rollback.sh`.

## Usage

### E902 Coprocessor

Check status:

```bash
cat /sys/class/remoteproc/remoteproc0/state          # running
cat /sys/kernel/debug/remoteproc/remoteproc0/trace0  # firmware trace output
ls /sys/bus/rpmsg/devices/                           # should show rpmsg-ping-channel
```

Host-side RPMsg communication test (compile `orangepi-zero3w/scripts/rpmsg_ping.c` first):

```bash
gcc -o /root/rpmsg_ping orangepi-zero3w/scripts/rpmsg_ping.c
/root/rpmsg_ping
# prints 5 PING -> PONG exchanges
```

The firmware name is `e902-firmware.elf` (i.e. `testPingRpmsg.elf`, md5 `eee541e5505f5279b0be6a9c52f26780`), specified via `firmware-name` in the `remoteproc0` device-tree node.

### Wi-Fi

NetworkManager connection setup (replace `<SSID>` and `<PASSWORD>` with your own):

```bash
nmcli con add type wifi con-name qb ifname wlan0 ssid <SSID>
nmcli con modify qb wifi-sec.key-mgmt wpa-psk
nmcli con modify qb wifi-sec.psk <PASSWORD>
nmcli con modify qb connection.autoconnect yes
nmcli con modify qb ipv4.method auto
nmcli con up qb
```

Verify connectivity:

```bash
bash orangepi-zero3w/scripts/wifi_vendor_probe.sh
```

### Time Zone

```bash
timedatectl set-timezone Asia/Shanghai
```

## Linux 7.1 Adaptation Notes

The API differences between community mainline 7.1 and the vendor 6.6 BSP are concentrated in `drivers/net/wireless/aic/`:

| File | Adaptation |
|---|---|
| `aic8800_fdrv/rwnx_main.c` | `cfg80211` `remain_on_channel` `rx_addr` parameter exists only for `6.18.21 <= version < 7.0.0`; guarded by version check |
| `aic8800_fdrv/rwnx_tdls.c`, `rwnx_events.h` | `ieee80211_mgmt.u.action` flattened; use `u.action.action_code` / `u.action.tdls_discover_resp` |
| `aic8800_fdrv/aicwf_sdio.c` | Removed `sunxi_wlan_get_oob_irq` (absent in 7.1); uses SDIO in-band IRQ (`wakeup_enable=0, irq=0`) |
| `aic8800_bsp/aic_bsp_main.c` | BT rfkill wrapped in `CONFIG_RFKILL` conditionals with empty stubs |
| `aic8800_fdrv/Makefile`, `aic8800_bsp/Makefile` | Disabled `CONFIG_PLATFORM_ALLWINNER`; defined `-DAICWF_SDIO_SUPPORT -DCONFIG_AIC_INTF_SDIO -DCONFIG_SDIO_PWRCTRL -DCONFIG_AMSDU_RX -DCONFIG_PREALLOC_TXQ -DCONFIG_SDIO_F1_FLAG`, etc. |

## Verified Results

- Wi-Fi: `/root/wifi_vendor_probe.sh` ping gateway 5/5 passed; DHCP automatically obtained `192.168.2.26/24`.
- E902: `running` at boot, `rpmsg-ping-channel` online, RPMsg ping-pong 5/5 PONG; `aic8800_fdrv.ko` vermagic `7.1.0 SMP preempt_rt mod_unload aarch64`, depends only on `cfg80211`.
- Boot: `systemd-analyze` improved from 30.009 s to 11.073 s (kernel 1.929 s, userspace 9.143 s).

## Sources and License

- Kernel baseline: [`tcmichals/linux-cubie`](https://github.com/tcmichals/linux-cubie) (`a7a_remoteproc_camera_usb`), GPL-2.0.
- AIC8800 driver: Allwinner official `linux-orangepi` BSP (`6.6.98-sun60iw2`) `bsp` + `fdrv`, adapted to 7.1 following vendor code.
- E902 firmware and reference implementation: Allwinner official heterogeneous RISC-V remoteproc examples.
- Kernel sources are GPL-2.0; third-party drivers and firmware follow their respective original licenses.
