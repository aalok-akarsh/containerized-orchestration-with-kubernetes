# AWS Integration Guide

This guide covers integrating your microservices with AWS services for production deployment.

## 📋 AWS Services Overview

### Core Services Used
- **Amazon EKS**: Managed Kubernetes for orchestration
- **Amazon RDS**: Managed PostgreSQL database
- **Amazon S3**: Object storage for files/media
- **Amazon ECR**: Container registry for Docker images
- **Amazon IAM**: Identity and access management
- **Amazon CloudWatch**: Logging and monitoring
- **Amazon VPC**: Networking and security

## 🗄️ Database Integration (RDS)

### Create RDS Instance

```bash
# Create PostgreSQL RDS instance
aws rds create-db-instance \
  --db-instance-identifier microservices-db \
  --db-instance-class db.t3.micro \
  --engine postgres \
  --master-username admin \
  --master-user-password YourSecurePassword123! \
  --allocated-storage 20 \
  --vpc-security-group-ids sg-xxxxxxxx \
  --db-subnet-group-name default \
  --publicly-accessible false \
  --backup-retention-period 7 \
  --enable-cloudwatch-logs-exports postgresql
```

### Update Connection String

```bash
# Get RDS endpoint
aws rds describe-db-instances \
  --db-instance-identifier microservices-db \
  --query 'DBInstances[0].Endpoint.Address' \
  --output text

# Update secrets with RDS connection string
kubectl create secret generic db-credentials \
  --from-literal=postgres_url=postgresql://admin:password@microservices-db.xxxxxx.rds.amazonaws.com:5432/microservices_db \
  -n microservices \
  --dry-run=client -o yaml | kubectl apply -f -
```

### Configure Pod to RDS Connection

1. **Security Group Setup**:
```bash
# Allow EKS nodes to access RDS
aws ec2 authorize-security-group-ingress \
  --group-id sg-xxxxxxxx \
  --protocol tcp \
  --port 5432 \
  --source-security-group-id sg-eks-nodes
```

2. **Using IAM Database Authentication** (recommended):
```bash
# Enable IAM database authentication
aws rds modify-db-instance \
  --db-instance-identifier microservices-db \
  --enable-iam-database-authentication \
  --apply-immediately

# Create IAM policy for RDS access
cat > rds-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "rds-db:connect"
      ],
      "Resource": [
        "arn:aws:rds:us-east-1:ACCOUNT_ID:db:microservices-db"
      ]
    }
  ]
}
EOF

aws iam put-role-policy \
  --role-name eks-node-role \
  --policy-name rds-access \
  --policy-document file://rds-policy.json
```

### RDS Cost Optimization

```yaml
# In Kubernetes deployment, use connection pooling
apiVersion: v1
kind: ConfigMap
metadata:
  name: db-config
  namespace: microservices
data:
  SQLALCHEMY_POOL_SIZE: "5"
  SQLALCHEMY_MAX_OVERFLOW: "10"
  SQLALCHEMY_POOL_TIMEOUT: "30"
  SQLALCHEMY_POOL_RECYCLE: "3600"
```

## 📦 Storage Integration (S3)

### Setup S3 Bucket

```bash
# Create S3 bucket
aws s3 mb s3://microservices-bucket-$(date +%s)

# Enable versioning (for backup)
aws s3api put-bucket-versioning \
  --bucket microservices-bucket \
  --versioning-configuration Status=Enabled

# Set lifecycle policy
aws s3api put-bucket-lifecycle-configuration \
  --bucket microservices-bucket \
  --lifecycle-configuration '{
    "Rules": [
      {
        "Id": "delete-old-versions",
        "Status": "Enabled",
        "NoncurrentVersionTransitions": [
          {
            "NoncurrentDays": 30,
            "StorageClass": "GLACIER"
          }
        ]
      }
    ]
  }'
```

### IAM Role for EKS Pods

