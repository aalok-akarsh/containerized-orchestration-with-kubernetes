#!/bin/bash

# Deploy to local Kubernetes (Minikube)
# Prerequisites: Minikube should be running
# Usage: bash scripts/deploy-local.sh

set -e

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${BLUE}🚀 Deploying to local Kubernetes cluster...${NC}"

# Check if Minikube is running
if ! command -v minikube &> /dev/null; then
    echo -e "${YELLOW}⚠ Minikube is not installed. Please install Minikube first.${NC}"
    exit 1
fi

if ! minikube status &> /dev/null; then
    echo -e "${YELLOW}⚠ Minikube is not running. Starting Minikube...${NC}"
    minikube start
fi

# Get Minikube IP
MINIKUBE_IP=$(minikube ip)
echo -e "${BLUE}Minikube IP: ${MINIKUBE_IP}${NC}"

# Load images into Minikube
echo -e "${BLUE}Loading Docker images into Minikube...${NC}"
eval $(minikube docker-env)
bash scripts/build-images.sh

# Create namespace
echo -e "${BLUE}Creating namespace...${NC}"
kubectl create namespace microservices --dry-run=client -o yaml | kubectl apply -f -

# Apply Kubernetes manifests
echo -e "${BLUE}Applying Kubernetes manifests...${NC}"
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/configmap.yaml
kubectl apply -f k8s/secrets.yaml.example -k k8s/ || echo -e "${YELLOW}Secrets already exist or using external secret management${NC}"
kubectl apply -f k8s/deployments.yaml
kubectl apply -f k8s/services.yaml

# Wait for deployments to be ready
echo -e "${BLUE}Waiting for deployments to be ready...${NC}"
kubectl wait --for=condition=available --timeout=300s deployment/user-service -n microservices || true
kubectl wait --for=condition=available --timeout=300s deployment/task-service -n microservices || true
kubectl wait --for=condition=available --timeout=300s deployment/api-gateway -n microservices || true

# Get service information
echo -e "\n${GREEN}✓ Deployment complete!${NC}"
echo -e "\n${BLUE}Service Status:${NC}"
kubectl get services -n microservices

echo -e "\n${BLUE}Pod Status:${NC}"
kubectl get pods -n microservices

echo -e "\n${BLUE}Accessing services:${NC}"
minikube service api-gateway -n microservices &
sleep 2

# Show how to access services
echo -e "\n${YELLOW}Quick Access Commands:${NC}"
echo "API Gateway:  minikube service api-gateway -n microservices"
echo "User Service: kubectl port-forward svc/user-service 8001:8001 -n microservices"
echo "Task Service: kubectl port-forward svc/task-service 8002:8002 -n microservices"

echo -e "\n${YELLOW}Testing Health Endpoints:${NC}"
GATEWAY_URL="http://$(minikube ip):$(kubectl get svc api-gateway -n microservices -o jsonpath='{.spec.ports[0].nodePort}')"
echo "Health: curl $GATEWAY_URL/api/health"
echo "Status: curl $GATEWAY_URL/api/status"
