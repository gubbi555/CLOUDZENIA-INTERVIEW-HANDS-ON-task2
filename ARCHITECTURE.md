# Architecture Diagram

## 🏗️ Complete Infrastructure

```
┌─────────────────────────────────────────────────────────────────┐
│                         AWS Region (us-east-1)                   │
│                                                                   │
│  ┌─────────────────────────────────────────────────────────────┐│
│  │                    VPC (10.0.0.0/16)                        ││
│  │                                                              ││
│  │  ┌────────────────────────────────────────────────────────┐ ││
│  │  │              Internet Gateway                           │ ││
│  │  └────────────────────────────────────────────────────────┘ ││
│  │                           │                                  ││
│  │  ┌────────────────────────┴──────────────────────────────┐  ││
│  │  │         PUBLIC SUBNETS (10.0.1.0/24, 10.0.2.0/24)     │  ││
│  │  │                                                         │  ││
│  │  │  ┌──────────────────┐        ┌──────────────────┐    │  ││
│  │  │  │  Bastion Host    │        │  NAT Gateway 1   │    │  ││
│  │  │  │  (SSH Access)    │        │  (with EIP)      │    │  ││
│  │  │  │  Port: 22        │        └──────────────────┘    │  ││
│  │  │  └──────────────────┘                                 │  ││
│  │  │                                                         │  ││
│  │  │  ┌────────────────────────────────────────────────┐   │  ││
│  │  │  │   Application Load Balancer                    │   │  ││
│  │  │  │   - HTTP Listener (Port 80)                   │   │  ││
│  │  │  │   - HTTPS Listener (Port 443) [Optional]      │   │  ││
│  │  │  │                                                │   │  ││
│  │  │  │   Routes:                                      │   │  ││
│  │  │  │   /       → NGINX Target Group (Port 80)      │   │  ││
│  │  │  │   /docker → Docker Target Group (Port 8080)   │   │  ││
│  │  │  └────────────────────────────────────────────────┘   │  ││
│  │  └─────────────────────────────────────────────────────┘  ││
│  │                           │                                  ││
│  │  ┌────────────────────────┴──────────────────────────────┐  ││
│  │  │       PRIVATE SUBNETS (10.0.10.0/24, 10.0.11.0/24)   │  ││
│  │  │                                                         │  ││
│  │  │  ┌──────────────────┐        ┌──────────────────┐    │  ││
│  │  │  │  EC2 Instance 1  │        │  EC2 Instance 2  │    │  ││
│  │  │  │  (AZ-1)          │        │  (AZ-2)          │    │  ││
│  │  │  │                  │        │                  │    │  ││
│  │  │  │  • NGINX:80      │        │  • NGINX:80      │    │  ││
│  │  │  │  • Docker:8080   │        │  • Docker:8080   │    │  ││
│  │  │  │  • CloudWatch    │        │  • CloudWatch    │    │  ││
│  │  │  │  • IAM Role      │        │  • IAM Role      │    │  ││
│  │  │  └──────────────────┘        └──────────────────┘    │  ││
│  │  │         │                              │               │  ││
│  │  │         └──────────────┬───────────────┘               │  ││
│  │  │                        │                                │  ││
│  │  │                  NAT Gateway                            │  ││
│  │  │              (Outbound Internet)                        │  ││
│  │  └─────────────────────────────────────────────────────┘  ││
│  └──────────────────────────────────────────────────────────┘ ││
└───────────────────────────────────────────────────────────────┘│
```

## 🔄 Traffic Flow

### Web Traffic (External Users)
```
User Request
    ↓
Internet
    ↓
Application Load Balancer (Public)
    ↓
┌─────────────┴─────────────┐
│                            │
↓ (Path: /)            ↓ (Path: /docker)
NGINX Target Group     Docker Target Group
    ↓                            ↓
EC2 Instance 1/2           EC2 Instance 1/2
NGINX:80                   NGINX:80 → Docker:8080
    ↓                            ↓
"Hello from Instance"      "Namaste from Container"
```

