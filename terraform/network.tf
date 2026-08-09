resource "aws_key_pair" "ubuntu" {
  key_name   = "terraform-ubuntu-key"
  public_key = file(var.ssh_public_key_path)
}

resource "aws_security_group" "ubuntu" {
  name        = "terraform-ubuntu-sg"
  description = "SSH access for Ubuntu LVM lab"

  ingress {
    description = "SSH from administrator IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"

    cidr_blocks = [
      var.ssh_allowed_cidr
    ]
  }

  egress {
    description = "Allow outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"

    cidr_blocks = [
      "0.0.0.0/0"
    ]
  }

  tags = {
    Name      = "terraform-ubuntu-sg"
    Project   = "aws-ubuntu-lvm-lab"
    ManagedBy = "Terraform"
  }
}
