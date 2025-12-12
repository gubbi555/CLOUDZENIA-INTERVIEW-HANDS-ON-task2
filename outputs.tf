output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "alb_dns_name" {
  description = "ALB DNS name"
  value       = module.alb.alb_dns_name
}

output "bastion_public_ip" {
  description = "Bastion host public IP for SSH access"
  value       = module.ec2.bastion_public_ip
}

output "instance_1_private_ip" {
  description = "EC2 Instance 1 Private IP"
  value       = module.ec2.instance_1_private_ip
}

output "instance_2_private_ip" {
  description = "EC2 Instance 2 Private IP"
  value       = module.ec2.instance_2_private_ip
}

output "nginx_endpoint" {
  description = "NGINX endpoint via ALB"
  value       = "http://${module.alb.alb_dns_name}/"
}

output "docker_endpoint" {
  description = "Docker container endpoint via ALB"
  value       = "http://${module.alb.alb_dns_name}/docker"
}

output "ssh_command" {
  description = "SSH to private instances via bastion"
  value       = "ssh -J ec2-user@${module.ec2.bastion_public_ip} ec2-user@<instance-private-ip>"
}
