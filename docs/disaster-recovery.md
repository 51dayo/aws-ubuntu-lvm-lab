# Disaster Recovery

## Scenario

Simulate accidental deletion of application data and recover it from an
LVM snapshot without restoring from a full backup or rebuilding the volume.

## Automated test

```
sudo ./scripts/recovery-test.sh
```

Performs, in order: create test data -> snapshot -> simulate deletion ->
mount snapshot read-only -> recover file -> validate -> clean up (unmount
and remove the snapshot).

## Manual walkthrough

```
sudo lvcreate --size 1G --snapshot --name lv_data_snapshot /dev/vg_data/lv_data
sudo lvs

sudo rm /data/application/config.txt
ls -la /data/application

sudo mkdir -p /mnt/lvm-recovery
sudo mount -o ro /dev/vg_data/lv_data_snapshot /mnt/lvm-recovery
ls -la /mnt/lvm-recovery/application

sudo cp /mnt/lvm-recovery/application/config.txt /data/application/
cat /data/application/config.txt

sudo umount /mnt/lvm-recovery
sudo lvremove -f /dev/vg_data/lv_data_snapshot
```

## Caveat (important for interviews and documentation)

An LVM snapshot is **not** a substitute for a complete backup strategy. It
demonstrates point-in-time recovery at the logical-volume layer only. A
production recovery architecture must also account for backup retention,
snapshot lifecycle, application-consistency (quiescing writes before
snapshotting), and cross-AZ/cross-region requirements — for AWS specifically,
that typically means pairing this with AWS Backup or EBS snapshots at the
cloud layer, not relying on LVM snapshots alone.
