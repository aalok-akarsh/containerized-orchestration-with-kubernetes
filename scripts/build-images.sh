#!/bin/bash

# Build Docker images for all microservices
# Usage: bash scripts/build-images.sh

set -e

echo "🐳 Building Docker images..."

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Build User Service
echo -e "${BLUE}Building User Service...${NC}"
docker build -t user-service:latest services/user-service/
echo -e "${GREEN}✓ User Service built${NC}"

# Build Task Service
echo -e "${BLUE}Building Task Service...${NC}"
docker build -t task-service:latest services/task-service/
echo -e "${GREEN}✓ Task Service built${NC}"

# Build API Gateway
echo -e "${BLUE}Building API Gateway...${NC}"
docker build -t api-gateway:latest services/api-gateway/
echo -e "${GREEN}✓ API Gateway built${NC}"

echo -e "${GREEN}✓ All images built successfully!${NC}"

# List built images
echo -e "\n${BLUE}Built images:${NC}"
docker images | grep -E "user-service|task-service|api-gateway" | head -3
