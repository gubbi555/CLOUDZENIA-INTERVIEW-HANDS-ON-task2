output "instance_1_id" {
  description = "Instance 1 ID"
  value       = aws_instance.instance_1.id
}

output "instance_2_id" {
  description = "Instance 2 ID"
  value       = aws_instance.instance_2.id
}

output "instance_1_private_ip" {
  description = "Instance 1 Private IP"
  value       = aws_instance.instance_1.private_ip
}

output "instance_2_private_ip" {
  description = "Instance 2 Private IP"
  value       = aws_instance.instance_2.private_ip
}

output "bastion_id" {
  description = "Bastion host ID"
  value       = aws_instance.bastion.id
}

output "bastion_public_ip" {
  description = "Bastion host public IP"
  value       = aws_instance.bastion.public_ip
}

output "ec2_security_group_id" {
  description = "EC2 security group ID"
  value       = aws_security_group.ec2.id
}

output "bastion_security_group_id" {
  description = "Bastion security group ID"
  value       = aws_security_group.bastion.id
}