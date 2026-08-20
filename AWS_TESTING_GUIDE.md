# AWS Testing Guide

This guide walks you through testing your containerized microservices on AWS.

## Prerequisites

### 1. AWS Setup
```bash
# Install AWS CLI (if not already installed)
pip install awscli

# Configure AWS credentials
aws configure
# Enter: AWS Access Key ID, Secret Access Key, Default region (us-east-1), Default output (json)

# Verify configuration
aws sts get-caller-identity
```

### 2. Docker Setup
```bash
# Verify Docker is running
docker ps

# Login to Docker (if needed)
docker login
```

### 3. WSL/Linux Environment
All commands should be run from your WSL terminal, not PowerShell.

---

## Phase 1: Quick ECR Test (Recommended First Step)

### Step 1: Run ECR Testing Script

```bash
# Make script executable
chmod +x scripts/test-aws-ecr.sh

# Run the test script
bash scripts/test-aws-ecr.sh
```

This script will:
- ✅ Verify AWS CLI and Docker are installed
- ✅ Check AWS credentials
- ✅ Create ECR repositories (if needed)
- ✅ Build Docker images with security fixes
- ✅ Push images to ECR
- ✅ Verify images in ECR
- ✅ Show cost estimation

### Expected Output
```
✓ AWS CLI installed
✓ Docker installed
✓ AWS Account ID: 123456789012
✓ Successfully logged in to ECR
✓ Repository 'api-gateway' exists
✓ Building api-gateway...
✓ api-gateway built successfully
✓ Pushing api-gateway...
✓ api-gateway pushed to ECR
...
Use these image URLs in your Kubernetes manifests:
  123456789012.dkr.ecr.us-east-1.amazonaws.com/api-gateway:latest
  123456789012.dkr.ecr.us-east-1.amazonaws.com/user-service:latest
  123456789012.dkr.ecr.us-east-1.amazonaws.com/task-service:latest
```

### Step 2: Update Kubernetes Manifests

After successfully pushing images to ECR, update your `k8s/deployments.yaml`:

```yaml
spec:
  containers:
  - name: api-gateway
    image: YOUR_ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com/api-gateway:latest
    imagePullPolicy: Always
```

---

## Phase 2: EKS Cluster Setup

### Step 1: Create EKS Cluster (if you don't have one)

```bash
# Create EKS cluster using eksctl (easier than AWS CLI)
# First install eksctl: https://eksctl.io/

eksctl create cluster \
  --name microservices-cluster \
  --region us-east-1 \
  --nodegroup-name standard-nodes \
  --nodes 2 \
  --nodes-min 1 \
  --nodes-max 4 \
  --node-type t3.medium

# This takes ~15-20 minutes to complete
```

Or using AWS CLI:

```bash
# 1. Create VPC and subnets (if needed)
# 2. Create IAM role for EKS
# 3. Create cluster
# Detailed steps: https://docs.aws.amazon.com/eks/latest/userguide/create-cluster.html
```

### Step 2: Verify Cluster Access

```bash
# Update kubeconfig
aws eks update-kubeconfig --name microservices-cluster --region us-east-1

# Verify connection
kubectl cluster-info
kubectl get nodes
```

### Step 3: Create Namespace and Secrets

```bash
# Create namespace
kubectl create namespace microservices

# Create RDS secrets (update with your RDS connection string)
kubectl create secret generic db-credentials \
  --from-literal=postgres_url='postgresql://admin:YOUR_PASSWORD@your-rds-endpoint:5432/microservices_db' \
  -n microservices
```

---

## Phase 3: Deploy to EKS

### Step 1: Update ConfigMaps

```bash
kubectl apply -f k8s/configmap.yaml -n microservices
```

### Step 2: Deploy Services

```bash
# Create image pull secrets for ECR
kubectl create secret docker-registry ecr-secret \
  --docker-server=YOUR_ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com \
  --docker-username=AWS \
  --docker-password=$(aws ecr get-login-password --region us-east-1) \
  -n microservices

# Deploy
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/deployments.yaml
kubectl apply -f k8s/services.yaml
```

### Step 3: Monitor Deployment

```bash
# Watch pods
kubectl get pods -n microservices -w

# Check service status
kubectl get svc -n microservices

# View logs
kubectl logs -n microservices -l app=api-gateway

# Port forward for local testing
kubectl port-forward -n microservices svc/api-gateway 8000:8000
```

---

## Phase 4: Database Setup (RDS)

### Option A: Create RDS PostgreSQL

```bash
# Create RDS instance
aws rds create-db-instance \
  --db-instance-identifier microservices-db \
  --db-instance-class db.t3.micro \
  --engine postgres \
  --engine-version 15.2 \
  --master-username admin \
  --master-user-password 'YourSecurePassword123!' \
  --allocated-storage 20 \
  --storage-type gp2 \
  --vpc-security-group-ids sg-xxxxxxxx \
  --backup-retention-period 7 \
  --publicly-accessible false \
  --enable-cloudwatch-logs-exports postgresql \
  --region us-east-1

# Get RDS endpoint (takes ~5 minutes)
aws rds describe-db-instances \
  --db-instance-identifier microservices-db \
  --query 'DBInstances[0].Endpoint.Address' \
  --output text

# Update secrets with RDS connection string
kubectl create secret generic db-credentials \
  --from-literal=postgres_url='postgresql://admin:YourSecurePassword123!@microservices-db.xxxxx.us-east-1.rds.amazonaws.com:5432/microservices_db' \
  -n microservices \
  --dry-run=client -o yaml | kubectl apply -f -
```

