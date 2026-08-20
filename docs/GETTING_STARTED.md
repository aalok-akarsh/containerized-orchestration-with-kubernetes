# Getting Started with Containerized Orchestration

This guide will help you set up your development environment and run the microservices locally.

## 📋 Prerequisites

Before you start, ensure you have installed:

### Required
- **Python 3.10+** - [Download](https://www.python.org/downloads/)
- **Docker** - [Download](https://www.docker.com/products/docker-desktop)
- **Docker Compose** - Usually comes with Docker Desktop
- **Git** - [Download](https://git-scm.com/downloads)

### Optional (for Kubernetes testing)
- **Minikube** - [Installation Guide](https://minikube.sigs.k8s.io/docs/start/)
- **kubectl** - [Installation Guide](https://kubernetes.io/docs/tasks/tools/)

### Optional (for AWS deployment)
- **AWS CLI** - [Installation Guide](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)
- **AWS Account** with appropriate permissions

## 🚀 Quick Start (Docker Compose)

The easiest way to get started is using Docker Compose, which sets up all services locally.

### Step 1: Clone the Repository

```bash
cd containerized-orchestration-with-kubernetes
```

### Step 2: Start Services

```bash
docker-compose up -d
```

This will:
- Start PostgreSQL database
- Build and start User Service (port 8001)
- Build and start Task Service (port 8002)
- Build and start API Gateway (port 8000)

### Step 3: Verify Services

```bash
# Check running containers
docker ps

# Test health endpoints
curl http://localhost:8000/api/health
curl http://localhost:8000/api/status
```

### Step 4: Test API Endpoints

#### Create a User
```bash
curl -X POST http://localhost:8000/api/users \
  -H "Content-Type: application/json" \
  -d '{
    "email": "john@example.com",
    "name": "John Doe"
  }'
```

#### List Users
```bash
curl http://localhost:8000/api/users
```

#### Create a Task
```bash
curl -X POST http://localhost:8000/api/tasks \
  -H "Content-Type: application/json" \
  -d '{
    "user_id": 1,
    "title": "First Task",
    "description": "This is my first task",
    "status": "pending"
  }'
```

#### List Tasks
```bash
curl http://localhost:8000/api/tasks
```

#### Get Tasks for User
```bash
curl http://localhost:8000/api/tasks/user/1
```

### Step 5: View Logs

```bash
# View logs from all services
docker-compose logs -f

# View logs from specific service
docker-compose logs -f user-service
docker-compose logs -f task-service
docker-compose logs -f api-gateway
```

### Step 6: Stop Services

```bash
# Stop all services
docker-compose down

# Stop and remove volumes (clears database)
docker-compose down -v
```

## 🛠️ Development Workflow

### Modifying Code

When you make changes to the application code:

1. **For development changes**, restart the affected service:
```bash
docker-compose restart user-service
```

2. **For dependency changes**, rebuild the image:
```bash
docker-compose up -d --build user-service
```

3. **For all services**, rebuild everything:
```bash
docker-compose down
docker-compose up -d --build
```

### Accessing Database

To access the PostgreSQL database directly:

```bash
# Connect to the database
docker exec -it microservices-postgres psql -U microservices -d microservices_db

# Common commands:
\dt              # List tables
\d+ users        # Describe users table
SELECT * FROM users;
\q               # Exit psql
```

### Debugging

Enable debug logging by modifying `docker-compose.yml`:

```yaml
environment:
  LOG_LEVEL: DEBUG
```

## 🎓 Learning Path

### Step 1: Understand the Architecture
- Read the [README.md](../README.md) to understand the overall structure
- Review the service endpoints in each `app.py` file
- Understand how services communicate via the API Gateway

### Step 2: Explore the Code
- **User Service**: [services/user-service/app.py](../services/user-service/app.py)
  - Database models and relationships
  - CRUD operations with SQLAlchemy
  - Error handling and validation

- **Task Service**: [services/task-service/app.py](../services/task-service/app.py)
  - Task status management
  - User-Task relationships
  - Date tracking (created_at, completed_at)

- **API Gateway**: [services/api-gateway/app.py](../services/api-gateway/app.py)
  - Request routing
  - Service discovery
  - Error handling and timeouts

### Step 3: Learn Docker
- Examine Dockerfiles in each service
- Understand layers and best practices
- Learn about health checks

### Step 4: Move to Kubernetes
- See [DEPLOYMENT.md](./DEPLOYMENT.md) for Kubernetes setup
- Deploy to Minikube locally
- Learn about Deployments, Services, ConfigMaps, Secrets

### Step 5: AWS Integration
- See [AWS_INTEGRATION.md](./AWS_INTEGRATION.md)
- Integrate with RDS and S3
- Deploy to EKS

## 📦 Project Structure

```
services/
├── user-service/
│   ├── app.py              # FastAPI application
│   ├── Dockerfile          # Container definition
│   ├── requirements.txt     # Python dependencies
│   └── tests/              # Unit tests
├── task-service/
│   ├── app.py
│   ├── Dockerfile
│   ├── requirements.txt
│   └── tests/
└── api-gateway/
    ├── app.py
    ├── Dockerfile
    ├── requirements.txt
    └── tests/

k8s/
├── namespace.yaml          # Kubernetes namespace
├── deployments.yaml        # Service deployments & HPA
├── services.yaml           # Kubernetes services & network policies
├── configmap.yaml          # Configuration
└── secrets.yaml.example    # Secrets template

docker-compose.yml         # Local development setup
```

## 🐛 Troubleshooting

### Services won't start
```bash
# Check logs
docker-compose logs

# Verify images were built
docker images | grep -E "user-service|task-service|api-gateway"

# Rebuild from scratch
docker-compose down -v
docker-compose up -d --build
```

### Database connection errors
```bash
# Verify PostgreSQL is running
docker ps | grep postgres

# Check database logs
docker-compose logs postgres

# Test connection
docker exec microservices-postgres psql -U microservices -d microservices_db -c "SELECT version();"
```

### Port conflicts
```bash
# Check if ports are in use
lsof -i :8000
lsof -i :8001
lsof -i :8002
lsof -i :5432

# Modify docker-compose.yml to use different ports
```

## 📚 Next Steps

1. **Add tests** - Create unit tests in the `tests/` directories
2. **Add authentication** - Implement JWT-based auth
3. **Add caching** - Integrate Redis for caching
4. **Add monitoring** - Set up Prometheus and Grafana
5. **Add CI/CD** - Set up GitHub Actions
6. **Deploy to AWS** - Follow [DEPLOYMENT.md](./DEPLOYMENT.md)

## 📖 Additional Resources

- [FastAPI Documentation](https://fastapi.tiangolo.com/)
- [Docker Documentation](https://docs.docker.com/)
- [Docker Compose Documentation](https://docs.docker.com/compose/)
- [SQLAlchemy ORM Tutorial](https://docs.sqlalchemy.org/en/20/orm/index.html)
- [PostgreSQL Documentation](https://www.postgresql.org/docs/)

## 💡 Tips

- Use `docker-compose logs --tail 50` to see last 50 lines of logs
- Use `docker-compose ps` to see service status
- Use `docker-compose exec service-name bash` to get shell access to a container
- Use `Ctrl+C` to stop `docker-compose up -d` output
- Use `docker-compose down` before making major changes

## ⚠️ Important Notes

- Never commit database credentials or secrets to version control
- Use `.env` files for local development (not committed)
- Always use environment variables for configuration
- Keep images lean (use slim variants)
- Monitor resource usage and set limits
- Use health checks for production readiness

Happy coding! 🚀
