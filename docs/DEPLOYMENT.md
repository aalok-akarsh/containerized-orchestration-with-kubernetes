# Deployment Guide

This guide covers deploying the microservices to both local Kubernetes (Minikube) and AWS EKS.

## 📋 Prerequisites

### Local Kubernetes (Minikube)
- Minikube installed and configured
- kubectl installed
- Docker Desktop running
- At least 4GB RAM allocated to Minikube
- 20GB disk space available

### AWS EKS
- AWS Account with billing enabled
- AWS CLI configured with credentials
- An existing EKS cluster
- kubectl configured to access your cluster
- Docker images pushed to Amazon ECR

## 🎯 Deployment Options

### Option 1: Local Development (Docker Compose)

**Best for**: Initial learning and development

```bash
# Start all services
docker-compose up -d

# Monitor services
docker-compose ps

# View logs
docker-compose logs -f
```

See [GETTING_STARTED.md](./GETTING_STARTED.md) for details.

### Option 2: Local Kubernetes (Minikube)

**Best for**: Testing Kubernetes features locally before AWS

#### Step 1: Start Minikube

```bash
# Start Minikube
minikube start --cpus 4 --memory 4096

# Verify it's running
minikube status

# Optional: Enable addons (useful for monitoring)
minikube addons enable metrics-server
minikube addons enable dashboard
minikube addons enable ingress
```

#### Step 2: Build Docker Images

```bash
# Set Docker environment to Minikube's Docker daemon
eval $(minikube docker-env)

# Build images
bash scripts/build-images.sh

# Verify images were built
docker images | grep -E "user-service|task-service|api-gateway"
```

#### Step 3: Deploy to Minikube

```bash
# Run deployment script
bash scripts/deploy-local.sh

# Monitor deployment
kubectl get pods -n microservices -w

# View service status
kubectl get services -n microservices
```

#### Step 4: Access Services

```bash
# Get access to API Gateway
minikube service api-gateway -n microservices

# Port forward to local machine
kubectl port-forward svc/api-gateway 8000:8000 -n microservices
```

#### Step 5: Testing

```bash
# Test health endpoint
curl http://localhost:8000/api/health

# Test status endpoint
curl http://localhost:8000/api/status

# Create a user
curl -X POST http://localhost:8000/api/users \
  -H "Content-Type: application/json" \
  -d '{"email": "test@example.com", "name": "Test User"}'
```

#### Useful Minikube Commands

```bash
# View Minikube dashboard
minikube dashboard

# SSH into Minikube
minikube ssh

# Check logs from Minikube
minikube logs

# Stop Minikube
minikube stop

# Delete Minikube cluster
minikube delete
```

### Option 3: AWS EKS (Production)

**Best for**: Production deployments with auto-scaling and high availability

#### Step 1: Create EKS Cluster (if not already created)

```bash
# Using eksctl (recommended)
eksctl create cluster \
  --name microservices-cluster \
  --region us-east-1 \
  --nodegroup-name standard-nodes \
  --node-type t3.medium \
  --nodes 2 \
  --nodes-min 2 \
  --nodes-max 5

# Verify cluster
aws eks list-clusters --region us-east-1
```

#### Step 2: Configure kubectl

```bash
# Update kubeconfig
aws eks update-kubeconfig \
  --name microservices-cluster \
  --region us-east-1

# Verify connection
kubectl cluster-info
kubectl get nodes
```

#### Step 3: Deploy Services

```bash
# Set environment variables
export AWS_REGION=us-east-1
export AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
export CLUSTER_NAME=microservices-cluster

# Run deployment script
bash scripts/deploy-aws.sh
```

#### Step 4: Access Services

```bash
# Get LoadBalancer DNS
kubectl get svc api-gateway -n microservices

# Wait for external IP to be assigned
kubectl get svc api-gateway -n microservices -w

# Test the service
curl http://<EXTERNAL-IP>/api/health
```

## 📊 Kubernetes Manifest Overview

### namespace.yaml
- Creates isolated namespace for microservices
- Helps organize and manage resources
- Enables resource quotas and policies

### deployments.yaml
Contains:
- **Deployments**: Service pod definitions with rolling updates
- **Horizontal Pod Autoscalers (HPA)**: Automatic scaling based on CPU/memory
- Resource requests and limits
- Health checks (liveness and readiness probes)

### services.yaml
Contains:
- **ClusterIP Services**: Internal communication between services
- **LoadBalancer Service**: External access to API Gateway
- **Service Accounts**: Identity for pods
- **Network Policies**: Pod-to-pod communication rules

### configmap.yaml
- Application configuration (non-sensitive)
- Environment variables
- Service URLs and settings

### secrets.yaml.example
- Database credentials
- AWS credentials (use external secret management in production)
- API keys and tokens

## 🔄 Update and Rollback

### Update Service Image

```bash
# Update to new image
kubectl set image deployment/api-gateway \
  api-gateway=api-gateway:v2 \
  -n microservices

# Watch rollout
kubectl rollout status deployment/api-gateway -n microservices

# Rollback to previous version
kubectl rollout undo deployment/api-gateway -n microservices
```

