# Architecture

## Overview

This lab provisions a single Ubuntu 24.04 EC2 instance and a dedicated, encrypted
gp3 EBS data volume entirely through Terraform, then layers Linux LVM on top of
the raw block device to demonstrate enterprise-style storage administration.

## Diagram

See `docs/images/architecture.png` for the exported diagram. Source layout:

```
AWS
 |
 +-- EC2 Ubuntu 24.04 (t3.micro)
 |     |
 |     +-- Security Group (SSH restricted to admin IP)
 |     +-- SSH Key Pair
 |
 +-- Encrypted gp3 EBS (10 GiB) -- attached at /dev/sdf
       |
       v
     Linux block device
       |
       v
     GPT partition
       |
       v
     Physical Volume (PV)
       |
       v
     Volume Group: vg_data
       |
       +-- lv_data (~7-8 GiB) -> /data
       |
       +-- lv_logs (~2 GiB)   -> /data/logs
       |
       +-- lv_data_snapshot (point-in-time)
               |
               v
           Recovery mount (read-only)
```

## Design decisions

- **EBS volume AZ is derived from the EC2 instance**, not hard-coded. AWS only
  allows attaching a volume to an instance in the same Availability Zone, and
  AZ names shift between accounts/regions, so deriving it (`aws_instance.ubuntu.availability_zone`)
  removes an entire class of "volume in wrong AZ" failures.
- **The EBS volume is encrypted gp3** rather than unencrypted/gp2: gp3 decouples
  IOPS/throughput from size and is the current AWS-recommended default; encryption
  at rest is a baseline security expectation for any data volume.
- **SSH ingress is restricted to a single `/32` CIDR** (the operator's public IP)
  rather than `0.0.0.0/0`, following least-privilege network exposure.
- **The data disk is provisioned by Terraform**, not created manually in the
  AWS Console. This keeps the entire infrastructure lifecycle — including
  storage — reproducible from source control.
