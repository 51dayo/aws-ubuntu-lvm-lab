# Troubleshooting Log

Real issues encountered while building this lab, kept here as a reference
rather than smoothed out of the history.

## `t2.micro` rejected for Free Tier

**Symptom:**
```
InvalidParameterCombination: The specified instance type is not eligible for Free Tier.
```

**Cause:** Free Tier eligibility is account/region-specific and changes over time;
`t2.micro` was not eligible on this account in `us-east-1`.

**Fix:** Query eligible types directly instead of assuming:
```
aws ec2 describe-instance-types \
  --filters Name=free-tier-eligible,Values=true \
  --region us-east-1 \
  --query "InstanceTypes[].InstanceType"
```
Used `t3.micro`, which was eligible.

## Pasting Terraform HCL directly into Bash

**Symptom:**
```
Terraform has no command named "{"
bash: required_providers: command not found
aws: invalid choice '='
syntax error near unexpected token '}'
```

**Cause:** HCL syntax was pasted into an interactive shell instead of a `.tf` file.

**Fix:** HCL belongs in `.tf` files under `terraform/`, applied via `terraform apply` —
never typed directly into Bash.

## `terraform -install-autocomplete` failure

**Symptom:** `Error executing CLI: Did not find any shells to install`

**Cause:** Shell detection issue in the local environment (`$SHELL` was
`/bin/bash` but the installer didn't find a recognized profile file).

**Status:** Cosmetic — unrelated to infrastructure or the LVM build. Not blocking.

## SSH connection timeout

**Symptom:**
```
ssh: connect to host <ip> port 22: Operation timed out
```

**Cause:** The security group did not allow inbound SSH from the operator's
current public IP (or the IP had changed since the group was created).

**Fix:** The `terraform/network.tf` security group now takes `ssh_allowed_cidr`
as a variable, scoped to the operator's current `/32`. Re-running
`curl -s ifconfig.me` and updating `terraform.tfvars` resolves IP-change issues.
