# AWS Ubuntu LVM Storage Management & Disaster Recovery Lab

Infrastructure-as-Code + Linux storage administration lab: Terraform provisions an
Ubuntu EC2 instance and an encrypted EBS data volume, and Linux LVM turns that raw
volume into a resizable, snapshot-able, recoverable storage layer.

![Terraform](https://img.shields.io/badge/Terraform-1.5%2B-844FBA?logo=terraform&logoColor=white)
![AWS](https://img.shields.io/badge/AWS-EC2%20%7C%20EBS-FF9900?logo=amazonaws&logoColor=white)
![Ubuntu](https://img.shields.io/badge/Ubuntu-24.04%20LTS-E95420?logo=ubuntu&logoColor=white)
![Bash](https://img.shields.io/badge/Bash-automation-4EAA25?logo=gnubash&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-blue.svg)

---

## Overview

This project provisions an Ubuntu 24.04 EC2 instance and a dedicated, encrypted
gp3 EBS data volume entirely through Terraform, then builds an enterprise-style
Linux storage stack on top of it: partition → physical volume → volume group →
logical volumes → ext4 filesystems → persistent mounts. It then demonstrates two
operations every storage administrator is expected to know cold — **online
volume expansion** and **snapshot-based disaster recovery** — and wraps the
whole workflow in reusable Bash automation.

The project was deliberately rebuilt from a working first version specifically
to produce clean, reproducible documentation and evidence: nothing here was
created manually in the AWS Console — the entire stack, including the data
disk, is defined in source control.

## Objectives

- Provision cloud infrastructure with Terraform instead of manual console clicks,
  including deriving the EBS volume's Availability Zone from the EC2 instance
  rather than hard-coding it.
- Configure Linux LVM (PV → VG → LV) on a raw EBS block device.
- Implement persistent, `fstab`-backed mounts that survive a reboot.
- Perform **online** logical volume expansion and explain why extending the LV
  is not sufficient on its own — the filesystem must be resized too.
- Create an LVM snapshot, simulate data loss, and recover the lost file without
  a full restore.
- Automate the above with defensive Bash scripts (guard rails against running
  against the wrong disk, the root disk, or an already-formatted device).
- Produce documentation and evidence suitable for a technical portfolio and
  interview discussion.

## Architecture

```
AWS
 |
 +-- EC2 Ubuntu 24.04 (t3.micro)
 |     |
 |     +-- Security Group (SSH restricted to admin IP /32)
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

A polished version of this diagram lives at `docs/images/architecture.png`
(see [`docs/architecture.md`](docs/architecture.md) for the source and the
reasoning behind each design decision — AZ derivation, gp3 + encryption,
`/32` SSH scoping).

## AWS Infrastructure

| Resource | Configuration |
|---|---|
| EC2 instance | Ubuntu 24.04 LTS, `t3.micro` (Free Tier eligible) |
| Region | `us-east-1` |
| Data volume | 10 GiB, `gp3`, encrypted at rest |
| Volume AZ | Derived from the EC2 instance's AZ (not hard-coded) |
| Security group | Inbound SSH restricted to operator's public IP (`/32`) |
| Key pair | Locally generated SSH key, public half provisioned via Terraform |

## Terraform Design

Split into single-purpose files rather than one `main.tf`:

| File | Responsibility |
|---|---|
| `versions.tf` | Terraform + AWS provider version constraints |
| `provider.tf` | AWS provider configuration |
| `variables.tf` | Input variables (region, instance type, volume size, SSH CIDR) |
| `data.tf` | Latest Ubuntu 24.04 AMI lookup (Canonical-owned) |
| `network.tf` | SSH key pair + security group |
| `compute.tf` | EC2 instance |
| `storage.tf` | Encrypted gp3 EBS volume + attachment (AZ derived from the instance) |
| `outputs.tf` | Instance ID, AZ, public IP, volume ID, ready-to-use SSH command |

Full deployment walkthrough: [`docs/deployment.md`](docs/deployment.md).

## Linux Storage Architecture

Raw EBS device → GPT partition → LVM physical volume → volume group (`vg_data`)
→ two logical volumes (`lv_data`, `lv_logs`) → ext4 filesystems → persistent
mounts at `/data` and `/data/logs`. Full command reference, including why the
data disk is identified via `lsblk`/`fdisk -l` rather than assumed, is in
[`docs/lvm-operations.md`](docs/lvm-operations.md).

## Storage Expansion

`lv_data` is grown online with `lvextend`, then the ext4 filesystem is grown to
match with `resize2fs` — two distinct steps, because growing the logical volume
does not automatically grow the filesystem sitting on top of it. Demonstrated
with before/after `df -h` and `lvs` output. Details:
[`docs/lvm-operations.md`](docs/lvm-operations.md).

## Disaster Recovery

An LVM snapshot of `lv_data` is taken, a file is deleted to simulate accidental
data loss, and the file is recovered by mounting the snapshot read-only and
copying it back — no full restore required. Full walkthrough and the
production-readiness caveat (a snapshot is not a backup strategy) are in
[`docs/disaster-recovery.md`](docs/disaster-recovery.md).

## Monitoring

`scripts/lvm-monitor.sh` produces a single consolidated health report —
block devices, PVs, VGs, LVs, and filesystem usage — safe to run on demand
or on a schedule.

## Automation Scripts

| Script | Purpose |
|---|---|
| [`scripts/setup-lvm.sh`](scripts/setup-lvm.sh) | Builds the full LVM stack on a target device: partition, PV, VG, LVs, ext4, mounts, persistent `fstab` entries. Refuses to run against the root disk or an already-formatted device. |
| [`scripts/lvm-monitor.sh`](scripts/lvm-monitor.sh) | Read-only storage health report (`lsblk`, `pvs`, `vgs`, `lvs`, `df`). |
| [`scripts/expand-lvm.sh`](scripts/expand-lvm.sh) | Extends a logical volume and resizes its ext4 filesystem online, with before/after validation. |
| [`scripts/recovery-test.sh`](scripts/recovery-test.sh) | End-to-end recovery test: create data → snapshot → simulate deletion → recover → clean up. |

All scripts use `set -euo pipefail`, validate their inputs, and require
explicit confirmation (or an explicit `--yes` flag) before anything destructive.

## Validation

Every phase is validated two ways: through Terraform (`terraform output`,
`terraform state list`) and independently through the AWS CLI
(`aws ec2 describe-instances`, `aws ec2 describe-volumes`) — and, on the Linux
side, through `lsblk`, `pvs`, `vgs`, `lvs`, and `df -h` after every structural
change. See [`docs/deployment.md`](docs/deployment.md) for the exact commands.

## Project Evidence

Screenshots captured throughout the build live in [`screenshots/`](screenshots/),
numbered in build order (Terraform init → apply → outputs, AWS console
validation, PV/VG/LV creation, mounted storage, monitoring output, expansion
before/after, snapshot creation, simulated data loss, and recovery). No AWS
credentials, private keys, or passwords appear in any screenshot.

## Lessons Learned

- Free Tier eligibility is account- and region-specific and shifts over time —
  query it (`aws ec2 describe-instance-types --filters Name=free-tier-eligible,Values=true`)
  rather than assuming a familiar instance type is still eligible.
- Terraform HCL belongs in `.tf` files, never pasted directly into a Bash shell.
- `lvextend` growing a logical volume does **not** grow the filesystem on top
  of it — `resize2fs` (or `xfs_growfs` for XFS) is always a required second step.
- An LVM snapshot proves point-in-time recovery at the logical-volume layer; it
  is not, by itself, a complete backup strategy for production systems.
- A full troubleshooting log, including a real SSH timeout caused by an
  overly-narrow security group and its fix, is kept in
  [`docs/troubleshooting.md`](docs/troubleshooting.md) rather than smoothed
  out of the history.

## Security Considerations

- The EBS data volume is encrypted at rest (`encrypted = true`, `gp3`).
- Inbound SSH is restricted to the operator's public IP (`/32`), not `0.0.0.0/0`.
- The EBS volume's Availability Zone is derived from the EC2 instance rather
  than hard-coded, eliminating a class of attach failures and drift.
- No AWS credentials, private keys, `.tfvars`, or Terraform state are committed
  to this repository — see [`.gitignore`](.gitignore).

## Cleanup

```bash
cd terraform
terraform plan -destroy
terraform destroy
terraform state list   # should return nothing
```

The project is fully reproducible from a clean environment — clone, deploy,
demonstrate, destroy.

## Repository Structure

```
aws-ubuntu-lvm-lab/
├── README.md
├── LICENSE
├── .gitignore
├── terraform/
│   ├── versions.tf
│   ├── provider.tf
│   ├── variables.tf
│   ├── data.tf
│   ├── network.tf
│   ├── compute.tf
│   ├── storage.tf
│   ├── outputs.tf
│   └── terraform.tfvars.example
├── scripts/
│   ├── setup-lvm.sh
│   ├── lvm-monitor.sh
│   ├── expand-lvm.sh
│   └── recovery-test.sh
├── docs/
│   ├── architecture.md
│   ├── deployment.md
│   ├── lvm-operations.md
│   ├── disaster-recovery.md
│   ├── troubleshooting.md
│   └── images/
│       └── architecture.png
└── screenshots/
    ├── 01-terraform-init.png
    ├── 02-terraform-validate.png
    ├── 03-terraform-plan.png
    ├── 04-terraform-apply.png
    ├── 05-terraform-outputs.png
    ├── 06-ec2-validation.png
    ├── 07-ebs-validation.png
    ├── 08-ubuntu-host.png
    ├── 09-pv.png
    ├── 10-vg.png
    ├── 11-lv.png
    ├── 12-filesystems.png
    ├── 13-mounted-storage.png
    ├── 14-lvm-monitor.png
    ├── 15-lvm-expansion-before.png
    ├── 16-lvm-expansion-after.png
    ├── 17-lvm-snapshot.png
    ├── 18-simulated-data-loss.png
    └── 19-data-recovery.png
```

## Skills Demonstrated

AWS EC2 · Amazon EBS · Security Groups · Terraform (IaC) · Ubuntu Linux ·
Linux block storage · LVM (PV/VG/LV) · ext4 filesystem management · Bash
scripting and automation · storage monitoring · disaster recovery · systems
troubleshooting · Git/GitHub

## About

Built by [Benjamin Adeyemo](https://github.com/51dayo) as part of a hands-on
Cloud Infrastructure / DevOps / Cloud Security portfolio.
[LinkedIn](https://linkedin.com/in/benjadeyemo)
