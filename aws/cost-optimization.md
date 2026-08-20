# AWS Cost Optimization Guide

This guide provides strategies to minimize costs while running microservices on AWS.

## 💰 Cost Overview

### Typical Monthly Costs (with optimization)

| Service | Small | Medium | Large |
|---------|-------|--------|-------|
| EKS | $73 | $73 | $73 |
| EC2 (2 t3.small on-demand) | $60 | $120 | $240 |
| EC2 (Spot instances, 50% savings) | $30 | $60 | $120 |
| RDS (db.t3.micro) | $30 | $60 | $180 |
| S3 (first 5GB free) | $0 | $0 | $25 |
| **Total/Month** | **~$193** | **~$313** | **~$638** |

*Prices approximate and vary by region. Always check AWS pricing calculator.*

## 🎯 Key Cost Optimization Strategies

### 1. Use Spot Instances (Save 50-90%)

Spot instances are spare EC2 capacity at steep discounts. Perfect for fault-tolerant workloads.

#### Enable Spot Instances

```bash
# Create launch template with Spot pricing
aws ec2 create-launch-template \
  --launch-template-name eks-spot \
  --launch-template-data '{
    "InstanceType": "t3.small",
    "SpotPrice": "0.015"
  }'

# Scale nodegroup with Spot
eksctl create nodegroup \
  --cluster microservices-cluster \
  --name spot-nodes \
  --instance-types t3.small,t3.medium \
  --spot \
  --nodes 2 \
  --nodes-min 2 \
  --nodes-max 5
```

#### Kubernetes Configuration for Spot

```yaml
# Add pod disruption budget
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: api-gateway-pdb
  namespace: microservices
spec:
  minAvailable: 1
  selector:
    matchLabels:
      app: api-gateway

---
# Add node affinity to prefer Spot
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api-gateway
spec:
  template:
    spec:
      affinity:
        nodeAffinity:
          preferredDuringSchedulingIgnoredDuringExecution:
          - weight: 100
            preference:
              matchExpressions:
              - key: karpenter.sh/capacity-type
                operator: In
                values: ["spot"]
```

### 2. Cluster Autoscaling

Only pay for nodes you need.

#### Setup Cluster Autoscaler

```bash
# Install Cluster Autoscaler
helm repo add autoscaling https://kubernetes.github.io/autoscaler
helm repo update
helm install cluster-autoscaler autoscaling/cluster-autoscaler \
  --namespace kube-system \
  --set autoDiscovery.clusterName=microservices-cluster \
  --set awsRegion=us-east-1
```

#### Or use Karpenter (recommended)

```bash
# Install Karpenter (better bin packing)
helm repo add karpenter https://charts.karpenter.sh
helm install karpenter karpenter/karpenter \
  --namespace karpenter --create-namespace \
  --set serviceAccount.annotations."eks\.amazonaws\.com/role-arn"=arn:aws:iam::ACCOUNT:role/KarpenterControllerRole \
  --set settings.clusterName=microservices-cluster
```

### 3. Optimize Node Types

Use smallest appropriate instance for your workload.

```yaml
# Resource requests in deployments
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api-gateway
spec:
  template:
    spec:
      containers:
      - name: api-gateway
        resources:
          requests:
            cpu: 100m          # Small CPU
            memory: 128Mi      # Small memory
          limits:
            cpu: 500m
            memory: 512Mi
```

### 4. Reserved Instances (Save 20-40%)

For predictable workloads, use Reserved Instances.

```bash
# Purchase 1-year Reserved Instance
aws ec2 purchase-reserved-instances-offering \
  --reserved-instances-offering-id \
  --instance-count 1

# Or use Savings Plans (more flexible)
# Check AWS Cost Explorer for recommendations
```

### 5. Database Optimization

#### Use db.t3.micro or smaller

```bash
# Create minimal RDS instance
aws rds create-db-instance \
  --db-instance-identifier microservices-db \
  --db-instance-class db.t3.micro \
  --allocated-storage 20 \
  --backup-retention-period 7
```

#### Enable RDS Auto Minor Version Upgrade

```bash
aws rds modify-db-instance \
  --db-instance-identifier microservices-db \
  --auto-minor-version-upgrade \
  --apply-immediately
```

#### Use Read Replicas Strategically

```bash
# Create read replica only when needed
aws rds create-db-instance-read-replica \
  --db-instance-identifier microservices-db-read \
  --source-db-instance-identifier microservices-db \
  --db-instance-class db.t3.micro
```

### 6. S3 Cost Optimization

```bash
# Enable intelligent-tiering
aws s3api put-bucket-intelligent-tiering-configuration \
  --bucket microservices-bucket \
  --id AutoArchive \
  --intelligent-tiering-configuration '{
    "Id": "AutoArchive",
    "Filter": {"Prefix": ""},
    "Status": "Enabled",
    "Tierings": [
      {
        "Days": 90,
        "AccessTier": "ARCHIVE_ACCESS"
      }
    ]
  }'

# Set lifecycle policy
aws s3api put-bucket-lifecycle-configuration \
  --bucket microservices-bucket \
  --lifecycle-configuration '{
    "Rules": [
      {
        "Id": "DeleteOldVersions",
        "Status": "Enabled",
        "NoncurrentVersionTransitions": [
          {
            "NoncurrentDays": 30,
            "StorageClass": "GLACIER"
          }
        ],
        "NoncurrentVersionExpirations": [
          {
            "NoncurrentDays": 90
          }
        ]
      }
    ]
  }'
```

### 7. Network Optimization

