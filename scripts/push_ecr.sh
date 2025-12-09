#!/bin/bash
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# Push Docker Image to AWS ECR
# 
# This script builds the Docker image and pushes it to Amazon Elastic Container Registry
# 
# Prerequisites:
#   - AWS CLI installed and configured
#   - Docker installed and running
#   - ECR repository created
#   - IAM permissions: ecr:GetAuthorizationToken, ecr:BatchCheckLayerAvailability,
#     ecr:InitiateLayerUpload, ecr:UploadLayerPart, ecr:CompleteLayerUpload, ecr:PutImage
# 
# Usage:
#   ./push_ecr.sh <AWS_ACCOUNT_ID> <AWS_REGION> <REPOSITORY_NAME>
#   
# Example:
#   ./push_ecr.sh 123456789012 us-east-1 rag-backend
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

set -euo pipefail  # Exit on error, undefined vars, pipe failures

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# Configuration
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

# Parse arguments or use defaults
AWS_ACCOUNT_ID="${1:-123456789012}"
AWS_REGION="${2:-us-east-1}"
REPOSITORY_NAME="${3:-rag-backend}"

# Construct ECR registry URL
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
IMAGE_NAME="${ECR_REGISTRY}/${REPOSITORY_NAME}"

# Get Git commit hash for tagging (or use 'latest')
if command -v git &> /dev/null && git rev-parse --git-dir > /dev/null 2>&1; then
    GIT_COMMIT=$(git rev-parse --short HEAD)
else
    GIT_COMMIT="latest"
fi

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# Functions
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_prerequisites() {
    log_info "Checking prerequisites..."
    
    # Check AWS CLI
    if ! command -v aws &> /dev/null; then
        log_error "AWS CLI not found. Install from: https://aws.amazon.com/cli/"
        exit 1
    fi
    
    # Check Docker
    if ! command -v docker &> /dev/null; then
        log_error "Docker not found. Install from: https://docker.com/"
        exit 1
    fi
    
    # Check Docker daemon
    if ! docker info &> /dev/null; then
        log_error "Docker daemon not running. Start Docker and try again."
        exit 1
    fi
    
    log_info "✓ Prerequisites met"
}

create_ecr_repository() {
    log_info "Checking if ECR repository exists..."
    
    if aws ecr describe-repositories --repository-names "${REPOSITORY_NAME}" --region "${AWS_REGION}" &> /dev/null; then
        log_info "✓ ECR repository '${REPOSITORY_NAME}' exists"
    else
        log_warn "ECR repository '${REPOSITORY_NAME}' not found. Creating..."
        
        aws ecr create-repository \
            --repository-name "${REPOSITORY_NAME}" \
            --region "${AWS_REGION}" \
            --image-scanning-configuration scanOnPush=true \
            --encryption-configuration encryptionType=AES256
        
        log_info "✓ ECR repository created"
    fi
}

login_to_ecr() {
    log_info "Logging in to Amazon ECR..."
    
    aws ecr get-login-password --region "${AWS_REGION}" | \
        docker login --username AWS --password-stdin "${ECR_REGISTRY}"
    
    log_info "✓ Logged in to ECR"
}

build_docker_image() {
    log_info "Building Docker image..."
    
    # Change to backend directory
    cd "$(dirname "$0")/../backend" || exit 1
    
    # Build image with both commit tag and latest
    docker build \
        -t "${IMAGE_NAME}:${GIT_COMMIT}" \
        -t "${IMAGE_NAME}:latest" \
        -f Dockerfile \
        .
    
    log_info "✓ Docker image built"
}

push_to_ecr() {
    log_info "Pushing image to ECR..."
    
    # Push both tags
    docker push "${IMAGE_NAME}:${GIT_COMMIT}"
    docker push "${IMAGE_NAME}:latest"
    
    log_info "✓ Image pushed to ECR"
}

display_summary() {
    echo ""
    log_info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    log_info "Image pushed successfully!"
    log_info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    echo "Repository:  ${REPOSITORY_NAME}"
    echo "Registry:    ${ECR_REGISTRY}"
    echo "Tags:        ${GIT_COMMIT}, latest"
    echo ""
    echo "Full URIs:"
    echo "  - ${IMAGE_NAME}:${GIT_COMMIT}"
    echo "  - ${IMAGE_NAME}:latest"
    echo ""
    log_info "Next steps:"
    echo "  1. Update k8s/deployment.yaml with the image URI"
    echo "  2. Deploy to EKS: ./scripts/deploy_eks.sh"
    echo ""
}

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# Main Execution
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

main() {
    log_info "Starting ECR push process..."
    echo ""
    
    check_prerequisites
    create_ecr_repository
    login_to_ecr
    build_docker_image
    push_to_ecr
    display_summary
}

# Run main function
main
