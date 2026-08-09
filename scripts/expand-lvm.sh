#!/bin/bash
#
# expand-lvm.sh
#
# Demonstrates ONLINE storage expansion: extends a logical volume and
# then grows its ext4 filesystem to match. Growing the LV alone does
# NOT grow the filesystem -- both steps are required, which is the
# key interview/portfolio talking point for this script.
#
# Usage:
#   sudo ./expand-lvm.sh <lv_name> <size_increase>
#   sudo ./expand-lvm.sh lv_data +1G

set -euo pipefail

VG_NAME="vg_data"
LV_NAME="${1:-}"
SIZE_INCREASE="${2:-}"

if [[ -z "${LV_NAME}" || -z "${SIZE_INCREASE}" ]]; then
  echo "Usage: sudo $0 <lv_name> <size_increase>" >&2
  echo "Example: sudo $0 lv_data +1G" >&2
  exit 1
fi

if [[ "${EUID}" -ne 0 ]]; then
  echo "This script must be run with sudo/root privileges." >&2
  exit 1
fi

LV_PATH="/dev/${VG_NAME}/${LV_NAME}"

if [[ ! -e "${LV_PATH}" ]]; then
  echo "ERROR: ${LV_PATH} does not exist. Run 'sudo lvs' to see available volumes." >&2
  exit 1
fi

MOUNT_POINT="$(findmnt -n -o TARGET --source "${LV_PATH}" || true)"

echo "=========================================="
echo " BEFORE expansion"
echo "=========================================="
sudo lvs "${LV_PATH}"
[[ -n "${MOUNT_POINT}" ]] && df -h "${MOUNT_POINT}"
sudo vgs "${VG_NAME}"
echo

echo "[1/2] Extending logical volume ${LV_PATH} by ${SIZE_INCREASE}..."
lvextend -L "${SIZE_INCREASE}" "${LV_PATH}"

echo "[2/2] Growing the ext4 filesystem to match the new LV size..."
resize2fs "${LV_PATH}"

echo
echo "=========================================="
echo " AFTER expansion"
echo "=========================================="
sudo lvs "${LV_PATH}"
[[ -n "${MOUNT_POINT}" ]] && df -h "${MOUNT_POINT}"

echo
echo "Expansion complete: LV extended and filesystem resized online, no unmount required."