### SSH Access (Admin)
```
Admin
    ↓
SSH to Bastion Host (Public IP)
    ↓
SSH Jump to EC2 Instance (Private IP)
    ↓
Configure NGINX, Docker, CloudWatch
```

### Outbound Traffic (Updates, Packages)
```
EC2 Instance (Private)
    ↓
NAT Gateway (Public)
    ↓
Internet Gateway
    ↓
Internet (for updates, Docker images, etc.)
```

## 🛡️ Security Layers

### 1. Network Segmentation
- **Public Subnets**: Only ALB and Bastion
- **Private Subnets**: All application EC2 instances
- **No direct internet access** to EC2 instances

### 2. Security Groups

#### ALB Security Group
```
Inbound:
  - Port 80 (HTTP) from 0.0.0.0/0
  - Port 443 (HTTPS) from 0.0.0.0/0
Outbound:
  - All traffic
```

#### EC2 Security Group
```
Inbound:
  - Port 80 from ALB Security Group
  - Port 8080 from ALB Security Group
  - Port 22 from Bastion Security Group
Outbound:
  - All traffic (via NAT)
```

#### Bastion Security Group
```
Inbound:
  - Port 22 from 0.0.0.0/0 (restrict to your IP in production)
Outbound:
  - All traffic
```

### 3. IAM Roles
- **EC2 Instance Role**:
  - CloudWatchAgentServerPolicy (metrics & logs)
  - AmazonSSMManagedInstanceCore (Systems Manager)

## 📊 High Availability

- **Multi-AZ Deployment**: Instances in 2 availability zones
- **NAT Gateways**: 2 (one per AZ for redundancy)
- **ALB**: Distributes traffic across both instances
- **Target Group Health Checks**: Automatic failover

## 🔍 Monitoring & Observability

### CloudWatch Metrics
- CPU Utilization (default)
- Network I/O (default)
- **Memory Utilization** (custom via CloudWatch Agent)
- Request Count (from ALB)

### CloudWatch Logs
- NGINX Access Logs (`/ec2/nginx/access`)
- System Logs (via CloudWatch Agent)

## 📝 Key Design Decisions

### 1. Private Subnets for EC2
**Why**: Security best practice, follows AWS Well-Architected Framework

**Trade-off**: Cannot use Elastic IPs (AWS limitation)

**Alternative**: Access via ALB provides better load balancing anyway

### 2. Bastion Host
**Why**: Secure SSH access to private instances

**Alternative**: AWS Systems Manager Session Manager (more secure, no SSH)

### 3. NAT Gateway per AZ
**Why**: High availability - if one AZ fails, other continues

**Cost**: ~$32/month per NAT Gateway

**Alternative**: Single NAT Gateway (cheaper but single point of failure)

### 4. HTTP Only (No SSL)
**Why**: No domain name available

**Production**: Would use ACM certificate + Route53 + HTTPS redirect

## 💰 Cost Estimate (Monthly)

| Resource | Quantity | Est. Cost |
|----------|----------|-----------|
| EC2 t2.micro | 3 | ~$25 |
| ALB | 1 | ~$20 |
| NAT Gateway | 2 | ~$64 |
| Elastic IPs | 2 | $0 (attached) |
| Data Transfer | Variable | ~$10-50 |
| **Total** | | **~$119-159/month** |

> 💡 **Cost Optimization**: Use single NAT Gateway to save ~$32/month

## 🔧 Maintenance Tasks

### Regular
- Monitor CloudWatch metrics
- Review ALB logs
- Check target health status
- Update security patches

### As Needed
- Scale EC2 instance types
- Add/remove instances from target groups
- Update NGINX configurations
- Update Docker containers

## 🚀 Future Enhancements

1. **Auto Scaling Group**: Automatic scaling based on metrics
2. **Amazon ECS**: Container orchestration instead of manual Docker
3. **CloudFront**: CDN for better performance
4. **Route53**: Custom domain with health checks
5. **AWS WAF**: Web application firewall
6. **Secrets Manager**: Store credentials securely
7. **RDS**: Managed database if needed