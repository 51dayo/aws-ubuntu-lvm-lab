#!/bin/bash
#
# setup-lvm.sh
#
# Builds the LVM storage layer on a dedicated EBS data disk:
#   partition -> physical volume -> volume group -> logical volumes
#   -> ext4 filesystems -> persistent mounts.
#
# SAFETY: this script is destructive to whatever device it targets.
# It refuses to run against the root disk and asks for explicit
# confirmation before writing a partition table.
#
# Usage:
#   sudo ./setup-lvm.sh /dev/xvdf
#   sudo ./setup-lvm.sh --yes /dev/xvdf   # skip confirmation prompt

set -euo pipefail

VG_NAME="vg_data"
LV_DATA_NAME="lv_data"
LV_LOGS_NAME="lv_logs"
LV_DATA_SIZE="7G"
LV_LOGS_SIZE="2G"
MOUNT_DATA="/data"
MOUNT_LOGS="/data/logs"

AUTO_YES=false
if [[ "${1:-}" == "--yes" ]]; then
  AUTO_YES=true
  shift
fi

DEVICE="${1:-}"

if [[ -z "${DEVICE}" ]]; then
  echo "Usage: sudo $0 [--yes] /dev/<data-disk>" >&2
  echo "Run 'lsblk' first to identify the correct EBS data device." >&2
  exit 1
fi

if [[ "${EUID}" -ne 0 ]]; then
  echo "This script must be run with sudo/root privileges." >&2
  exit 1
fi

if [[ ! -b "${DEVICE}" ]]; then
  echo "ERROR: ${DEVICE} is not a block device. Run 'lsblk' and try again." >&2
  exit 1
fi

# Refuse to touch the root device.
ROOT_SOURCE="$(findmnt -no SOURCE / || true)"
ROOT_DISK="$(lsblk -no PKNAME "${ROOT_SOURCE}" 2>/dev/null || true)"
if [[ -n "${ROOT_DISK}" && "${DEVICE}" == "/dev/${ROOT_DISK}" ]]; then
  echo "ERROR: ${DEVICE} appears to be the root disk. Refusing to continue." >&2
  exit 1
fi

# Refuse to touch a device that already has a filesystem or partition table.
if blkid "${DEVICE}" >/dev/null 2>&1; then
  echo "ERROR: ${DEVICE} already has a recognized filesystem/signature:" >&2
  blkid "${DEVICE}" >&2
  echo "Refusing to overwrite a device that may hold data. Aborting." >&2
  exit 1
fi

echo "=========================================="
echo " Target device : ${DEVICE}"
echo " Volume group   : ${VG_NAME}"
echo " Logical volumes: ${LV_DATA_NAME} (${LV_DATA_SIZE}) -> ${MOUNT_DATA}"
echo "                  ${LV_LOGS_NAME} (${LV_LOGS_SIZE}) -> ${MOUNT_LOGS}"
echo "=========================================="
lsblk "${DEVICE}"
echo

if [[ "${AUTO_YES}" != true ]]; then
  read -r -p "This will PARTITION and FORMAT ${DEVICE}. Type 'yes' to continue: " CONFIRM
  if [[ "${CONFIRM}" != "yes" ]]; then
    echo "Aborted by user."
    exit 1
  fi
fi

echo "[1/8] Ensuring lvm2 is installed..."
apt-get update -y
apt-get install -y lvm2

echo "[2/8] Creating GPT partition table and single primary partition..."
parted "${DEVICE}" --script mklabel gpt
parted "${DEVICE}" --script mkpart primary 0% 100%
sleep 2
partprobe "${DEVICE}"
sleep 2

PARTITION="${DEVICE}1"
if [[ ! -b "${PARTITION}" ]]; then
  # NVMe-style devices (e.g. /dev/nvme1n1) use a 'p' before the partition number.
  PARTITION="${DEVICE}p1"
fi

if [[ ! -b "${PARTITION}" ]]; then
  echo "ERROR: could not locate the new partition on ${DEVICE}. Check 'lsblk'." >&2
  exit 1
fi

echo "[3/8] Creating physical volume on ${PARTITION}..."
pvcreate -f "${PARTITION}"
pvs

echo "[4/8] Creating volume group '${VG_NAME}'..."
vgcreate "${VG_NAME}" "${PARTITION}"
vgs

echo "[5/8] Creating logical volumes..."
lvcreate -L "${LV_DATA_SIZE}" -n "${LV_DATA_NAME}" "${VG_NAME}"
lvcreate -L "${LV_LOGS_SIZE}" -n "${LV_LOGS_NAME}" "${VG_NAME}"
lvs

echo "[6/8] Creating ext4 filesystems..."
mkfs.ext4 -q "/dev/${VG_NAME}/${LV_DATA_NAME}"
mkfs.ext4 -q "/dev/${VG_NAME}/${LV_LOGS_NAME}"

echo "[7/8] Creating mount points and mounting..."
mkdir -p "${MOUNT_DATA}" "${MOUNT_LOGS}"
mount "/dev/${VG_NAME}/${LV_DATA_NAME}" "${MOUNT_DATA}"
mount "/dev/${VG_NAME}/${LV_LOGS_NAME}" "${MOUNT_LOGS}"

echo "[8/8] Configuring persistent mounts in /etc/fstab..."
FSTAB_DATA="/dev/${VG_NAME}/${LV_DATA_NAME} ${MOUNT_DATA} ext4 defaults,nofail 0 2"
FSTAB_LOGS="/dev/${VG_NAME}/${LV_LOGS_NAME} ${MOUNT_LOGS} ext4 defaults,nofail 0 2"

cp /etc/fstab "/etc/fstab.bak.$(date +%Y%m%d%H%M%S)"

grep -qF "${FSTAB_DATA}" /etc/fstab || echo "${FSTAB_DATA}" >> /etc/fstab
grep -qF "${FSTAB_LOGS}" /etc/fstab || echo "${FSTAB_LOGS}" >> /etc/fstab

echo "Validating fstab entries with 'mount -a'..."
mount -a

echo
echo "=========================================="
echo " LVM setup complete."
echo "=========================================="
df -h "${MOUNT_DATA}" "${MOUNT_LOGS}"
lsblk -f
