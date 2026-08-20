#!/bin/bash

# AWS ECR Testing Script
# This script tests building and pushing images to AWS ECR
# Prerequisites:
#   - AWS CLI configured with credentials
#   - Docker installed
#   - AWS account with appropriate IAM permissions

set -e

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${BLUE}╔════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  AWS ECR Testing Script                ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════╝${NC}"

# Configuration
AWS_REGION=${AWS_REGION:-us-east-1}
PROJECT_NAME="microservices"
SERVICES=("api-gateway" "user-service" "task-service")

# Step 1: Verify Prerequisites
echo -e "\n${YELLOW}Step 1: Verifying Prerequisites...${NC}"

# Check AWS CLI
if ! command -v aws &> /dev/null; then
    echo -e "${RED}✗ AWS CLI not found. Install with: pip install awscli${NC}"
    exit 1
fi
echo -e "${GREEN}✓ AWS CLI installed${NC}"

# Check Docker
if ! command -v docker &> /dev/null; then
    echo -e "${RED}✗ Docker not found${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Docker installed${NC}"

# Check AWS Credentials
echo -e "\n${YELLOW}Step 2: Checking AWS Credentials...${NC}"
if ! aws sts get-caller-identity &> /dev/null; then
    echo -e "${RED}✗ AWS credentials not configured${NC}"
    echo -e "Configure with: aws configure"
    exit 1
fi

AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
AWS_ACCOUNT_ARN=$(aws sts get-caller-identity --query Arn --output text)
echo -e "${GREEN}✓ AWS Account ID: ${AWS_ACCOUNT_ID}${NC}"
echo -e "${GREEN}✓ AWS ARN: ${AWS_ACCOUNT_ARN}${NC}"

# Step 3: Setup ECR
echo -e "\n${YELLOW}Step 3: Setting up ECR...${NC}"

ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
echo -e "${BLUE}ECR Registry: ${ECR_REGISTRY}${NC}"

# Login to ECR
echo -e "\n${YELLOW}Logging in to ECR...${NC}"
if aws ecr get-login-password --region ${AWS_REGION} | docker login --username AWS --password-stdin ${ECR_REGISTRY}; then
    echo -e "${GREEN}✓ Successfully logged in to ECR${NC}"
else
    echo -e "${RED}✗ Failed to login to ECR${NC}"
    echo -e "Make sure your IAM user has ECR permissions"
    exit 1
fi

# Create ECR repositories
echo -e "\n${YELLOW}Step 4: Creating/Verifying ECR Repositories...${NC}"

for SERVICE in "${SERVICES[@]}"; do
    echo -e "\n${BLUE}Processing ${SERVICE}...${NC}"
    
    if aws ecr describe-repositories --repository-names ${SERVICE} --region ${AWS_REGION} &> /dev/null; then
        echo -e "${GREEN}✓ Repository '${SERVICE}' exists${NC}"
    else
        echo -e "${YELLOW}Creating repository '${SERVICE}'...${NC}"
        if aws ecr create-repository \
            --repository-name ${SERVICE} \
            --region ${AWS_REGION} \
            --image-scanning-configuration scanOnPush=true \
            --image-tag-mutability MUTABLE; then
            echo -e "${GREEN}✓ Repository '${SERVICE}' created${NC}"
        else
            echo -e "${RED}✗ Failed to create repository ${NC}"
            exit 1
        fi
    fi
done

# Step 5: Build Images
echo -e "\n${YELLOW}Step 5: Building Docker Images...${NC}"

for SERVICE in "${SERVICES[@]}"; do
    echo -e "\n${BLUE}Building ${SERVICE}...${NC}"
    
    if docker build -t ${ECR_REGISTRY}/${SERVICE}:latest \
        -t ${ECR_REGISTRY}/${SERVICE}:$(date +%Y%m%d-%H%M%S) \
        services/${SERVICE}/; then
        echo -e "${GREEN}✓ ${SERVICE} built successfully${NC}"
    else
        echo -e "${RED}✗ Failed to build ${SERVICE}${NC}"
        exit 1
    fi
