#!/bin/sh
STATE=/sys/class/remoteproc/remoteproc0/state
TRACE=/sys/kernel/debug/remoteproc/remoteproc0/trace0
for i in $(seq 1 30); do [ -w "$STATE" ] && break; sleep 1; done
echo start > "$STATE"
# 首次启动可能未让固件真正运行(trace0 无内容)，等待固件起来
for i in $(seq 1 8); do [ -r "$TRACE" ] && grep -q . "$TRACE" && exit 0; sleep 1; done
echo "e902-rproc: first start did not boot firmware, resetting once" >&2
echo stop > "$STATE"
sleep 1
echo start > "$STATE"
for i in $(seq 1 8); do [ -r "$TRACE" ] && grep -q . "$TRACE" && exit 0; sleep 1; done
echo "e902-rproc: firmware still not running" >&2
exit 1
