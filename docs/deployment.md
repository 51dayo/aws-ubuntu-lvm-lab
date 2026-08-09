# Deployment Guide

## Prerequisites

- Terraform >= 1.5.0
- AWS CLI v2, authenticated (`aws sts get-caller-identity` should succeed)
- An SSH key pair generated locally, e.g.:
  ```
  ssh-keygen -t ed25519 -f ~/.ssh/aws-terraform -C "aws-ubuntu-lvm-lab"
  ```
- Your current public IP, for restricting SSH access:
  ```
  curl -s ifconfig.me
  ```

## Steps

1. Copy the example variables file and fill in your values:
   ```
   cd terraform
   cp terraform.tfvars.example terraform.tfvars
   ```
   Edit `terraform.tfvars` and set `ssh_allowed_cidr` to `<your-ip>/32`.
   **Never commit `terraform.tfvars`** — it is already excluded via `.gitignore`.

2. Initialize, validate, and review the plan:
   ```
   terraform init
   terraform fmt -recursive
   terraform validate
   terraform plan
   ```

3. Apply:
   ```
   terraform apply
   ```

4. Capture the outputs:
   ```
   terraform output
   ```

5. Validate resources independently via the AWS CLI:
   ```
   aws ec2 describe-instances \
     --instance-ids "$(terraform output -raw instance_id)" \
     --region us-east-1 \
     --query "Reservations[0].Instances[0].{ID:InstanceId,State:State.Name,AZ:Placement.AvailabilityZone,PublicIP:PublicIpAddress}" \
     --output table

   aws ec2 describe-volumes \
     --volume-ids "$(terraform output -raw data_volume_id)" \
     --region us-east-1 \
     --query "Volumes[0].{ID:VolumeId,State:State,Size:Size,Type:VolumeType,AZ:AvailabilityZone,Encrypted:Encrypted}" \
     --output table
   ```

6. Connect:
   ```
   $(terraform output -raw ssh_command)
   ```

## Teardown

```
cd terraform
terraform plan -destroy
terraform destroy
terraform state list   # should return nothing
```
