# Quick Reference - Common Commands

## 🚀 Getting Started

### Docker Compose (Recommended for beginners)

```bash
# Start all services
docker-compose up -d

# View running services
docker-compose ps

# View logs
docker-compose logs -f

# Stop services
docker-compose down
```

## 🧪 Testing

### Run Unit Tests

```bash
# Test User Service
cd services/user-service
pip install -r requirements.txt
pytest tests/

# Test Task Service
cd ../task-service
pytest tests/

# Test with coverage
pytest --cov=. tests/
```

### Manual API Testing

```bash
# Test health
curl http://localhost:8000/api/health

# Test status
curl http://localhost:8000/api/status

# Create user
curl -X POST http://localhost:8000/api/users \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","name":"Test User"}'

# List users
curl http://localhost:8000/api/users

# Create task
curl -X POST http://localhost:8000/api/tasks \
  -H "Content-Type: application/json" \
  -d '{"user_id":1,"title":"My Task","status":"pending"}'

# List tasks
curl http://localhost:8000/api/tasks

# Get user tasks
curl http://localhost:8000/api/tasks/user/1
```

## 🐳 Docker Commands

```bash
# Build single service
docker build -t user-service:latest services/user-service/

# Build all services
bash scripts/build-images.sh

# List images
docker images | grep -E "user-service|task-service|api-gateway"

# Remove image
docker rmi user-service:latest

# View container logs
docker logs <container_id>

# Execute command in container
docker exec -it <container_id> bash

# Remove all containers
docker container prune
```

## 🎯 Kubernetes (Minikube) Commands

### Setup

```bash
# Start Minikube
minikube start --cpus 4 --memory 4096

# Stop Minikube
minikube stop

# Delete Minikube
minikube delete

# View Minikube status
minikube status

# SSH into Minikube
minikube ssh

# View Minikube dashboard
minikube dashboard
```

### Build and Deploy

```bash
# Set Docker environment
eval $(minikube docker-env)

# Build images
bash scripts/build-images.sh

# Deploy
bash scripts/deploy-local.sh
```

### Kubernetes Operations

```bash
# Get pods
kubectl get pods -n microservices

# Get services
kubectl get services -n microservices

# Get deployments
kubectl get deployments -n microservices

# Describe pod
kubectl describe pod <pod_name> -n microservices

# View logs
kubectl logs deployment/api-gateway -n microservices
kubectl logs -f deployment/api-gateway -n microservices

# Port forward
kubectl port-forward svc/api-gateway 8000:8000 -n microservices

# Shell into pod
kubectl exec -it deployment/api-gateway -n microservices -- bash

# Get resource details
kubectl get hpa -n microservices

# Delete namespace (cleanup)
kubectl delete namespace microservices
```

## ☁️ AWS EKS Commands

### Setup Cluster

```bash
# Create cluster
eksctl create cluster \
  --name microservices-cluster \
  --region us-east-1 \
  --nodegroup-name standard-nodes \
  --node-type t3.medium \
  --nodes 2

# Update kubeconfig
aws eks update-kubeconfig \
  --name microservices-cluster \
  --region us-east-1

# List clusters
aws eks list-clusters

# Delete cluster
eksctl delete cluster --name microservices-cluster
```

### Deploy to EKS

```bash
# Deploy
bash scripts/deploy-aws.sh

# Get service
kubectl get svc api-gateway -n microservices

# Get external IP
kubectl get svc api-gateway -n microservices -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'
```

### ECR Commands

```bash
# Login to ECR
aws ecr get-login-password --region us-east-1 | \
  docker login --username AWS --password-stdin ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com

# Create repository
aws ecr create-repository --repository-name api-gateway --region us-east-1

# Push image
docker tag api-gateway:latest ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com/api-gateway:latest
docker push ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com/api-gateway:latest

# List repositories
aws ecr describe-repositories --region us-east-1
```

## 📊 Monitoring and Debugging

### View Logs

```bash
# Docker Compose
docker-compose logs -f user-service
docker-compose logs --tail 50 api-gateway

# Kubernetes
kubectl logs deployment/user-service -n microservices
kubectl logs -f deployment/user-service -n microservices
kubectl logs deployment/user-service -n microservices --previous
```

### Database Access

