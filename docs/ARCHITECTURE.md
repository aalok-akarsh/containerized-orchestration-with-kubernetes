# Architecture Overview

## System Design

This microservices architecture demonstrates a scalable, production-ready pattern for containerized applications.

```
┌─────────────────────────────────────────────────────────────┐
│                     External Clients                         │
│                     (Web, Mobile, APIs)                      │
└────────────────────────────┬────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────┐
│                    API Gateway (Load Balancer)              │
│                        Port: 8000                            │
│                                                              │
│  - Request routing to microservices                         │
│  - Service discovery                                         │
│  - Error handling and timeouts                              │
│  - Logging and monitoring                                    │
└────┬────────────────────────────────────────────────────────┘
     │
     ├─────────────────────────┬──────────────────────────┐
     │                         │                          │
     ▼                         ▼                          ▼
┌──────────────┐      ┌──────────────┐      ┌──────────────┐
│  User Service│      │  Task Service│      │   (Future    │
│              │      │              │      │  Services)   │
│ Port: 8001   │      │ Port: 8002   │      │              │
│              │      │              │      └──────────────┘
│ - Create     │      │ - Create     │
│ - Read       │      │ - Read       │
│ - Update     │      │ - Update     │
│ - Delete     │      │ - Delete     │
│   Users      │      │   Tasks      │
└──────┬───────┘      └──────┬───────┘
       │                     │
       └──────────┬──────────┘
                  │
                  ▼
          ┌───────────────┐
          │   Database    │
          │  PostgreSQL   │
          │  Port: 5432   │
          │               │
          │ - Users       │
          │ - Tasks       │
          └───────────────┘
```

## Service Architecture

### API Gateway (Port 8000)
**Purpose**: Entry point for all client requests

**Responsibilities**:
- Route requests to appropriate microservices
- Handle service discovery
- Aggregate responses
- Error handling and timeouts
- Request/response logging
- Health checks for backend services

**Technology**: FastAPI

---

### User Service (Port 8001)
**Purpose**: User management and profiles

**Responsibilities**:
- User CRUD operations
- Email validation
- User profile management
- User data persistence

**Technology**: FastAPI + SQLAlchemy

**Database Tables**:
```sql
users
├── id (Primary Key)
├── email (Unique)
├── name
├── created_at
└── updated_at
```

**Endpoints**:
```
GET    /api/users              - List all users
POST   /api/users              - Create new user
GET    /api/users/{id}         - Get user by ID
PUT    /api/users/{id}         - Update user
DELETE /api/users/{id}         - Delete user
GET    /health                 - Health check
```

---

### Task Service (Port 8002)
**Purpose**: Task management and tracking

**Responsibilities**:
- Task CRUD operations
- Task status management
- User-Task associations
- Task completion tracking

**Technology**: FastAPI + SQLAlchemy

**Database Tables**:
```sql
tasks
├── id (Primary Key)
├── user_id (Foreign Key)
├── title
├── description
├── status (pending, in_progress, completed, cancelled)
├── created_at
├── updated_at
└── completed_at
```

**Task Status Flow**:
```
pending → in_progress → completed
                    ↓
                cancelled
```

**Endpoints**:
```
GET    /api/tasks              - List all tasks
POST   /api/tasks              - Create task
GET    /api/tasks/{id}         - Get task by ID
PUT    /api/tasks/{id}         - Update task
DELETE /api/tasks/{id}         - Delete task
GET    /api/tasks/user/{user_id} - Get user's tasks
GET    /health                 - Health check
```

---

## Communication Patterns

### Synchronous Communication
- **Client ↔ API Gateway**: RESTful HTTP/HTTPS
- **API Gateway ↔ Microservices**: HTTP via service discovery

### Health Checks
```
Client
  ↓
API Gateway (/api/status)
  ├─→ User Service (/health)
  ├─→ Task Service (/health)
  └─→ Database connection test
```

---

## Data Flow Examples

### Creating a Task for a User

```
1. Client sends POST /api/tasks to API Gateway
   {
     "user_id": 1,
     "title": "Complete project",
     "status": "pending"
   }

2. API Gateway routes to Task Service

3. Task Service:
   - Validates input
   - Creates database record
   - Returns created task

4. Response back to client
```

### Listing User's Tasks

```
1. Client sends GET /api/tasks/user/1 to API Gateway

2. API Gateway routes to Task Service

3. Task Service:
   - Queries tasks where user_id = 1
   - Returns filtered results

4. Response to client
```

---

## Deployment Architecture

### Local Development (Docker Compose)
```
Your Machine
├── Docker Desktop
│   ├── API Gateway (8000)
│   ├── User Service (8001)
│   ├── Task Service (8002)
│   ├── PostgreSQL (5432)
│   └── Network: microservices-network
└── Volumes: postgres_data
```