done

# Step 6: Push Images to ECR
echo -e "\n${YELLOW}Step 6: Pushing Images to ECR...${NC}"

for SERVICE in "${SERVICES[@]}"; do
    echo -e "\n${BLUE}Pushing ${SERVICE}...${NC}"
    
    if docker push ${ECR_REGISTRY}/${SERVICE}:latest; then
        echo -e "${GREEN}✓ ${SERVICE} pushed to ECR${NC}"
        # Get image digest
        IMAGE_DIGEST=$(docker inspect --format='{{index .RepoDigests 0}}' ${ECR_REGISTRY}/${SERVICE}:latest)
        echo -e "${BLUE}Image Digest: ${IMAGE_DIGEST}${NC}"
    else
        echo -e "${RED}✗ Failed to push ${SERVICE}${NC}"
        exit 1
    fi
done

# Step 7: Verify Images in ECR
echo -e "\n${YELLOW}Step 7: Verifying Images in ECR...${NC}"

for SERVICE in "${SERVICES[@]}"; do
    echo -e "\n${BLUE}${SERVICE}:${NC}"
    aws ecr describe-images \
        --repository-name ${SERVICE} \
        --region ${AWS_REGION} \
        --query 'imageDetails[*].[imageTags,imageSizeInBytes,imagePushedAt]' \
        --output table
done

# Step 8: Display Image URLs
echo -e "\n${YELLOW}Step 8: Image URLs for EKS Deployment...${NC}"
echo -e "\n${GREEN}Use these image URLs in your Kubernetes manifests:${NC}\n"

for SERVICE in "${SERVICES[@]}"; do
    echo -e "${BLUE}${SERVICE}:${NC}"
    echo "  ${ECR_REGISTRY}/${SERVICE}:latest"
done

# Step 9: Cost Estimation
echo -e "\n${YELLOW}Step 9: AWS ECR Cost Estimation${NC}"
echo -e "\nECR Pricing (us-east-1):"
echo -e "  - Storage: \$0.10 per GB/month"
echo -e "  - Data Transfer OUT: \$0.02 per GB (to EKS)"
echo -e "  - Data Transfer to Internet: \$0.09 per GB\n"

TOTAL_IMAGE_SIZE=0
for SERVICE in "${SERVICES[@]}"; do
    SIZE=$(aws ecr describe-images \
        --repository-name ${SERVICE} \
        --region ${AWS_REGION} \
        --query 'imageDetails[0].imageSizeInBytes' \
        --output text)
    if [ "$SIZE" != "None" ]; then
        SIZE_GB=$(echo "scale=2; $SIZE / 1024 / 1024 / 1024" | bc)
        echo -e "  ${SERVICE}: ${SIZE_GB} GB"
        TOTAL_IMAGE_SIZE=$(echo "$TOTAL_IMAGE_SIZE + $SIZE_GB" | bc)
    fi
done

echo -e "\n  Total Storage: ${TOTAL_IMAGE_SIZE} GB"
MONTHLY_COST=$(echo "scale=2; $TOTAL_IMAGE_SIZE * 0.10" | bc)
echo -e "  Estimated Monthly Cost (storage only): \$${MONTHLY_COST}"

# Summary
echo -e "\n${BLUE}╔════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  Testing Complete!                    ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════╝${NC}"

echo -e "\n${GREEN}✓ All images built and pushed to ECR${NC}"
echo -e "\n${YELLOW}Next Steps:${NC}"
echo -e "  1. Create/Update EKS Cluster"
echo -e "  2. Update k8s/deployments.yaml with ECR image URLs"
echo -e "  3. Deploy with: kubectl apply -f k8s/"
echo -e "  4. Monitor with: kubectl get pods -n microservices\n"
