# Containerized Orchestration with Kubernetes — Python Microservices

A hands-on DevOps project for deploying Python microservices with Docker and Kubernetes. The application was tested locally and deployed to **Amazon EKS**, with the API Gateway exposed through an AWS LoadBalancer.

The project focuses on practical Kubernetes and DevOps concepts such as containerization, Deployments, Services, Pods, service discovery, configuration management, health checks, and AWS integration.

---

## Project Overview

The application is divided into three main services:

* **User Service** — Handles user-related operations.
* **Task Service** — Handles task-related operations.
* **API Gateway** — Provides the external entry point and routes requests to the backend services.

A PostgreSQL database is also deployed as part of the Kubernetes environment.

The application can be run using Docker Compose for local development and Kubernetes for container orchestration.

For the cloud deployment, the workloads were deployed to **Amazon EKS** and the API Gateway was exposed using a Kubernetes `LoadBalancer` Service.

---

## Technologies Used

| Technology       | Purpose                       |
| ---------------- | ----------------------------- |
| Python           | Microservice development      |
| FastAPI          | REST API framework            |
| Docker           | Containerization              |
| Docker Compose   | Local container orchestration |
| Kubernetes       | Container orchestration       |
| Minikube         | Local Kubernetes testing      |
| Amazon EKS       | Managed Kubernetes on AWS     |
| kubectl          | Kubernetes cluster management |
| PostgreSQL       | Database                      |
| AWS LoadBalancer | External API access           |
| Amazon EC2       | EKS worker nodes              |
| Git & GitHub     | Version control               |

---

## Architecture

```text
                         Internet
                            |
                            v
                 +----------------------+
                 |   AWS LoadBalancer   |
                 +----------+-----------+
                            |
                            v
                 +----------------------+
                 |     API Gateway      |
                 |       Port 8000      |
                 +----------+-----------+
                            |
              +-------------+-------------+
              |                           |
              v                           v
      +---------------+           +---------------+
      | User Service  |           | Task Service  |
      |    :8001      |           |    :8002      |
      +-------+-------+           +-------+-------+
              |                           |
              +-------------+-------------+
                            |
                            v
                    +---------------+
                    |   PostgreSQL  |
                    |     :5432     |
                    +---------------+

                         Amazon EKS
                  Kubernetes Worker Nodes
```

### Kubernetes communication

The API Gateway is externally accessible through the AWS LoadBalancer.

The backend services remain internal Kubernetes `ClusterIP` services:

```text
AWS LoadBalancer
       |
       v
API Gateway
   |       |
   v       v
User     Task
Service  Service
   \       /
    \     /
     v   v
   PostgreSQL
```

---

## Kubernetes Environment

The application was deployed to an Amazon EKS cluster.

The cluster contains multiple worker nodes running Amazon Linux with the EKS Kubernetes runtime.

![EKS Nodes](./screenshots/EKS%20Nodes.png)

*Amazon EKS worker nodes running the Kubernetes workloads.*

The cluster nodes were verified using:

```bash
kubectl get nodes -o wide
```

This helped verify that the EKS worker nodes were available and in the `Ready` state before deploying the application workloads.

---

## Project Structure

```text
containerized-orchestration-with-kubernetes/
│
├── services/
│   ├── user-service/
│   │   ├── app.py
│   │   ├── requirements.txt
│   │   ├── Dockerfile
│   │   └── tests/
│   │
│   ├── task-service/
│   │   ├── app.py
│   │   ├── requirements.txt
│   │   ├── Dockerfile
│   │   └── tests/
│   │
│   └── api-gateway/
│       ├── app.py
│       ├── requirements.txt
│       ├── Dockerfile
│       └── tests/
│
├── k8s/
│   ├── namespace.yaml
│   ├── user-service-deployment.yaml
│   ├── task-service-deployment.yaml
│   ├── api-gateway-deployment.yaml
│   ├── services.yaml
│   ├── configmap.yaml
│   └── secrets.yaml.example
│
├── scripts/
│   ├── build-images.sh
│   ├── deploy-local.sh
│   ├── deploy-aws.sh
│   └── cleanup.sh
│
├── aws/
│   ├── rds-setup.md
│   ├── s3-setup.md
│   ├── eks-setup.md
│   └── cost-optimization.md
│
├── docs/
│   ├── GETTING_STARTED.md
│   ├── DEPLOYMENT.md
│   ├── AWS_INTEGRATION.md
│   └── COST_GUIDE.md
│
├── screenshots/
│   ├── 200 OK Response.png
│   ├── AWS Load Balancer.png
│   ├── All Microservices Running.png
│   ├── EKS Nodes.png
│   ├── Kubernetes Deployments.png
│   ├── Kubernetes.png
│   └── Rollout.png
│
├── docker-compose.yml
├── .gitignore
└── README.md
```

