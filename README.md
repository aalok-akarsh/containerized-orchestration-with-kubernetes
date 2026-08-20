# Containerized Orchestration with Kubernetes - Python Microservices

A production-ready Python microservices architecture with Docker and Kubernetes orchestration, designed for AWS integration with cost optimization in mind.

## 📚 Project Overview

This project demonstrates a scalable microservices architecture with:
- **User Service**: Manages user profiles and authentication
- **Task Service**: Manages tasks and workflows
- **API Gateway**: Routes requests to microservices
- **Docker**: Container packaging
- **Kubernetes**: Local orchestration (with Minikube) and AWS EKS
- **AWS Integration**: RDS, S3, IAM, CloudWatch

## 🎯 Learning Objectives

By completing this project, you'll learn:
1. Python microservices architecture
2. Docker containerization and image building
3. Kubernetes deployment, services, and configuration management
4. AWS service integration (RDS, S3)
5. Environment management and secrets handling
6. CI/CD pipeline basics
7. Cost optimization strategies for AWS

## 📁 Project Structure

```
.
├── services/
│   ├── user-service/          # User management microservice
│   │   ├── app.py
│   │   ├── requirements.txt
│   │   ├── Dockerfile
│   │   └── tests/
│   ├── task-service/          # Task management microservice
│   │   ├── app.py
│   │   ├── requirements.txt
│   │   ├── Dockerfile
│   │   └── tests/
│   └── api-gateway/           # API Gateway service
│       ├── app.py
│       ├── requirements.txt
│       ├── Dockerfile
│       └── tests/
├── k8s/                        # Kubernetes manifests
│   ├── namespace.yaml
│   ├── user-service-deployment.yaml
│   ├── task-service-deployment.yaml
│   ├── api-gateway-deployment.yaml
│   ├── services.yaml
│   ├── configmap.yaml
│   └── secrets.yaml.example
├── docker-compose.yml          # Local development setup
├── scripts/
│   ├── build-images.sh
│   ├── deploy-local.sh
│   ├── deploy-aws.sh
│   └── cleanup.sh
├── aws/                        # AWS integration examples
│   ├── rds-setup.md
│   ├── s3-setup.md
│   ├── eks-setup.md
│   └── cost-optimization.md
├── docs/
│   ├── GETTING_STARTED.md
│   ├── DEPLOYMENT.md
│   ├── AWS_INTEGRATION.md
│   └── COST_GUIDE.md
└── .gitignore
```

## 🚀 Quick Start

### Prerequisites
- Python 3.10+
- Docker Desktop or Docker Engine
- kubectl
- (Optional) Minikube for local Kubernetes testing
- AWS CLI configured (for AWS deployment)

### Local Development (Docker Compose)

```bash
# Clone and setup
cd containerized-orchestration-with-kubernetes
docker-compose up -d

# Check services
docker ps
curl http://localhost:8000/api/health
```

### Kubernetes (Local with Minikube)

```bash
# Start Minikube
minikube start

# Build images (or use pre-built)
bash scripts/build-images.sh

# Deploy to Minikube
bash scripts/deploy-local.sh

# Access services
minikube service api-gateway -n microservices
```

### AWS Deployment (EKS)

```bash
# Setup EKS cluster (see aws/eks-setup.md)
bash scripts/deploy-aws.sh

# Monitor deployment
kubectl get pods -n microservices
```

## 📚 Detailed Documentation

- **[Getting Started](./docs/GETTING_STARTED.md)**: Development environment setup
- **[Deployment Guide](./docs/DEPLOYMENT.md)**: Local and AWS deployment
- **[AWS Integration](./docs/AWS_INTEGRATION.md)**: Database, storage, and other AWS services
- **[Cost Optimization](./docs/COST_GUIDE.md)**: Best practices for cost-effective operations

## 💰 Cost Optimization Tips

✅ Use AWS free tier  
✅ Auto-scale based on load  
✅ Use Spot instances for non-critical workloads  
✅ Implement proper resource requests/limits  
✅ Monitor CloudWatch metrics  
✅ Use RDS Read Replicas strategically  

See [COST_GUIDE.md](./aws/cost-optimization.md) for detailed strategies.

## 🔧 Architecture Decisions

### Why Python?
- Fast to develop and iterate
- Rich ecosystem for web services (FastAPI, Flask)
- Excellent for data processing
- Good for AWS integration (boto3)

### Why Kubernetes?
- Industry standard for orchestration
- Automatic scaling and self-healing
- Multi-cloud portability
- AWS EKS integration

### Why Microservices?
- Independent scaling of services
- Technology flexibility per service
- Easier to test and deploy
- Better fault isolation

## 📊 API Endpoints

### User Service
```
GET    /api/users
POST   /api/users
GET    /api/users/{id}
PUT    /api/users/{id}
DELETE /api/users/{id}
```

### Task Service
```
GET    /api/tasks
POST   /api/tasks
GET    /api/tasks/{id}
PUT    /api/tasks/{id}
DELETE /api/tasks/{id}
GET    /api/tasks/user/{user_id}
```

### API Gateway
```
GET /api/health
GET /api/status
```

## 🛠️ Development Workflow

1. **Make code changes** in `services/`
2. **Test locally** with Docker Compose
3. **Build Docker images** with `build-images.sh`
4. **Deploy to Minikube** with `deploy-local.sh`
5. **Test in Kubernetes** environment
6. **Deploy to AWS EKS** with `deploy-aws.sh`

## 📝 Environment Variables

See each service's `.env.example` for required variables:
- Database credentials
- AWS credentials (IAM role preferred in production)
- Service URLs
- Logging levels

## 🤝 Contributing

1. Create a feature branch
2. Make changes and test locally
3. Push and create a pull request
4. Deploy to staging cluster
5. Merge to main after approval

## 📖 Additional Resources

- [FastAPI Documentation](https://fastapi.tiangolo.com/)
- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [Docker Documentation](https://docs.docker.com/)
- [AWS EKS Guide](https://docs.aws.amazon.com/eks/)
- [AWS Cost Explorer](https://aws.amazon.com/aws-cost-management/aws-cost-explorer/)

## ⚠️ Security Notes

- Never commit secrets or credentials
- Use AWS IAM roles instead of access keys in production
- Enable encryption for data at rest and in transit
- Use NetworkPolicies in Kubernetes
- Implement RBAC (Role-Based Access Control)

## 📜 License

MIT License - See LICENSE file

## 🎓 Next Steps After Completing This Project

1. Add message queues (RabbitMQ, SQS)
2. Implement event-driven architecture
3. Add comprehensive monitoring (Prometheus, Grafana)
4. Setup CI/CD pipeline (GitHub Actions, GitLab CI)
5. Add service mesh (Istio, Linkerd)
6. Implement advanced security (mTLS, RBAC)
7. Add database migrations
8. Implement caching layer (Redis, ElastiCache)

---

Happy learning! 🚀