```bash
# Create IAM role for pod
cat > trust-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::ACCOUNT_ID:oidc-provider/oidc.eks.us-east-1.amazonaws.com/id/EXAMPLEID"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "oidc.eks.us-east-1.amazonaws.com/id/EXAMPLEID:sub": "system:serviceaccount:microservices:s3-access"
        }
      }
    }
  ]
}
EOF

aws iam create-role \
  --role-name s3-access-role \
  --assume-role-policy-document file://trust-policy.json

# Create policy for S3 access
cat > s3-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "s3:GetObject",
        "s3:PutObject",
        "s3:DeleteObject"
      ],
      "Resource": "arn:aws:s3:::microservices-bucket/*"
    }
  ]
}
EOF

aws iam put-role-policy \
  --role-name s3-access-role \
  --policy-name s3-access \
  --policy-document file://s3-policy.json
```

### Update Service Account

```bash
# Annotate service account with IAM role
kubectl annotate serviceaccount s3-access \
  -n microservices \
  eks.amazonaws.com/role-arn=arn:aws:iam::ACCOUNT_ID:role/s3-access-role
```

### Python Code Example

```python
import boto3
from botocore.exceptions import ClientError

# Initialize S3 client (uses IRSA - IAM Roles for Service Accounts)
s3_client = boto3.client('s3', region_name='us-east-1')

def upload_file(file_path, bucket_name, object_name=None):
    if object_name is None:
        object_name = file_path.split("/")[-1]
    
    try:
        s3_client.upload_file(file_path, bucket_name, object_name)
        return f"s3://{bucket_name}/{object_name}"
    except ClientError as e:
        logger.error(f"Error uploading file: {e}")
        raise

def download_file(bucket_name, object_name, file_path):
    try:
        s3_client.download_file(bucket_name, object_name, file_path)
    except ClientError as e:
        logger.error(f"Error downloading file: {e}")
        raise
```

## 🔍 Monitoring (CloudWatch)

### Enable Container Insights

```bash
# Install CloudWatch Container Insights
curl https://raw.githubusercontent.com/aws-samples/amazon-cloudwatch-container-insights/latest/k8s-deployment-manifest-templates/deployment-mode/daemonset/container-insights-monitoring/quickstart/cwagent-fluentd-quickstart.yaml | \
  sed "s/{{cluster_name}}/microservices-cluster/g" | \
  sed "s/{{region_name}}/us-east-1/g" | \
  kubectl apply -f -
```

### Create CloudWatch Alarms

```bash
# CPU utilization alarm
aws cloudwatch put-metric-alarm \
  --alarm-name eks-high-cpu \
  --alarm-description "Alert when EKS node CPU is high" \
  --metric-name CPUUtilization \
  --namespace AWS/EC2 \
  --statistic Average \
  --period 300 \
  --threshold 80 \
  --comparison-operator GreaterThanThreshold \
  --evaluation-periods 2

# Memory utilization alarm
aws cloudwatch put-metric-alarm \
  --alarm-name eks-high-memory \
  --alarm-description "Alert when EKS node memory is high" \
  --metric-name MemoryUtilization \
  --namespace AWS/EC2 \
  --statistic Average \
  --period 300 \
  --threshold 80 \
  --comparison-operator GreaterThanThreshold \
  --evaluation-periods 2
```

### View Metrics

```bash
# Get custom metrics
aws cloudwatch get-metric-statistics \
  --namespace AWS/EKS \
  --metric-name pod_cpu_utilization \
  --start-time 2024-01-01T00:00:00Z \
  --end-time 2024-01-02T00:00:00Z \
  --period 300 \
  --statistics Average,Maximum
```

### Logging Configuration

Add to deployment:
```yaml
env:
- name: AWS_REGION
  value: "us-east-1"
- name: LOG_GROUP
  value: "/aws/eks/microservices"
- name: LOG_STREAM
  valueFrom:
    fieldRef:
      fieldPath: metadata.name
```

## 🔐 Security Best Practices

### IAM Roles for Service Accounts (IRSA)

Already set up in services.yaml, but enable for your cluster:

