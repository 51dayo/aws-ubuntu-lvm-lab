output "instance_id" {
  description = "EC2 instance ID"
  value       = aws_instance.ubuntu.id
}

output "availability_zone" {
  description = "EC2 Availability Zone"
  value       = aws_instance.ubuntu.availability_zone
}

output "public_ip" {
  description = "EC2 public IP address"
  value       = aws_instance.ubuntu.public_ip
}

output "data_volume_id" {
  description = "EBS data volume ID"
  value       = aws_ebs_volume.data.id
}

output "ssh_command" {
  description = "SSH command to connect to the instance"
  value       = "ssh -i ~/.ssh/aws-terraform ubuntu@${aws_instance.ubuntu.public_ip}"
}