### Option B: Use RDS Aurora (Better Performance)

```bash
# Create Aurora PostgreSQL cluster
aws rds create-db-cluster \
  --db-cluster-identifier microservices-aurora \
  --engine aurora-postgresql \
  --engine-version 15.2 \
  --master-username admin \
  --master-user-password 'YourSecurePassword123!' \
  --database-name microservices_db \
  --backup-retention-period 7
```

---

## Testing Your Deployment

### 1. Local Testing

```bash
# Test API Gateway health
curl -i http://localhost:8000/api/health

# Get all users
curl -i http://localhost:8000/api/users

# Create user
curl -X POST http://localhost:8000/api/users \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test@example.com",
    "name": "Test User"
  }'
```

### 2. EKS Cluster Testing

```bash
# Port forward
kubectl port-forward -n microservices svc/api-gateway 8000:8000

# Then run same curl commands as above
```

### 3. Load Testing

```bash
# Install Apache Bench (ab)
# Ubuntu: sudo apt-get install apache2-utils
# macOS: brew install httpd

# Run load test
ab -n 1000 -c 10 http://localhost:8000/api/health

# Or use wrk for better performance metrics
# https://github.com/wg/wrk
```

---

## Cost Optimization

### AWS Cost Breakdown (Monthly Estimates)

#### EKS Costs
| Resource | Size | Cost/Month |
|----------|------|-----------|
| EKS Cluster | 1 cluster | $73.00 |
| EC2 Nodes | 2 × t3.medium | ~$50-70 |
| EBS Volume | 20GB | ~$2 |
| **Subtotal** | | **$125-145** |

#### Database Costs
| Service | Size | Cost/Month |
|---------|------|-----------|
| RDS (db.t3.micro) | 20GB storage | ~$20-25 |
| Aurora (burstable) | 20GB storage | ~$30-40 |

#### ECR Costs
| Component | Cost |
|-----------|------|
| Image Storage | $0.10/GB/month |
| Data Transfer (Internal) | $0.02/GB |
| Data Transfer (Internet) | $0.09/GB |

### Cost Optimization Tips

1. **Use Spot Instances** for non-critical workloads (70% discount)
   ```bash
   eksctl create cluster --spot
   ```

2. **Use Fargate** instead of EC2 (pay per pod)
   ```bash
   eksctl create cluster --fargate
   ```

3. **Right-size instances** - Start with t3.small for testing
   ```bash
   --node-type t3.small  # Cheaper than t3.medium
   ```

4. **Use RDS Aurora Serverless** (pay per request)
   ```bash
   --engine aurora-postgresql --engine-mode serverless
   ```

5. **Enable auto-scaling**
   ```bash
   kubectl autoscale deployment api-gateway --min=1 --max=3 -n microservices
   ```

6. **Use Reserved Instances** for production (40% discount)

See [aws/cost-optimization.md](../aws/cost-optimization.md) for more strategies.

---

## Troubleshooting

### Issue: "Unauthorized: authentication required"

```bash
# Re-login to ECR
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin YOUR_ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com
```

### Issue: Pods pending/not starting

```bash
# Check pod status
kubectl describe pod -n microservices <pod-name>

# Check events
kubectl get events -n microservices --sort-by='.lastTimestamp'

# Check logs
kubectl logs -n microservices <pod-name>
```

### Issue: "ImagePullBackOff" error

```bash
# Verify ECR repository exists
aws ecr describe-repositories --region us-east-1

# Verify image exists
aws ecr describe-images --repository-name api-gateway --region us-east-1

# Check image pull secret
kubectl get secrets -n microservices
```

### Issue: RDS connection timeout

```bash
# Check security groups
aws ec2 describe-security-groups --region us-east-1 | grep microservices

# Verify EKS nodes can reach RDS (ping/telnet)
kubectl exec -it -n microservices <pod-name> -- bash
# Inside pod: nc -zv <rds-endpoint> 5432
```

---

## Cleanup (When Done Testing)

### Delete EKS Resources
```bash
# Delete services and deployments
kubectl delete -f k8s/ -n microservices

# Delete namespace
kubectl delete namespace microservices

# Delete EKS cluster
eksctl delete cluster --name microservices-cluster

# Or using AWS CLI
aws eks delete-cluster --name microservices-cluster --region us-east-1
```

### Delete ECR Images
```bash
# Delete images from repository
aws ecr batch-delete-image \
  --repository-name api-gateway \
  --image-ids imageTag=latest \
  --region us-east-1

# Delete repository (if not needed)
aws ecr delete-repository --repository-name api-gateway --region us-east-1
```

### Delete RDS
```bash
# Delete RDS instance (creates snapshot for safety)
aws rds delete-db-instance \
  --db-instance-identifier microservices-db \
  --final-db-snapshot-identifier microservices-db-final-snapshot \
  --region us-east-1

# Or without snapshot (data loss)
aws rds delete-db-instance \
  --db-instance-identifier microservices-db \
  --skip-final-snapshot \
  --region us-east-1
```

---

## Next Steps

1. ✅ **Phase 1**: Run `bash scripts/test-aws-ecr.sh` to test ECR
2. ⏭️ **Phase 2**: Create EKS cluster and deploy
3. ⏭️ **Phase 3**: Set up RDS database
4. ⏭️ **Phase 4**: Monitor and optimize costs

Good luck! 🚀
