#!/bin/bash

# Cleanup script - Remove resources from Kubernetes cluster
# Usage: bash scripts/cleanup.sh

set -e

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${YELLOW}⚠ WARNING: This will delete all microservices from the cluster!${NC}"
read -p "Are you sure you want to continue? (yes/no): " confirm

if [ "$confirm" != "yes" ]; then
    echo -e "${GREEN}Cleanup cancelled${NC}"
    exit 0
fi

echo -e "${BLUE}🧹 Cleaning up resources...${NC}"

# Delete deployments and services
echo -e "${BLUE}Deleting deployments and services...${NC}"
kubectl delete namespace microservices --ignore-not-found=true

# Wait for namespace deletion
echo -e "${BLUE}Waiting for namespace to be deleted...${NC}"
kubectl wait --for=delete namespace/microservices --timeout=30s 2>/dev/null || true

# Remove local Docker images (optional)
read -p "Remove local Docker images? (yes/no): " remove_images

if [ "$remove_images" = "yes" ]; then
    echo -e "${BLUE}Removing Docker images...${NC}"
    docker rmi user-service:latest task-service:latest api-gateway:latest 2>/dev/null || true
    echo -e "${GREEN}✓ Images removed${NC}"
fi

echo -e "\n${GREEN}✓ Cleanup complete!${NC}"

# Verify cleanup
echo -e "\n${BLUE}Verifying cleanup:${NC}"
kubectl get namespaces | grep microservices || echo -e "${GREEN}✓ Namespace deleted${NC}"
