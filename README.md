# Orange Pi Zero 3W BSP · linux-cubie 7.1

[English](README_EN.md) | 简体中文

面向 **Orange Pi Zero 3W**（全志 A733 / `sun60iw2`）的社区主线 **Linux 7.1** 完整 BSP，在社区 `linux-cubie` 内核基础上，集成 **玄铁 E902 协处理器（remoteproc + RPMsg）** 与 **AIC8800D80 SDIO Wi-Fi 6**，并完成开机自启、自动联网与启动优化，开箱即用。

## 亮点

- **社区主线 7.1 内核**：基于 `tcmichals/linux-cubie` 的 `a7a_remoteproc_camera_usb` 分支，非旧版 BSP 内核。
- **E902 协处理器可用**：RV32EMC @ 200 MHz 通过 `remoteproc0` 加载固件，开机自启，主机侧可通过 RPMsg 与之双向通信（实测 5/5 PONG）。
- **AIC8800D80 Wi-Fi 彻底打通**：采用原厂 BSP + FullMAC 驱动并适配 7.1 内核，解决社区重构版驱动「WPA2 关联成功但单播/ARP/DHCP 全不通」的问题；NetworkManager 开机自动连 Wi-Fi 并 DHCP 获取 IP。
- **启动优化**：禁用 probe 超时 13.6 s 的 dwc3/xHCI，系统启动时间由 **30.009 s 降至 11.073 s**（内核 1.929 s + 用户态 9.143 s）。
- **完整交付**：内核源码、板级 DTS、设备树 overlay、E902 固件、Wi-Fi 固件加载路径、systemd 服务、部署/自检脚本一并入库。

## 硬件平台

| 项目 | 规格 |
|---|---|
| 开发板 | Orange Pi Zero 3W |
| SoC | 全志 A733 / `sun60iw2`，8 核 ARM64，1 GiB DDR |
| 协处理器 | 玄铁 E902（RV32EMC @ 200 MHz），SRAM A2 固件窗口 + 128 KB 共享池 |
| Wi-Fi | AIC8800D80 U02，SDIO（`mmc1@4021000`，PG0–PG5），Wi-Fi 6 |
| 串口 | `uart0`，115200n8 |
| 存储 | TF 卡（SD0），U-Boot 加载 `uImage`（load addr `0x41000000`） |

## 功能状态

| 功能 | 状态 | 说明 |
|---|---|---|
| 北京时间 / NTP | ✅ | `Asia/Shanghai`，开机同步 |
| E902 固件运行 | ✅ | `remoteproc0` + `sunxi_rproc` + `msgbox` + `virtio_rpmsg_bus` |
| E902 开机自启 | ✅ | `e902-rproc.service` 带首次启动自检自愈 |
| E902 ↔ ARM RPMsg | ✅ | 通道 `rpmsg-ping-channel`（addr 1024），`/dev/rpmsg_ctrl0` + `/dev/rpmsgN` |
| AIC8800D80 SDIO Wi-Fi | ✅ | 原厂 BSP+fdrv 适配 7.1，扫描/关联/DHCP/单播全通 |
| Wi-Fi 开机自动联网 | ✅ | NetworkManager `autoconnect`，DHCP 获取 IP |
| SSH 登录 | ✅ | 开机可达 |
| 启动优化 | ✅ | `disable-dwc3.dtbo` 关闭 USB3 白等 |

## 目录结构

