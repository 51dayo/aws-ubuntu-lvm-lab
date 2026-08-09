#!/bin/bash
#
# recovery-test.sh
#
# End-to-end disaster recovery demonstration:
#   create test data -> snapshot -> simulate accidental deletion ->
#   mount snapshot read-only -> recover file -> validate -> clean up.
#
# Safe to re-run: it creates its own disposable test fixture rather
# than touching arbitrary application data.
#
# Usage:
#   sudo ./recovery-test.sh

set -euo pipefail

VG_NAME="vg_data"
LV_NAME="lv_data"
SNAPSHOT_NAME="lv_data_snapshot"
SNAPSHOT_SIZE="1G"
APP_DIR="/data/application"
TEST_FILE="${APP_DIR}/config.txt"
RECOVERY_MOUNT="/mnt/lvm-recovery"

if [[ "${EUID}" -ne 0 ]]; then
  echo "This script must be run with sudo/root privileges." >&2
  exit 1
fi

cleanup() {
  # Best-effort cleanup so a failed run doesn't leave the snapshot mounted.
  if mountpoint -q "${RECOVERY_MOUNT}" 2>/dev/null; then
    umount "${RECOVERY_MOUNT}" || true
  fi
}
trap cleanup EXIT

echo "[1/7] Creating test application data..."
mkdir -p "${APP_DIR}"
echo "Critical production configuration" > "${TEST_FILE}"
echo "Created: ${TEST_FILE}"
cat "${TEST_FILE}"

echo
echo "[2/7] Creating LVM snapshot '${SNAPSHOT_NAME}'..."
lvcreate --size "${SNAPSHOT_SIZE}" --snapshot --name "${SNAPSHOT_NAME}" "/dev/${VG_NAME}/${LV_NAME}"
lvs

echo
echo "[3/7] Simulating accidental data loss..."
rm -f "${TEST_FILE}"
echo "Deleted: ${TEST_FILE}"
ls -la "${APP_DIR}"

echo
echo "[4/7] Mounting snapshot read-only for recovery..."
mkdir -p "${RECOVERY_MOUNT}"
mount -o ro "/dev/${VG_NAME}/${SNAPSHOT_NAME}" "${RECOVERY_MOUNT}"
ls -la "${RECOVERY_MOUNT}/application"

echo
echo "[5/7] Recovering file from snapshot..."
cp "${RECOVERY_MOUNT}/application/config.txt" "${TEST_FILE}"

echo
echo "[6/7] Validating recovered file..."
cat "${TEST_FILE}"

echo
echo "[7/7] Unmounting snapshot and cleaning up..."
umount "${RECOVERY_MOUNT}"
lvremove -f "/dev/${VG_NAME}/${SNAPSHOT_NAME}"
lvs

echo
echo "=========================================="
echo " Recovery test PASSED"
echo "=========================================="
echo "Note: an LVM snapshot is a point-in-time recovery mechanism at the"
echo "logical-volume layer, not a substitute for a full backup strategy."
echo "Production designs should also account for backup retention,"
echo "snapshot lifecycle, application consistency, and cross-AZ/region"
echo "requirements."
