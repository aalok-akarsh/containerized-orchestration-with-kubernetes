#!/bin/bash

# Deploy to AWS EKS (Elastic Kubernetes Service)
# Prerequisites: 
#   - AWS CLI configured
#   - EKS cluster already created
#   - kubectl configured to access EKS cluster
#   - Docker images pushed to ECR
# Usage: bash scripts/deploy-aws.sh

set -e

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

# Configuration
AWS_REGION=${AWS_REGION:-us-east-1}
ECR_REGISTRY=${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com
CLUSTER_NAME=${CLUSTER_NAME:-microservices-cluster}

echo -e "${BLUE}🚀 Deploying to AWS EKS...${NC}"

# Check prerequisites
if ! command -v aws &> /dev/null; then
    echo -e "${RED}✗ AWS CLI is not installed${NC}"
    exit 1
fi

if ! command -v kubectl &> /dev/null; then
    echo -e "${RED}✗ kubectl is not installed${NC}"
    exit 1
fi

# Get AWS Account ID if not set
if [ -z "$AWS_ACCOUNT_ID" ]; then
    AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
    echo -e "${BLUE}AWS Account ID: ${AWS_ACCOUNT_ID}${NC}"
fi

# Update kubeconfig for EKS cluster
echo -e "${BLUE}Updating kubeconfig for EKS cluster ${CLUSTER_NAME}...${NC}"
aws eks update-kubeconfig --name ${CLUSTER_NAME} --region ${AWS_REGION} || {
    echo -e "${RED}✗ Failed to update kubeconfig. Make sure the cluster exists.${NC}"
    exit 1
}

# Login to ECR
echo -e "${BLUE}Logging in to ECR...${NC}"
aws ecr get-login-password --region ${AWS_REGION} | docker login --username AWS --password-stdin ${ECR_REGISTRY}

# Build and push images
echo -e "${BLUE}Building and pushing Docker images to ECR...${NC}"

# Create repositories if they don't exist
for SERVICE in user-service task-service api-gateway; do
    aws ecr describe-repositories --repository-names ${SERVICE} --region ${AWS_REGION} &> /dev/null || {
        echo -e "${BLUE}Creating ECR repository for ${SERVICE}...${NC}"
        aws ecr create-repository --repository-name ${SERVICE} --region ${AWS_REGION}
    }
done

# Build and push images
for SERVICE in user-service task-service api-gateway; do
    echo -e "${BLUE}Building and pushing ${SERVICE}...${NC}"
    docker build -t ${ECR_REGISTRY}/${SERVICE}:latest services/${SERVICE}/
    docker push ${ECR_REGISTRY}/${SERVICE}:latest
    echo -e "${GREEN}✓ ${SERVICE} pushed${NC}"
done

# Create namespace
echo -e "${BLUE}Creating namespace...${NC}"
kubectl create namespace microservices --dry-run=client -o yaml | kubectl apply -f -

# Create image pull secrets for ECR
echo -e "${BLUE}Creating image pull secrets...${NC}"
kubectl create secret docker-registry ecr-secret \
    --docker-server=${ECR_REGISTRY} \
    --docker-username=AWS \
    --docker-password=$(aws ecr get-login-password --region ${AWS_REGION}) \
    -n microservices \
    --dry-run=client -o yaml | kubectl apply -f -

# Apply Kubernetes manifests
echo -e "${BLUE}Applying Kubernetes manifests...${NC}"
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/configmap.yaml

# Create secrets from AWS Secrets Manager (if configured)
echo -e "${BLUE}Setting up secrets...${NC}"
# You can use external-secrets or create them manually
# For now, we'll use the secrets.yaml.example as template
# In production, use AWS Secrets Manager with external-secrets operator

# Apply deployments with ECR image URLs
echo -e "${BLUE}Deploying services...${NC}"

# Patch deployments to use ECR images and image pull secrets
kubectl apply -f k8s/deployments.yaml -n microservices
kubectl apply -f k8s/services.yaml -n microservices

# Patch image pull secrets
for SERVICE in user-service task-service api-gateway; do
    kubectl patch serviceaccount ${SERVICE} -n microservices -p '{"imagePullSecrets": [{"name": "ecr-secret"}]}' || true
    kubectl set image deployment/${SERVICE} ${SERVICE}=${ECR_REGISTRY}/${SERVICE}:latest -n microservices
done

# Wait for deployments
echo -e "${BLUE}Waiting for deployments to be ready...${NC}"
kubectl wait --for=condition=available --timeout=600s deployment/user-service -n microservices || true
kubectl wait --for=condition=available --timeout=600s deployment/task-service -n microservices || true
kubectl wait --for=condition=available --timeout=600s deployment/api-gateway -n microservices || true

# Get LoadBalancer IP/DNS
echo -e "\n${GREEN}✓ Deployment complete!${NC}"

echo -e "\n${BLUE}Service Status:${NC}"
kubectl get services -n microservices

echo -e "\n${BLUE}Pod Status:${NC}"
kubectl get pods -n microservices

# Wait for LoadBalancer to get external IP
echo -e "\n${YELLOW}Waiting for LoadBalancer external IP...${NC}"
kubectl get service api-gateway -n microservices -o wide --watch &
WATCH_PID=$!
sleep 30
kill $WATCH_PID 2>/dev/null || true

# Get the LoadBalancer DNS
EXTERNAL_IP=$(kubectl get svc api-gateway -n microservices -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' || echo "pending")

echo -e "\n${YELLOW}Access Information:${NC}"
echo "API Gateway URL: http://${EXTERNAL_IP}"
echo "Health Check: http://${EXTERNAL_IP}/api/health"
echo "Status: http://${EXTERNAL_IP}/api/status"

echo -e "\n${YELLOW}Monitoring Commands:${NC}"
echo "Watch pods: kubectl get pods -n microservices -w"
echo "View logs: kubectl logs deployment/api-gateway -n microservices -f"
echo "Describe deployment: kubectl describe deployment api-gateway -n microservices"

echo -e "\n${YELLOW}Cost Optimization Tips:${NC}"
echo "✓ Use Spot instances for non-critical services"
echo "✓ Configure HPA (already enabled in deployments)"
echo "✓ Use RDS for database with read replicas"
echo "✓ Enable S3 for static content"
echo "✓ Monitor CloudWatch metrics"
echo "See aws/cost-optimization.md for detailed guide"