```
linux-cubie/
├── arch/arm64/boot/dts/allwinner/
│   └── sun60i-a733-orangepi-zero3w.dts   # 板级 DTS（CPU、PMIC、SDIO Wi-Fi、串口、LED）
├── drivers/net/wireless/aic/
│   ├── aic8800_bsp/                       # 原厂 SDIO 总线与固件下载层
│   └── aic8800_fdrv/                      # 原厂 FullMAC WLAN 驱动（含 7.1 适配）
└── orangepi-zero3w/                       # 本板专用交付物
    ├── overlays/
    │   ├── orangepi-zero3w-rproc.dtso     # E902 remoteproc overlay（含 128 KB SRAM 池）
    │   ├── orangepi-zero3w-rproc-wifi.dtso
    │   ├── orangepi-zero3w-wifi.dtso      # Wi-Fi 电源轨 overlay（PM1 + AXP8191 1.8V）
    │   └── disable-dwc3.dts               # 禁用 dwc3，缩短启动时间
    ├── firmware/
    │   └── e902-firmware.elf              # E902 固件（testPingRpmsg.elf）
    ├── scripts/
    │   ├── e902-rproc-start.sh            # 固件启动 + 自检自愈
    │   ├── e902-rproc.service             # systemd 开机自启单元
    │   ├── rpmsg_ping.c                   # 主机侧 RPMsg ping-pong 测试程序
    │   ├── nm_setup_board.sh              # NetworkManager 自动联网配置脚本
    │   ├── wifi_vendor_probe.sh           # Wi-Fi 端到端验证脚本
    │   ├── deploy.sh / rollback.sh        # 部署与回滚
    │   └── wifi_probe.sh
    └── config/modules-load.d/
        ├── aic8800.conf                   # 开机加载 aic8800_fdrv
        └── rpmsg_ctrl.conf                # 开机加载 rpmsg_ctrl
```

## 编译

需要 `aarch64` 交叉编译工具链及 LLVM/Clang（本仓库实测使用 `LLVM=1`）：

```bash
cd linux-cubie
make ARCH=arm64 LLVM=1 olddefconfig
make -j$(nproc) ARCH=arm64 LLVM=1 Image modules dtbs
```

生成的 `arch/arm64/boot/Image` 需按 U-Boot 要求封装为 legacy `uImage`（加载地址 `0x41000000`）：

```bash
mkimage -A arm -O linux -T kernel -C none -a 0x41000000 -e 0x41000000 \
  -n "linux-cubie-7.1-e902" -d arch/arm64/boot/Image uImage
```

Wi-Fi 固件文件（`fmacfw_8800d80_u02.bin` 等）需放在 `/lib/firmware/aic8800d80/`，原厂 BSP 驱动从该路径加载。

## 部署

1. 备份原 `/boot/uImage`、`/boot/dtb/allwinner/sun60i-a733-orangepi-zero3w.dtb`、`/boot/orangepiEnv.txt`。
2. 安装 `uImage` 到 `/boot/uImage`，板级 DTB 到 `/boot/dtb/allwinner/`。
3. 编译用户 overlay 并放入 `/boot/overlay-user/`：
   ```bash
   dtc -I dts -O dtb -o /boot/overlay-user/orangepi-zero3w-rproc.dtbo \
       orangepi-zero3w/overlays/orangepi-zero3w-rproc.dtso
   dtc -I dts -O dtb -o /boot/overlay-user/disable-dwc3.dtbo \
       orangepi-zero3w/overlays/disable-dwc3.dts
   ```
4. 在 `/boot/orangepiEnv.txt` 中启用 overlay：
   ```ini
   user_overlays=orangepi-zero3w-rproc disable-dwc3
   ```
5. 安装 E902 固件与内核模块：
   ```bash
   cp orangepi-zero3w/firmware/e902-firmware.elf /lib/firmware/
   cp orangepi-zero3w/config/modules-load.d/*.conf /etc/modules-load.d/
   ```
6. 安装 systemd 服务并启用开机自启：
   ```bash
   cp orangepi-zero3w/scripts/e902-rproc-start.sh /usr/local/bin/
   chmod 755 /usr/local/bin/e902-rproc-start.sh
   cp orangepi-zero3w/scripts/e902-rproc.service /etc/systemd/system/
   systemctl daemon-reload
   systemctl enable e902-rproc.service
   ```
7. 重启。出现问题时用串口控制台或 `orangepi-zero3w/scripts/rollback.sh` 回滚。

## 使用

### E902 协处理器

查看状态：