### Kubernetes (Minikube/EKS)
```
Kubernetes Cluster
├── Namespace: microservices
│
├── Deployments
│   ├── api-gateway (2-5 replicas)
│   ├── user-service (2-5 replicas)
│   └── task-service (2-5 replicas)
│
├── Services
│   ├── ClusterIP: user-service:8001
│   ├── ClusterIP: task-service:8002
│   └── LoadBalancer: api-gateway:80
│
├── ConfigMap: app-config
├── Secrets: db-credentials
│
└── HorizontalPodAutoscalers
    ├── api-gateway-hpa
    ├── user-service-hpa
    └── task-service-hpa
```

### AWS EKS
```
AWS Account
├── EKS Cluster (microservices-cluster)
│   ├── EC2 Nodes (on-demand or Spot)
│   │
│   └── Kubernetes Resources (as above)
│
├── RDS PostgreSQL
│   ├── Multi-AZ deployment
│   ├── Read replicas (optional)
│   └── Automated backups
│
├── S3 Bucket
│   ├── Application files
│   └── Backups
│
├── ECR Repositories
│   ├── api-gateway
│   ├── user-service
│   └── task-service
│
└── CloudWatch
    ├── Logs
    ├── Metrics
    └── Alarms
```

---

## Scalability Patterns

### Horizontal Scaling
Services can scale independently based on load:

```
Low Traffic:
┌─────────────┐
│ api-gateway │  (1 replica)
├─────────────┤
│user-service │  (1 replica)
├─────────────┤
│task-service │  (1 replica)
└─────────────┘

High Traffic:
┌─────────────────────────────────┐
│ api-gateway │ api-gateway │ api-gateway │  (3 replicas)
├─────────────────────────────────┤
│user-service │ user-service     │  (2 replicas)
├─────────────────────────────────┤
│task-service │ task-service │ task-service │  (3 replicas)
└─────────────────────────────────┘
```

### Load Balancing
- **Within Kubernetes**: Service load balancing with round-robin
- **External (AWS EKS)**: Network Load Balancer
- **Auto-scaling**: HPA triggers scale-up at 70% CPU / 80% memory

---

## Resilience Patterns

### Health Checks
```yaml
Liveness Probe:  Restarts pod if unhealthy
  └─ Checks /health every 20s
  └─ After 3 failures, restarts pod

Readiness Probe: Removes from traffic if unhealthy
  └─ Checks /health every 10s
  └─ Waits 10s before first check
  └─ Fails after 3 attempts
```

### Circuit Breaking
API Gateway implements timeouts:
- Service request timeout: 5 seconds
- Fails if service is unresponsive

### Graceful Shutdown
- Pre-stop hook: 15 second delay
- Allows in-flight requests to complete
- Termination grace period: 30 seconds

---

## Security Layers

### Network Layer
- Network Policies restrict pod-to-pod communication
- Only API Gateway accepts external traffic
- Services communicate only within namespace

### Data Layer
- Database credentials stored in Kubernetes Secrets
- IAM roles for AWS service access
- SSL/TLS for data in transit (in production)

### Application Layer
- Input validation on all endpoints
- Error messages don't leak sensitive info
- Health endpoints return minimal info

---

## Monitoring and Observability

### Logs
- Structured JSON logging
- Centralized collection (CloudWatch in AWS)
- Log retention: 7 days (configurable)

### Metrics
- Pod CPU and memory usage
- Request latency and throughput
- Error rates and success rates
- Database connection pool usage

### Alerts (AWS CloudWatch)
- High CPU utilization (>80%)
- High memory utilization (>80%)
- Service unavailability
- Error rate spikes

---

## Future Enhancements

### Caching Layer
```
Client
  ↓
API Gateway
  ↓
Redis Cache (1-hour TTL)
  ↓
Microservices
  ↓
PostgreSQL
```

### Message Queue
```
Task Service → RabbitMQ/SQS → Background Worker
  (Async notification service)
```

### Service Mesh
```
Istio/Linkerd for advanced:
- Traffic management
- Circuit breaking
- Distributed tracing
- Mutual TLS
- Rate limiting
```

---

## Performance Characteristics

### Expected Performance
- **Response time**: 50-200ms (p95)
- **Throughput**: 100-1000 requests/second
- **Database connections**: 5-20 concurrent
- **Pod memory**: 128-512 MB
- **Pod CPU**: 100m-500m

### Bottleneck Points
1. Database queries (most critical)
   - Solution: Add Redis caching
2. Network latency between services
   - Solution: Co-locate in same availability zone
3. Single database instance
   - Solution: Read replicas for queries

---

## Technology Choices Rationale

| Component | Choice | Why |
|-----------|--------|-----|
| Language | Python | Fast iteration, rich ecosystem |
| Framework | FastAPI | High performance, async support |
| ORM | SQLAlchemy | Flexibility, powerful queries |
| Database | PostgreSQL | Reliability, ACID transactions |
| Container | Docker | Consistency across environments |
| Orchestration | Kubernetes | Industry standard, multi-cloud |
| Cloud | AWS | Market leader, comprehensive services |

---

## References

- [12-Factor App](https://12factor.net/)
- [Microservices Patterns](https://microservices.io/patterns/)
- [Kubernetes Best Practices](https://kubernetes.io/docs/concepts/configuration/overview/)
- [AWS Well-Architected Framework](https://aws.amazon.com/architecture/well-architected/)