```bash
# Use NAT instances instead of NAT Gateway
# NAT instances: ~$15/month
# NAT Gateway: ~$45/month + data transfer

# Configure VPC Endpoints for S3/DynamoDB (free!)
aws ec2 create-vpc-endpoint \
  --vpc-id vpc-xxxxxxxx \
  --service-name com.amazonaws.us-east-1.s3 \
  --route-table-ids rtb-xxxxxxxx
```

### 8. CloudWatch Optimization

```bash
# Adjust log retention
aws logs put-retention-policy \
  --log-group-name /aws/eks/microservices \
  --retention-in-days 7  # Instead of unlimited
```

## 📊 Monitoring and Alerts

### Setup Cost Monitoring

```bash
# Create SNS topic
aws sns create-topic --name cost-alerts

# Set daily budget alert
aws budgets create-budget \
  --account-id ACCOUNT_ID \
  --budget file://budget.json \
  --notifications-with-subscribers file://notifications.json
```

### Budget file (budget.json)
```json
{
  "BudgetName": "microservices-monthly",
  "BudgetLimit": {
    "Amount": "500",
    "Unit": "USD"
  },
  "TimeUnit": "MONTHLY",
  "BudgetType": "COST"
}
```

### Check Actual Costs

```bash
# Get current month costs
aws ce get-cost-and-usage \
  --time-period Start=$(date -d "$(date +%Y-%m-01)" +%Y-%m-%d),End=$(date +%Y-%m-%d) \
  --granularity MONTHLY \
  --metrics BlendedCost \
  --group-by Type=DIMENSION,Key=SERVICE

# Forecast costs
aws ce get-cost-forecast \
  --time-period Start=$(date +%Y-%m-%d),End=$(date -d "+30 days" +%Y-%m-%d) \
  --metric BLENDED_COST \
  --granularity MONTHLY \
  --filter '{"Dimensions": {"Key": "SERVICE", "Values": ["Amazon Elastic Kubernetes Service"]}}'
```

## 🎯 Recommended Setup by Scale

### Development/Testing (< $50/month)

```bash
# Single t3.micro node
eksctl create cluster \
  --name dev-cluster \
  --node-type t3.micro \
  --nodes 1 \
  --region us-east-1

# RDS: db.t3.micro, single AZ
# S3: Standard storage

# Estimated: $50-100/month
```

### Small Production (< $200/month)

```bash
# 2x t3.small on-demand + Spot fallback
eksctl create nodegroup \
  --cluster prod-cluster \
  --name on-demand \
  --node-type t3.small \
  --nodes 2

eksctl create nodegroup \
  --cluster prod-cluster \
  --name spot \
  --instance-types t3.small,t3.medium \
  --spot \
  --nodes 1 \
  --nodes-max 3

# RDS: db.t3.small, Multi-AZ
# S3: Standard with intelligent-tiering

# Estimated: $150-250/month
```

### Medium Production (< $500/month)

```bash
# 3x t3.medium on-demand + Spot
# Karpenter for auto-scaling
# RDS: db.t3.large, Multi-AZ with read replica
# CloudFront for S3
# VPC endpoints for S3/DynamoDB

# Estimated: $400-600/month
```

## 🔄 Cost Optimization Checklist

- [ ] Enable Spot instances for non-critical workloads
- [ ] Configure Cluster Autoscaler or Karpenter
- [ ] Set resource requests/limits on all pods
- [ ] Use Karpenter for better bin packing
- [ ] Enable AWS CloudTrail for audit (free)
- [ ] Use NAT instances instead of NAT Gateway
- [ ] Enable S3 intelligent-tiering
- [ ] Delete unused EBS volumes
- [ ] Use Reserved Instances for baseline load
- [ ] Monitor and set up cost alerts
- [ ] Right-size RDS instances
- [ ] Use VPC endpoints for S3/DynamoDB
- [ ] Enable EBS volume snapshots for backup

## 📚 Cost Saving Tools

### AWS Cost Explorer
- Free tool to analyze spending
- Identify cost trends and anomalies
- Set up budget alerts

### AWS Compute Optimizer
- Recommends right-sizing options
- Potential savings: 20-30%

### AWS Trusted Advisor
- Identifies underutilized resources
- Recommends cost savings

### Third-party Tools
- Kubecost: Kubernetes-native cost monitoring
- Spot.io: Spot instance optimization
- CloudHealth: Multi-cloud cost management

## 🚀 Advanced Optimization

### Use Karpenter for Better Efficiency

```yaml
# Karpenter Provisioner
apiVersion: karpenter.sh/v1alpha5
kind: Provisioner
metadata:
  name: default
spec:
  requirements:
  - key: karpenter.sh/capacity-type
    operator: In
    values: ["spot"]
  - key: kubernetes.io/arch
    operator: In
    values: ["amd64"]
  - key: node.kubernetes.io/instance-type
    operator: In
    values: ["t3.small", "t3.medium", "t2.small"]
  limits:
    resources:
      cpu: 1000
      memory: 1000Gi
  ttlSecondsAfterEmpty: 30
  ttlSecondsUntilExpired: 2592000
```

### Use Kubernetes Resource Quotas

```yaml
# Limit resource usage per namespace
apiVersion: v1
kind: ResourceQuota
metadata:
  name: compute-quota
  namespace: microservices
spec:
  hard:
    requests.cpu: "10"
    requests.memory: "20Gi"
    limits.cpu: "20"
    limits.memory: "40Gi"
```

## 📞 Get Help with Costs

- AWS Support: [AWS Premium Support Plans](https://aws.amazon.com/support/)
- Cost Optimization: Check AWS Cost Explorer recommendations
- Free tier: [AWS Free Tier](https://aws.amazon.com/free/)

---

**Typical Savings with These Strategies: 40-60% reduction in costs**

Next: [AWS_INTEGRATION.md](./AWS_INTEGRATION.md) for technical implementation details
