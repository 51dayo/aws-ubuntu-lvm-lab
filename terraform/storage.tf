# The data volume's AZ is derived from the EC2 instance so the two
# resources are always attach-compatible, even if AWS places the
# instance in a different AZ than expected.
resource "aws_ebs_volume" "data" {
  availability_zone = aws_instance.ubuntu.availability_zone
  size              = var.data_volume_size
  type              = "gp3"

  encrypted = true

  tags = {
    Name        = "terraform-ubuntu-data"
    Project     = "aws-ubuntu-lvm-lab"
    Environment = "lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_volume_attachment" "data" {
  device_name = "/dev/sdf"
  volume_id   = aws_ebs_volume.data.id
  instance_id = aws_instance.ubuntu.id
}
