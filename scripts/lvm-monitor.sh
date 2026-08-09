#!/bin/bash
#
# lvm-monitor.sh
#
# Read-only health/status report for the LVM storage stack built by
# setup-lvm.sh. Safe to run at any time, including on a cron schedule.
#
# Usage:
#   ./lvm-monitor.sh

set -uo pipefail

MOUNT_DATA="/data"
MOUNT_LOGS="/data/logs"

divider() { printf '%.0s=' {1..44}; echo; }

divider
echo "       LVM STORAGE HEALTH REPORT"
echo "       $(date '+%Y-%m-%d %H:%M:%S %Z')"
divider

echo
echo "### Block Devices"
lsblk -f

echo
echo "### Physical Volumes"
sudo pvs

echo
echo "### Volume Groups"
sudo vgs

echo
echo "### Logical Volumes"
sudo lvs -o lv_name,vg_name,lv_size,lv_attr,data_percent

echo
echo "### Mounted Filesystems"
df -h "${MOUNT_DATA}" "${MOUNT_LOGS}" 2>/dev/null || echo "One or more expected mount points are not mounted."

echo
echo "### Filesystem Usage (POSIX format)"
df -hP "${MOUNT_DATA}" "${MOUNT_LOGS}" 2>/dev/null

echo
echo "### Volume Group Free Space"
sudo vgs -o vg_name,vg_size,vg_free

divider
echo "Report complete."
divider