---

# What I Built

## 1. Python Microservices

The application is separated into independent services instead of running everything inside a single application.

### User Service

Responsible for user-related operations.

```text
GET     /api/users
POST    /api/users
GET     /api/users/{id}
PUT     /api/users/{id}
DELETE  /api/users/{id}
```

### Task Service

Responsible for task-related operations.

```text
GET     /api/tasks
POST    /api/tasks
GET     /api/tasks/{id}
PUT     /api/tasks/{id}
DELETE  /api/tasks/{id}
GET     /api/tasks/user/{user_id}
```

### API Gateway

Acts as the entry point for external requests.

```text
GET /api/health
GET /api/status
```

---

# Docker

Each microservice has its own Dockerfile and dependency file.

Example Docker build:

```bash
docker build -t user-service ./services/user-service
docker build -t task-service ./services/task-service
docker build -t api-gateway ./services/api-gateway
```

The images can be tested locally before deploying them to Kubernetes.

---

# Local Development with Docker Compose

Start the application:

```bash
docker compose up -d --build
```

Check the containers:

```bash
docker ps
```

Test the API Gateway:

```bash
curl http://localhost:8000/api/health
```

Stop the application:

```bash
docker compose down
```

Docker Compose is useful for quickly testing the application before introducing Kubernetes.

---

# Kubernetes Deployment

The Kubernetes configuration is organized under the `k8s/` directory.

The deployment includes:

* Namespace
* Deployments
* Services
* ConfigMap
* Secrets
* PostgreSQL
* API Gateway
* User Service
* Task Service

The workloads run inside the:

```text
microservices
```

namespace.

---

## Kubernetes Deployments

The application components are managed through Kubernetes Deployments.

```bash
kubectl get deployments -n microservices
```

![Kubernetes Deployments](./screenshots/Kubernetes%20Deployments.png)

The deployment status shows the application workloads as available:

```text
api-gateway       1/1
postgres          1/1
task-service      1/1
user-service      1/1
```

This confirms that the desired number of replicas are available for the deployments.

---

## Running Pods

The individual workloads run as Kubernetes Pods.

```bash
kubectl get pods -n microservices -o wide
```

![All Microservices Running](./screenshots/All%20Microservices%20Running.png)

The screenshot shows the API Gateway, Task Service, User Service, and PostgreSQL Pods running inside the EKS cluster.

The `-o wide` option also provides additional information such as:

* Pod IP
* Node
* Pod status
* Restart count
* Pod age

---

## Kubernetes Services

The services provide stable network endpoints for the application components.

```bash
kubectl get svc -n microservices
```

The expected structure is:

```text
api-gateway       LoadBalancer
postgres          ClusterIP
task-service      ClusterIP
user-service      ClusterIP
```

The backend services use `ClusterIP` because they only need to be reachable from inside the Kubernetes cluster.

The API Gateway uses `LoadBalancer` because it needs to receive external traffic.

---

# AWS LoadBalancer

The API Gateway was exposed using a Kubernetes `LoadBalancer` Service.

```bash
kubectl get svc -n microservices
```

![AWS Load Balancer](./screenshots/AWS%20Load%20Balancer.png)

The Kubernetes Service received an AWS load balancer endpoint.

The request flow is:

```text
Internet
   |
   v
AWS LoadBalancer
   |
   v
API Gateway Service
   |
   v
API Gateway Pod
   |
   +---------> User Service
   |
   +---------> Task Service
```