```bash
cat /sys/class/remoteproc/remoteproc0/state          # running
cat /sys/kernel/debug/remoteproc/remoteproc0/trace0  # 固件 trace 输出
ls /sys/bus/rpmsg/devices/                           # 应见 rpmsg-ping-channel
```

主机侧 RPMsg 通信测试（编译 `orangepi-zero3w/scripts/rpmsg_ping.c` 后运行）：

```bash
gcc -o /root/rpmsg_ping orangepi-zero3w/scripts/rpmsg_ping.c
/root/rpmsg_ping
# 输出 5 次 PING -> PONG
```

固件名 `e902-firmware.elf`（对应 `testPingRpmsg.elf`，md5 `eee541e5505f5279b0be6a9c52f26780`），在 `remoteproc0` 设备树节点中通过 `firmware-name` 指定。

### Wi-Fi

NetworkManager 连接配置（将 `<SSID>`、`<PASSWORD>` 替换为实际值）：

```bash
nmcli con add type wifi con-name qb ifname wlan0 ssid <SSID>
nmcli con modify qb wifi-sec.key-mgmt wpa-psk
nmcli con modify qb wifi-sec.psk <PASSWORD>
nmcli con modify qb connection.autoconnect yes
nmcli con modify qb ipv4.method auto
nmcli con up qb
```

验证连通性：

```bash
bash orangepi-zero3w/scripts/wifi_vendor_probe.sh
```

### 时区

```bash
timedatectl set-timezone Asia/Shanghai
```

## 7.1 内核适配说明

社区主线 7.1 与厂商 6.6 BSP 的 API 差异，集中在 `drivers/net/wireless/aic/` 的以下适配点：

| 文件 | 适配内容 |
|---|---|
| `aic8800_fdrv/rwnx_main.c` | `cfg80211` `remain_on_channel` 的 `rx_addr` 形参仅在 `6.18.21 <= version < 7.0.0` 存在，加版本门控 |
| `aic8800_fdrv/rwnx_tdls.c`、`rwnx_events.h` | `ieee80211_mgmt.u.action` 扁平化，改用 `u.action.action_code` / `u.action.tdls_discover_resp` |
| `aic8800_fdrv/aicwf_sdio.c` | 移除 7.1 不存在的 `sunxi_wlan_get_oob_irq`，改用 SDIO 带内中断（`wakeup_enable=0, irq=0`） |
| `aic8800_bsp/aic_bsp_main.c` | BT rfkill 用 `CONFIG_RFKILL` 条件编译并提供空 stub |
| `aic8800_fdrv/Makefile`、`aic8800_bsp/Makefile` | 关闭 `CONFIG_PLATFORM_ALLWINNER`，定义 `-DAICWF_SDIO_SUPPORT -DCONFIG_AIC_INTF_SDIO -DCONFIG_SDIO_PWRCTRL -DCONFIG_AMSDU_RX -DCONFIG_PREALLOC_TXQ -DCONFIG_SDIO_F1_FLAG` 等宏 |

## 实测结果

- Wi-Fi：`/root/wifi_vendor_probe.sh` ping 网关 5/5 通过， DHCP 自动获取 `192.168.2.26/24`。
- E902：开机 `running`，`rpmsg-ping-channel` 上线，RPMsg ping-pong 5/5 PONG；`aic8800_fdrv.ko` vermagic `7.1.0 SMP preempt_rt mod_unload aarch64`，仅依赖 `cfg80211`。
- 启动：`systemd-analyze` 由 30.009 s 优化至 11.073 s（kernel 1.929 s，userspace 9.143 s）。

## 来源与许可

- 内核基线：[`tcmichals/linux-cubie`](https://github.com/tcmichals/linux-cubie)（`a7a_remoteproc_camera_usb`），GPL-2.0。
- AIC8800 驱动：全志官方 `linux-orangepi` BSP（`6.6.98-sun60iw2`）的 `bsp` + `fdrv`，按原厂代码适配 7.1。
- E902 固件与参考实现：全志官方异构 RISC-V remoteproc 示例。
- 内核源码遵循 GPL-2.0；第三方驱动与固件遵循各自原始许可。