```bash
# Check if OIDC provider exists
aws eks describe-cluster --name microservices-cluster \
  --query 'cluster.identity.oidc.issuer' --output text

# If not, create it
eksctl utils associate-iam-oidc-provider \
  --cluster=microservices-cluster \
  --approve
```

### Secrets Management

Use AWS Secrets Manager instead of Kubernetes secrets:

```bash
# Create secret in Secrets Manager
aws secretsmanager create-secret \
  --name microservices/db-password \
  --secret-string "YourSecurePassword123!"

# Install external-secrets operator
helm repo add external-secrets https://charts.external-secrets.io
helm repo update
helm install external-secrets \
  external-secrets/external-secrets \
  -n external-secrets-system \
  --create-namespace

# Create SecretStore
kubectl apply -f - <<EOF
apiVersion: external-secrets.io/v1beta1
kind: SecretStore
metadata:
  name: aws-secrets
  namespace: microservices
spec:
  provider:
    aws:
      service: SecretsManager
      region: us-east-1
      auth:
        jwt:
          serviceAccountRef:
            name: default
EOF
```

### Network Security

```bash
# Enable VPC Flow Logs
aws ec2 create-flow-logs \
  --resource-type VPC \
  --resource-ids vpc-xxxxxxxx \
  --traffic-type ALL \
  --log-destination-type cloud-watch-logs \
  --log-group-name /aws/vpc/flowlogs

# Restrict security group for EKS nodes
aws ec2 authorize-security-group-ingress \
  --group-id sg-xxxxxxxx \
  --protocol tcp \
  --port 443 \
  --cidr 10.0.0.0/8  # Only from VPC
```

## 📊 Performance Optimization

### RDS Performance Insights

```bash
# Enable Performance Insights
aws rds modify-db-instance \
  --db-instance-identifier microservices-db \
  --enable-performance-insights \
  --performance-insights-retention-period 7 \
  --apply-immediately

# View metrics in AWS Console
# RDS > Database > Performance Insights
```

### Connection Pooling

Update your Python app to use connection pooling:

```python
from sqlalchemy.pool import QueuePool

engine = create_engine(
    DATABASE_URL,
    poolclass=QueuePool,
    pool_size=5,
    max_overflow=10,
    pool_timeout=30,
    pool_recycle=3600,
    echo=False
)
```

### Multi-AZ Deployment

```bash
# Enable Multi-AZ for RDS
aws rds modify-db-instance \
  --db-instance-identifier microservices-db \
  --multi-az \
  --apply-immediately
```

## 💰 Cost Monitoring

### Setup Cost Alerts

```bash
# Create SNS topic for alerts
aws sns create-topic --name microservices-cost-alerts

# Set up billing alert
aws cloudwatch put-metric-alarm \
  --alarm-name monthly-billing \
  --alarm-description "Alert on high AWS costs" \
  --metric-name EstimatedCharges \
  --namespace AWS/Billing \
  --statistic Maximum \
  --period 86400 \
  --threshold 100 \
  --comparison-operator GreaterThanThreshold \
  --alarm-actions arn:aws:sns:us-east-1:ACCOUNT_ID:microservices-cost-alerts
```

### Cost Analysis

```bash
# Get daily cost data
aws ce get-cost-and-usage \
  --time-period Start=2024-01-01,End=2024-01-31 \
  --granularity DAILY \
  --metrics "UnblendedCost" \
  --group-by Type=DIMENSION,Key=SERVICE
```

## 📚 Additional Resources

- [AWS RDS Documentation](https://docs.aws.amazon.com/rds/)
- [AWS S3 Documentation](https://docs.aws.amazon.com/s3/)
- [AWS EKS Best Practices](https://aws.github.io/aws-eks-best-practices/)
- [IAM Roles for Service Accounts](https://docs.aws.amazon.com/eks/latest/userguide/iam-roles-for-service-accounts.html)
- [CloudWatch Documentation](https://docs.aws.amazon.com/cloudwatch/)

---

**See Also**: [DEPLOYMENT.md](./DEPLOYMENT.md) for general deployment instructions