### Update Configuration

```bash
# Update ConfigMap
kubectl edit configmap app-config -n microservices

# Restart pods to apply changes
kubectl rollout restart deployment/api-gateway -n microservices
```

## 📈 Scaling

### Manual Scaling

```bash
# Scale User Service to 5 replicas
kubectl scale deployment user-service --replicas=5 -n microservices

# Verify scaling
kubectl get pods -n microservices -l app=user-service
```

### Automatic Scaling

Autoscaling is already configured in deployments.yaml via HorizontalPodAutoscaler:
- Minimum replicas: 2
- Maximum replicas: 5
- Scale trigger: 70% CPU utilization or 80% memory utilization

Monitor HPA:
```bash
# Watch HPA status
kubectl get hpa -n microservices -w

# Detailed HPA info
kubectl describe hpa api-gateway -n microservices
```

## 🐛 Debugging and Monitoring

### View Logs

```bash
# Recent logs
kubectl logs deployment/api-gateway -n microservices

# Follow logs (like tail -f)
kubectl logs -f deployment/api-gateway -n microservices

# Previous pod logs (if pod crashed)
kubectl logs deployment/api-gateway -n microservices --previous
```

### Execute Commands in Pod

```bash
# Get shell access
kubectl exec -it deployment/api-gateway -n microservices -- /bin/bash

# Run single command
kubectl exec deployment/api-gateway -n microservices -- ls -la
```

### Describe Resources

```bash
# Describe pod to see events
kubectl describe pod <pod-name> -n microservices

# Describe deployment
kubectl describe deployment api-gateway -n microservices

# Describe service
kubectl describe svc api-gateway -n microservices
```

### Port Forwarding

```bash
# Forward local port to pod
kubectl port-forward pod/<pod-name> 8000:8000 -n microservices

# Forward to service
kubectl port-forward svc/api-gateway 8000:8000 -n microservices
```

## 🔒 Security Best Practices

### Secrets Management

Never store secrets in ConfigMaps or commit them to git:

```bash
# Create secret from file
kubectl create secret generic db-credentials \
  --from-file=postgres_url=.env.db \
  -n microservices

# Use AWS Secrets Manager (recommended for AWS)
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
            name: user-service
EOF
```

### RBAC Configuration

Already implemented in services.yaml with:
- Service accounts per service
- Role bindings with minimal permissions
- Network policies restricting traffic

### Image Security

```bash
# Scan images for vulnerabilities
docker scan api-gateway:latest

# Use specific image tags (not latest in production)
kubectl set image deployment/api-gateway \
  api-gateway=api-gateway:v1.2.3 \
  -n microservices
```

## 💰 Cost Optimization (AWS)

See [AWS_INTEGRATION.md](./AWS_INTEGRATION.md) and [aws/cost-optimization.md](../aws/cost-optimization.md) for detailed strategies:

- Use Spot instances (saves up to 90%)
- Implement cluster autoscaling
- Right-size node types
- Use Reserved Instances
- Monitor with CloudWatch

## 🧹 Cleanup

### Remove from Minikube

```bash
# Delete namespace (removes all resources)
kubectl delete namespace microservices

# Stop Minikube
minikube stop

# Delete Minikube cluster
minikube delete
```

### Remove from AWS EKS

```bash
# Delete namespace
kubectl delete namespace microservices

# Delete EKS cluster (caution: irreversible)
eksctl delete cluster --name microservices-cluster --region us-east-1

# Or use the cleanup script
bash scripts/cleanup.sh
```

## 📝 Troubleshooting

### Pods not starting

```bash
# Check pod status
kubectl describe pod <pod-name> -n microservices

# Check events
kubectl get events -n microservices --sort-by='.lastTimestamp'

# Check resource availability
kubectl top nodes
kubectl top pods -n microservices
```

### Service not accessible

```bash
# Check service endpoint
kubectl get endpoints -n microservices

# Check network policies
kubectl get networkpolicies -n microservices

# Test DNS resolution
kubectl run -it --rm debug --image=alpine --restart=Never -- \
  nslookup api-gateway.microservices.svc.cluster.local
```

### Image pull errors

```bash
# Check image credentials
kubectl get secret ecr-secret -n microservices -o yaml

# Check image availability in registry
aws ecr describe-images --repository-name api-gateway

# Manually pull to verify credentials
docker pull <ECR_REGISTRY>/api-gateway:latest
```

## 📚 Additional Resources

- [Kubernetes Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- [Kubernetes Services](https://kubernetes.io/docs/concepts/services-networking/service/)
- [EKS Documentation](https://docs.aws.amazon.com/eks/)
- [kubectl Cheat Sheet](https://kubernetes.io/docs/reference/kubectl/cheatsheet/)
- [Kubernetes Best Practices](https://kubernetes.io/docs/concepts/configuration/overview/)

---

**Next Steps**: Check out [AWS_INTEGRATION.md](./AWS_INTEGRATION.md) to integrate with AWS services like RDS and S3.
