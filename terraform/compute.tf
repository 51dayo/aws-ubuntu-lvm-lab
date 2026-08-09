resource "aws_instance" "ubuntu" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = var.instance_type

  key_name = aws_key_pair.ubuntu.key_name

  vpc_security_group_ids = [
    aws_security_group.ubuntu.id
  ]

  tags = {
    Name        = "terraform-ubuntu"
    Project     = "aws-ubuntu-lvm-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}