This demonstrates how a Kubernetes `LoadBalancer` Service can be used to expose an application running inside Amazon EKS.

---

# API Health Check

After deploying the application, I tested the API Gateway through the AWS LoadBalancer endpoint.

Example:

```bash
curl -i http://<AWS-LOAD-BALANCER>/api/health
```

The API returned:

```text
HTTP/1.1 200 OK
```

![API Health Check](./screenshots/200%20OK%20Response.png)

The response included:

```json
{
  "status": "healthy",
  "service": "api-gateway"
}
```

This confirms that:

1. The AWS LoadBalancer is reachable.
2. The request reaches the API Gateway.
3. The API Gateway application is running.
4. The health endpoint is responding successfully.

---

# Deployment Rollout

After applying the Kubernetes manifests, I verified the rollout status of the application deployments.

```bash
kubectl rollout status deployment/api-gateway -n microservices
kubectl rollout status deployment/task-service -n microservices
kubectl rollout status deployment/user-service -n microservices
```

![Kubernetes Rollout](./screenshots/Rollout.png)

The deployments reported successful rollout completion.

This provides a simple way to verify that the new Deployment revision has completed successfully.

---

# Kubernetes Troubleshooting

One of the useful parts of working with Kubernetes is being able to inspect and recover workloads.

For example, Pods can be deleted manually:

```bash
kubectl delete pod <pod-name> -n microservices
```

The Deployment controller will create a replacement Pod automatically when the desired replica count is not satisfied.

Check the result with:

```bash
kubectl get pods -n microservices
```

This demonstrates one of the basic self-healing capabilities provided by Kubernetes Deployments.

---

# Useful Kubernetes Commands

### Check Nodes

```bash
kubectl get nodes -o wide
```

### Check Pods

```bash
kubectl get pods -n microservices
```

### Check Pods with Node Information

```bash
kubectl get pods -n microservices -o wide
```

### Check Deployments

```bash
kubectl get deployments -n microservices
```

### Check Services

```bash
kubectl get svc -n microservices
```

### Describe a Pod

```bash
kubectl describe pod <pod-name> -n microservices
```

### View Logs

```bash
kubectl logs <pod-name> -n microservices
```

### Follow Logs

```bash
kubectl logs -f <pod-name> -n microservices
```

### Check Rollout

```bash
kubectl rollout status deployment/<deployment-name> -n microservices
```

### Restart a Deployment

```bash
kubectl rollout restart deployment/<deployment-name> -n microservices
```

---

# Configuration Management

Application configuration is separated from the container image.

Non-sensitive configuration can be stored using a Kubernetes ConfigMap.

Sensitive configuration should be stored using Kubernetes Secrets.

Example:

```bash
kubectl create secret generic app-secrets \
  --from-literal=DB_USERNAME=<username> \
  --from-literal=DB_PASSWORD=<password> \
  -n microservices
```

Credentials should never be committed to GitHub.

For AWS workloads, IAM roles should be preferred over long-lived AWS access keys.

---

# Database

PostgreSQL is included in the Kubernetes environment.

The PostgreSQL service is internally exposed using:

```text
postgres:5432
```

Application services can communicate with PostgreSQL using the Kubernetes Service name rather than relying on a Pod IP.

For a production environment, a managed database such as Amazon RDS would be a better choice than running the database directly inside the application cluster.

---

# AWS Integration

The project is structured so that the Kubernetes workloads can integrate with AWS services.

Potential AWS components include:

```text
Amazon EKS
Amazon RDS
Amazon S3
AWS IAM
Amazon CloudWatch
AWS LoadBalancer
```

### Amazon EKS

Used to run the Kubernetes workloads.

### Amazon RDS

Can be used as the managed PostgreSQL database for a production deployment.

### Amazon S3

Can be used for static assets, backups, or object storage.

### AWS IAM

Used to control access to AWS resources.

### Amazon CloudWatch

Can be used for application and infrastructure monitoring, metrics, and logs.

---

# Security

Some basic security practices considered in the project include:

