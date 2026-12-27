/* Host RPMsg ping-pong test against E902 "rpmsg-ping-channel" (addr 1024) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <errno.h>
#include <sys/ioctl.h>
#include <linux/rpmsg.h>

#define RPMSG_ADDR_ANY  0xFFFFFFFF
#define EPT_ADDR        1024

int main(int argc, char **argv) {
    int ctrl = open("/dev/rpmsg_ctrl0", O_RDWR);
    if (ctrl < 0) { perror("open /dev/rpmsg_ctrl0"); return 1; }

    struct rpmsg_endpoint_info ept = {
        .name = "rpmsg-ping-channel",
        .src = RPMSG_ADDR_ANY,
        .dst = EPT_ADDR,
    };
    if (ioctl(ctrl, RPMSG_CREATE_EPT_IOCTL, &ept) < 0) {
        perror("RPMSG_CREATE_EPT_IOCTL"); close(ctrl); return 1;
    }
    printf("[Host] created endpoint: name=%s src=%u dst=%u\n", ept.name, ept.src, ept.dst);

    char devpath[64];
    snprintf(devpath, sizeof(devpath), "/dev/rpmsg%d", ept.src & 0xff);
    /* find the newly created rpmsgN device */
    int fd = -1;
    for (int i = 0; i < 8; i++) {
        snprintf(devpath, sizeof(devpath), "/dev/rpmsg%d", i);
        fd = open(devpath, O_RDWR);
        if (fd >= 0) break;
    }
    if (fd < 0) { perror("open /dev/rpmsgN"); close(ctrl); return 1; }
    printf("[Host] opened %s\n", devpath);

    for (int i = 1; i <= 5; i++) {
        char msg[64], buf[256];
        int len = snprintf(msg, sizeof(msg), "PING#%d from ARM Linux", i);
        if (write(fd, msg, len) < 0) { perror("write"); break; }
        ssize_t n = read(fd, buf, sizeof(buf)-1);
        if (n < 0) { perror("read"); break; }
        buf[n] = 0;
        printf("[Host] #%d TX(%d): %s  ->  RX(%zd): %s\n", i, len, msg, n, buf);
        usleep(200000);
    }
    close(fd);
    ioctl(ctrl, RPMSG_DESTROY_EPT_IOCTL, &ept);
    close(ctrl);
    return 0;
}
