variable "aws_region" {
  description = "AWS region for the lab"
  type        = string
  default     = "us-east-1"
}

variable "instance_type" {
  description = "EC2 instance type (must be Free Tier eligible)"
  type        = string
  default     = "t3.micro"
}

variable "data_volume_size" {
  description = "EBS data volume size in GiB"
  type        = number
  default     = 10
}

variable "ssh_public_key_path" {
  description = "Path to the local SSH public key used to provision the EC2 key pair"
  type        = string
  default     = "~/.ssh/aws-terraform.pub"
}

variable "ssh_allowed_cidr" {
  description = "CIDR block allowed to SSH into the instance (use your public IP /32)"
  type        = string
}
