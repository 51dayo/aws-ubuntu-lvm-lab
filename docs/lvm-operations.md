# LVM Operations

## Layer model

```
EBS volume -> Linux block device -> partition -> Physical Volume (PV)
  -> Volume Group (VG) -> Logical Volumes (LV) -> filesystem -> mount point
```

## Identify the data disk (never assume)

```
lsblk
sudo fdisk -l
lsblk -f
```

Confirm the target device by size (matches the Terraform `data_volume_size`)
and by the absence of an existing filesystem before touching it.

## Build (automated)

```
sudo ./scripts/setup-lvm.sh /dev/<data-disk>
```

This partitions the disk, creates the PV/VG/LVs, formats ext4, creates mount
points, mounts the volumes, and writes persistent `/etc/fstab` entries. It
refuses to run against the root disk or a device that already has a
filesystem signature.

## Build (manual reference)

```
sudo parted /dev/<DATA_DISK> --script mklabel gpt
sudo parted /dev/<DATA_DISK> --script mkpart primary 0% 100%

sudo pvcreate /dev/<DATA_PARTITION>
sudo pvs

sudo vgcreate vg_data /dev/<DATA_PARTITION>
sudo vgs

sudo lvcreate -L 7G -n lv_data vg_data
sudo lvcreate -L 2G -n lv_logs vg_data
sudo lvs

sudo mkfs.ext4 /dev/vg_data/lv_data
sudo mkfs.ext4 /dev/vg_data/lv_logs

sudo mkdir -p /data/logs
sudo mount /dev/vg_data/lv_data /data
sudo mount /dev/vg_data/lv_logs /data/logs
```

Persist in `/etc/fstab`:

```
/dev/vg_data/lv_data /data ext4 defaults,nofail 0 2
/dev/vg_data/lv_logs /data/logs ext4 defaults,nofail 0 2
```

Test persistence without rebooting:

```
sudo umount /data/logs
sudo umount /data
sudo mount -a
df -h
```

## Monitor

```
./scripts/lvm-monitor.sh
```

Reports `lsblk`, `pvs`, `vgs`, `lvs`, and filesystem usage in one pass.

## Expand online

```
sudo ./scripts/expand-lvm.sh lv_data +1G
```

Key point: extending the logical volume (`lvextend`) does **not** grow the
filesystem automatically — `resize2fs` is a required second step. This is
one of the most common gaps in Linux storage administration and a strong
interview talking point.
