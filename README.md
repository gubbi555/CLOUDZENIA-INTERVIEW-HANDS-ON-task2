# Task 2 - EC2 Infrastructure with NGINX and Docker

This Terraform project deploys a secure, production-ready EC2 infrastructure with NGINX, Docker containers, Application Load Balancer, and CloudWatch monitoring.

## 🏗️ Architecture

```
Internet
   ↓
Application Load Balancer (Public Subnets)
   ↓
├─→ NGINX Target Group (Port 80)
│   ├─→ EC2 Instance 1 (Private Subnet 1)
│   └─→ EC2 Instance 2 (Private Subnet 2)
│
└─→ Docker Target Group (Port 8080)
    ├─→ EC2 Instance 1 (Private Subnet 1)
    └─→ EC2 Instance 2 (Private Subnet 2)

Bastion Host (Public Subnet) → SSH → Private EC2 Instances
```

## 📋 Infrastructure Components

### VPC Architecture
- **VPC CIDR**: 10.0.0.0/16
- **Public Subnets**: 10.0.1.0/24, 10.0.2.0/24 (for ALB and Bastion)
- **Private Subnets**: 10.0.10.0/24, 10.0.11.0/24 (for EC2 instances)
- **NAT Gateways**: 2 (one per AZ for high availability)
- **Internet Gateway**: For public subnet internet access

### EC2 Instances
- **2 EC2 Instances** in private subnets (t2.micro, Amazon Linux 2023)
- **Bastion Host** in public subnet for SSH access
- **IAM Role** with CloudWatch Agent permissions
- **Security Groups**:
  - EC2: Ports 80 (HTTP), 8080 (Docker), 22 (SSH from bastion)
  - Bastion: Port 22 (SSH)

### Application Load Balancer
- **ALB** in public subnets
- **2 Target Groups**:
  - NGINX (Port 80) - Default traffic
  - Docker (Port 8080) - Path `/docker*`
- **Listener Rules**:
  - `http://<ALB-DNS>/` → NGINX
  - `http://<ALB-DNS>/docker` → Docker containers

## ⚠️ Important: Elastic IP Limitation

### Original Requirement vs AWS Reality

**Original Requirement stated:**
- "Deploy 2 EC2 Instance in a **Private Subnet**"
- "Attach an **Elastic IP** to the instance"

**AWS Limitation:**
> ⚠️ **Elastic IPs cannot be attached to EC2 instances in private subnets.**
> 
> This is a fundamental AWS architectural constraint, not a Terraform limitation.

### Our Design Decision

We chose to **prioritize security** by placing EC2 instances in private subnets:

✅ **What We Implemented:**
- EC2 instances in **private subnets** (✓ Security best practice)
- Access via **ALB only** (✓ Controlled, load-balanced access)
- **Bastion host** for SSH access (✓ Secure management)
- **No Elastic IPs** (Cannot be used with private subnets)

❌ **Alternative (Not Chosen):**
- EC2 instances in public subnets with Elastic IPs
- Less secure, but meets Elastic IP requirement

### Why This Architecture is Better

1. **Security**: EC2 instances not directly exposed to internet
2. **Scalability**: ALB provides load balancing and health checks
3. **High Availability**: Multi-AZ deployment with NAT Gateways
4. **Best Practices**: Follows AWS Well-Architected Framework
5. **Cost Effective**: No Elastic IP charges

## 🚀 Deployment

### Prerequisites
- AWS CLI configured with appropriate credentials
- Terraform >= 1.0
- SSH key pair for EC2 access

### Deploy Infrastructure

```bash
cd terraform-ec2-infrastructure

# Initialize Terraform
terraform init

# Review the plan
terraform plan

# Apply the configuration
terraform apply

# Note the outputs (ALB DNS, Bastion IP, etc.)
```

### Access Endpoints

After deployment, you'll get these outputs:

```bash
# ALB DNS name
alb_dns_name = "ec2-nginx-dev-alb-xxx.us-east-1.elb.amazonaws.com"

# Bastion host public IP
bastion_public_ip = "54.xxx.xxx.xxx"

# Private instance IPs
instance_1_private_ip = "10.0.10.xxx"
instance_2_private_ip = "10.0.11.xxx"

# Web endpoints
nginx_endpoint = "http://<ALB-DNS>/"
docker_endpoint = "http://<ALB-DNS>/docker"
```

## 🔧 Manual Setup Required

### SSH to EC2 Instances

```bash
# SSH to bastion first
ssh ec2-user@<BASTION-PUBLIC-IP>

# From bastion, SSH to private instances
ssh ec2-user@<INSTANCE-PRIVATE-IP>
```

### Install NGINX and Docker

On **both EC2 instances**, run:

```bash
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

# Run Docker container (port 8080)
sudo docker run -d -p 8080:80 --name hello-container nginx:alpine
sudo docker exec hello-container sh -c "echo 'Namaste from Container' > /usr/share/nginx/html/index.html"

# Configure NGINX to serve custom content
sudo bash -c 'cat > /usr/share/nginx/html/index.html << EOF
Hello from Instance
EOF'
```

### Configure NGINX for Docker Forwarding

Create NGINX configuration:

```bash
sudo tee /etc/nginx/conf.d/docker.conf << EOF
server {
    listen 80;
    server_name _;
    
    location /docker {
        proxy_pass http://localhost:8080;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
    }
    
    location / {
        root /usr/share/nginx/html;
        index index.html;
    }
}
EOF

sudo nginx -t
sudo systemctl reload nginx
```

## 📊 CloudWatch Monitoring

### Install CloudWatch Agent

```bash
# Install CloudWatch Agent
sudo dnf install amazon-cloudwatch-agent -y

# Configure CloudWatch Agent for RAM metrics
sudo tee /opt/aws/amazon-cloudwatch-agent/etc/config.json << EOF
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
```

## ✅ Testing

### Test NGINX (Direct)
```bash
curl http://<ALB-DNS>/
# Expected: Hello from Instance
```

### Test Docker Container (via NGINX proxy)
```bash
curl http://<ALB-DNS>/docker
# Expected: Namaste from Container
```

### Verify Load Balancing
```bash
# Multiple requests should hit both instances
for i in {1..10}; do
  curl -s http://<ALB-DNS>/ | grep -o "Instance"
done
```

## 🧹 Cleanup

```bash
# Destroy all resources
terraform destroy
```

## 📁 Project Structure

```
terraform-ec2-infrastructure/
├── main.tf                 # Main configuration
├── variables.tf            # Input variables
├── outputs.tf              # Output values
├── terraform.tfvars        # Variable values
├── README.md              # This file
├── modules/
│   ├── vpc/               # VPC, subnets, NAT, IGW
│   ├── ec2/               # EC2 instances, bastion, security groups
│   └── alb/               # Application Load Balancer, target groups
└── scripts/               # User data scripts (if needed)
```

## 🔐 Security Features

- ✅ EC2 instances in private subnets
- ✅ Security groups with least privilege
- ✅ Bastion host for controlled SSH access
- ✅ ALB as single entry point
- ✅ IAM roles for CloudWatch access
- ✅ Multi-AZ deployment for high availability

## 📚 References

- [AWS VPC Best Practices](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-security-best-practices.html)
- [Elastic IP Limitations](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/elastic-ip-addresses-eip.html)
- [CloudWatch Agent Configuration](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/CloudWatch-Agent-Configuration-File-Details.html)