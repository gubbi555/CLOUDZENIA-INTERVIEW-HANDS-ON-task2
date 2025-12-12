# Quick Deployment Guide

## 🚀 Step-by-Step Deployment

### 1. Initialize Terraform
```bash
cd terraform-ec2-infrastructure
terraform init
```

### 2. Review the Plan
```bash
terraform plan
```

### 3. Deploy Infrastructure
```bash
terraform apply
# Type 'yes' when prompted
```

### 4. Save the Outputs
```bash
terraform output > outputs.txt
```

## 📝 Post-Deployment Tasks

### Connect to Bastion Host
```bash
# Use the bastion_public_ip from outputs
ssh ec2-user@<BASTION_PUBLIC_IP>
```

### Connect to Private EC2 Instances
```bash
# From bastion, SSH to private instances
ssh ec2-user@<INSTANCE_1_PRIVATE_IP>
ssh ec2-user@<INSTANCE_2_PRIVATE_IP>
```

### Install NGINX & Docker (Run on BOTH instances)

```bash
#!/bin/bash
# Save this as setup.sh and run with: bash setup.sh

# Update system
sudo dnf update -y

# Install NGINX
sudo dnf install nginx -y
sudo systemctl start nginx
sudo systemctl enable nginx

# Install Docker
sudo dnf install docker -y
sudo systemctl start docker
sudo systemctl enable docker
sudo usermod -aG docker ec2-user

# Create custom NGINX content
sudo bash -c 'echo "Hello from Instance" > /usr/share/nginx/html/index.html'

# Run Docker container
sudo docker run -d -p 8080:80 --name hello-container nginx:alpine
sudo docker exec hello-container sh -c "echo 'Namaste from Container' > /usr/share/nginx/html/index.html"

# Configure NGINX for Docker proxy
sudo tee /etc/nginx/conf.d/docker.conf << 'EOF'
server {
    listen 80;
    server_name _;
    
    location /docker {
        proxy_pass http://localhost:8080;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
    
    location / {
        root /usr/share/nginx/html;
        index index.html;
    }
}
EOF

# Test and reload NGINX
sudo nginx -t
sudo systemctl reload nginx

echo "Setup complete!"
```

### Install CloudWatch Agent (Run on BOTH instances)

```bash
#!/bin/bash
# Save this as cloudwatch-setup.sh and run with: bash cloudwatch-setup.sh

# Install CloudWatch Agent
sudo dnf install amazon-cloudwatch-agent -y

# Create configuration file
sudo tee /opt/aws/amazon-cloudwatch-agent/etc/config.json << 'EOF'
{
  "metrics": {
    "namespace": "EC2/Custom",
    "metrics_collected": {
      "mem": {
        "measurement": [
          {
            "name": "mem_used_percent",
            "rename": "MemoryUtilization",
            "unit": "Percent"
          }
        ],
        "metrics_collection_interval": 60
      }
    }
  },
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/nginx/access.log",
            "log_group_name": "/ec2/nginx/access",
            "log_stream_name": "{instance_id}"
          }
        ]
      }
    }
  }
}
EOF

# Start CloudWatch Agent
sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
    -a fetch-config \
    -m ec2 \
    -s \
    -c file:/opt/aws/amazon-cloudwatch-agent/etc/config.json

echo "CloudWatch Agent configured!"
```

## ✅ Testing Endpoints

### Test NGINX
```bash
# Get ALB DNS from outputs
ALB_DNS=$(terraform output -raw alb_dns_name)

# Test NGINX
curl http://$ALB_DNS/
# Expected output: Hello from Instance
```

### Test Docker Container
```bash
# Test Docker via NGINX proxy
curl http://$ALB_DNS/docker
# Expected output: Namaste from Container
```

### Test Load Balancing
```bash
# Run multiple requests - should distribute across instances
for i in {1..10}; do
  curl -s http://$ALB_DNS/
done
```

## 📊 Check CloudWatch Metrics

1. Go to AWS Console → CloudWatch
2. Metrics → EC2/Custom → MemoryUtilization
3. Logs → Log Groups → /ec2/nginx/access

## 🧹 Cleanup

```bash
# Destroy all resources
terraform destroy
# Type 'yes' when prompted
```

## 🐛 Troubleshooting

### Can't connect to bastion
- Check security group allows SSH (port 22)
- Verify bastion has public IP
- Check your network allows outbound SSH

### Can't connect to private instances from bastion
- Ensure bastion security group ID is in EC2 security group rules
- Verify private instances are running
- Check route tables for private subnets

### ALB returns 502/503
- Instances may not be healthy
- Check target group health in AWS Console
- Verify NGINX is running: `sudo systemctl status nginx`
- Check security groups allow ALB → EC2 traffic

### Docker not responding
- Verify Docker is running: `sudo systemctl status docker`
- Check container: `sudo docker ps`
- Restart container: `sudo docker restart hello-container`

## 📋 Useful Commands

```bash
# Check Terraform state
terraform state list

# Get specific output
terraform output alb_dns_name
terraform output bastion_public_ip

# Refresh state
terraform refresh

# Format Terraform files
terraform fmt -recursive

# Validate configuration
terraform validate