```bash
# Docker Compose
docker exec -it microservices-postgres psql -U microservices -d microservices_db

# Kubernetes
kubectl exec -it deployment/user-service -n microservices -- bash
# Inside pod: psql postgresql://user:pass@postgres:5432/db_name
```

### Check Resource Usage

```bash
# Kubernetes
kubectl top nodes
kubectl top pods -n microservices
kubectl get resourcequota -n microservices
```

### View Events

```bash
# Kubernetes events
kubectl get events -n microservices --sort-by='.lastTimestamp'

# Pod events
kubectl describe pod <pod_name> -n microservices
```

## 🔧 Configuration Management

### Update ConfigMap

```bash
# Edit in place
kubectl edit configmap app-config -n microservices

# Apply from file
kubectl apply -f k8s/configmap.yaml

# View ConfigMap
kubectl get configmap app-config -n microservices -o yaml
```

### Restart Deployment

```bash
# Restart to apply config changes
kubectl rollout restart deployment/api-gateway -n microservices

# Watch rollout
kubectl rollout status deployment/api-gateway -n microservices
```

### Update Deployment Image

```bash
# Set new image
kubectl set image deployment/api-gateway \
  api-gateway=api-gateway:v2 \
  -n microservices

# Check rollout status
kubectl rollout status deployment/api-gateway -n microservices

# Rollback
kubectl rollout undo deployment/api-gateway -n microservices
```

## 🧹 Cleanup

```bash
# Stop Docker Compose
docker-compose down
docker-compose down -v  # Also remove volumes

# Cleanup Kubernetes (Minikube)
bash scripts/cleanup.sh

# Cleanup AWS (EKS)
bash scripts/cleanup.sh
eksctl delete cluster --name microservices-cluster

# Remove Docker images
docker rmi user-service:latest task-service:latest api-gateway:latest

# Remove unused Docker resources
docker system prune -a
```

## 🔍 Troubleshooting

### Port Already in Use

```bash
# Find process using port
lsof -i :8000

# Kill process
kill -9 <PID>

# Or change port in docker-compose.yml
```

### Services Won't Start

```bash
# Check logs
docker-compose logs

# Rebuild
docker-compose down -v
docker-compose up -d --build

# Check pod status
kubectl describe pod <pod_name> -n microservices
```

### Database Connection Error

```bash
# Check database is running
docker ps | grep postgres

# Test connection
docker exec microservices-postgres psql -U microservices -d microservices_db -c "SELECT 1"

# Check database URL
docker-compose config | grep DATABASE_URL
```

### Can't Access API Gateway

```bash
# Check service
kubectl get svc api-gateway -n microservices

# Check endpoints
kubectl get endpoints -n microservices

# Check NetworkPolicy
kubectl get networkpolicies -n microservices

# Port forward
kubectl port-forward svc/api-gateway 8000:8000 -n microservices
```

## 📈 Performance Testing

```bash
# Install Apache Bench
sudo apt-get install apache2-utils  # Linux
brew install httpd                  # macOS

# Run load test
ab -n 1000 -c 10 http://localhost:8000/api/users

# Using hey (better)
go install github.com/rakyll/hey@latest
hey -n 1000 -c 10 http://localhost:8000/api/health
```

## 📝 Environment Variables

```bash
# User Service
export DATABASE_URL="postgresql://user:pass@localhost:5432/db"
export LOG_LEVEL="INFO"

# Task Service
export DATABASE_URL="postgresql://user:pass@localhost:5432/db"

# API Gateway
export USER_SERVICE_URL="http://localhost:8001"
export TASK_SERVICE_URL="http://localhost:8002"
```

## 🎓 Learning Resources

- **API Testing**: Use Postman or Insomnia for GUI
- **Logs**: Check CloudWatch in AWS Console
- **Metrics**: View in Kubernetes Dashboard or AWS CloudWatch
- **Architecture**: See [ARCHITECTURE.md](./ARCHITECTURE.md)
- **Deployment**: See [DEPLOYMENT.md](./DEPLOYMENT.md)
- **AWS Guide**: See [AWS_INTEGRATION.md](./AWS_INTEGRATION.md)

---

**Pro Tips**:
- Use `alias k=kubectl` for faster typing
- Use `docker-compose exec service-name bash` for quick debugging
- Use `watch kubectl get pods -n microservices` to monitor in real-time
- Always check logs first when troubleshooting!