* Do not commit credentials to Git.
* Use Kubernetes Secrets for sensitive configuration.
* Use IAM roles instead of hard-coded AWS credentials.
* Keep internal services as `ClusterIP` where external access is not required.
* Use RBAC for Kubernetes access control.
* Apply NetworkPolicies where network isolation is required.
* Use HTTPS/TLS for production traffic.
* Keep Docker images and Python dependencies updated.
* Define resource requests and limits for production workloads.

---

# Cost Optimization

The AWS deployment should be managed with cost awareness, especially during development.

Some practices include:

* Keep the EKS cluster appropriately sized.
* Remove unused AWS resources.
* Monitor AWS spending.
* Use AWS Cost Explorer.
* Configure billing alerts.
* Define Kubernetes CPU and memory requests/limits.
* Avoid unnecessary load balancers and managed resources during testing.
* Use autoscaling when the workload requires it.

AWS pricing changes over time, so current AWS pricing should always be checked before deploying production infrastructure.

---

# Deployment Workflow

The overall development and deployment workflow is:

```text
        Code Changes
             |
             v
       Local Testing
             |
             v
        Docker Build
             |
             v
      Container Testing
             |
             v
      Kubernetes Deploy
             |
             v
      Minikube Testing
             |
             v
       Amazon EKS
             |
             v
     AWS LoadBalancer
             |
             v
        API Testing
             |
             v
      Health Verification
```

---

# Development Workflow

The project can be developed using the following workflow:

```text
1. Modify application code
2. Run application tests
3. Build Docker images
4. Test containers locally
5. Deploy to Kubernetes
6. Check Pods and Deployments
7. Check Kubernetes Services
8. Test API endpoints
9. Inspect logs if required
10. Verify rollout status
11. Push changes to GitHub
```

---

# What I Learned

This project gave me practical experience with the complete container-to-Kubernetes workflow.

The main areas I worked with were:

* Python microservices
* FastAPI
* Docker image creation
* Docker Compose
* Kubernetes Deployments
* Kubernetes Services
* Kubernetes Pods
* ConfigMaps
* Secrets
* PostgreSQL
* Kubernetes namespaces
* Service discovery
* Kubernetes rollout management
* Pod troubleshooting
* Amazon EKS
* AWS LoadBalancer
* Kubernetes networking
* API health checks
* Git and GitHub

One of the important things I learned was that deploying an application to Kubernetes involves more than simply creating Pods. The application also needs Services for networking, Deployments for workload management, configuration management, health checks, and a reliable way to expose the application when external traffic is required.

---

# Future Improvements

The current implementation provides a base that can be extended with additional DevOps practices.

Possible improvements include:

* GitHub Actions CI/CD
* Terraform infrastructure provisioning
* Helm charts
* Horizontal Pod Autoscaler
* Prometheus monitoring
* Grafana dashboards
* Centralized logging
* Container image scanning
* AWS Secrets Manager
* Amazon RDS
* Redis caching
* Kubernetes NetworkPolicies
* Ingress Controller
* TLS/HTTPS
* Automated integration testing
* Blue/Green or Canary deployments

These are planned improvements and should not be considered part of the current implementation unless configured in the repository.

---

# Project Screenshots

The repository contains screenshots from the actual Kubernetes and AWS deployment.

### Kubernetes Environment

![Kubernetes](./screenshots/Kubernetes.png)

### EKS Worker Nodes

![EKS Nodes](./screenshots/EKS%20Nodes.png)

### Kubernetes Deployments

![Kubernetes Deployments](./screenshots/Kubernetes%20Deployments.png)

### Running Microservices

![All Microservices Running](./screenshots/All%20Microservices%20Running.png)

### AWS LoadBalancer

![AWS Load Balancer](./screenshots/AWS%20Load%20Balancer.png)

### Successful Kubernetes Rollout

![Rollout](./screenshots/Rollout.png)

### API Health Check — HTTP 200 OK

![200 OK Response](./screenshots/200%20OK%20Response.png)

---

# Repository

GitHub:

https://github.com/aalok-akarsh/containerized-orchestration-with-kubernetes

---

**Built as a practical DevOps project to understand containerization, Kubernetes orchestration, and deployment on Amazon EKS.**
