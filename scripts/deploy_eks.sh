#!/bin/bash
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# Deploy to AWS EKS
# 
# This script applies Kubernetes manifests to an EKS cluster and monitors deployment
# 
# Prerequisites:
#   - AWS CLI installed and configured
#   - kubectl installed
#   - eksctl installed (optional, for IRSA setup)
#   - EKS cluster created and kubeconfig updated
#   - IAM permissions: eks:DescribeCluster, eks:UpdateClusterConfig
# 
# Usage:
#   ./deploy_eks.sh <CLUSTER_NAME> <AWS_REGION>
#   
# Example:
#   ./deploy_eks.sh rag-cluster us-east-1
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

set -euo pipefail  # Exit on error, undefined vars, pipe failures

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# Configuration
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

# Parse arguments or use defaults
CLUSTER_NAME="${1:-rag-cluster}"
AWS_REGION="${2:-us-east-1}"

# Path to k8s manifests
K8S_DIR="$(dirname "$0")/../k8s"

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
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

log_step() {
    echo ""
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

check_prerequisites() {
    log_step "Step 1: Checking Prerequisites"
    
    # Check AWS CLI
    if ! command -v aws &> /dev/null; then
        log_error "AWS CLI not found. Install from: https://aws.amazon.com/cli/"
        exit 1
    fi
    log_info "✓ AWS CLI installed"
    
    # Check kubectl
    if ! command -v kubectl &> /dev/null; then
        log_error "kubectl not found. Install from: https://kubernetes.io/docs/tasks/tools/"
        exit 1
    fi
    log_info "✓ kubectl installed"
    
    # Check if k8s directory exists
    if [ ! -d "${K8S_DIR}" ]; then
        log_error "k8s directory not found at ${K8S_DIR}"
        exit 1
    fi
    log_info "✓ k8s manifests found"
}

update_kubeconfig() {
    log_step "Step 2: Updating kubeconfig"
    
    log_info "Fetching kubeconfig for cluster '${CLUSTER_NAME}'..."
    
    aws eks update-kubeconfig \
        --name "${CLUSTER_NAME}" \
        --region "${AWS_REGION}"
    
    log_info "✓ kubeconfig updated"
}

verify_cluster_access() {
    log_step "Step 3: Verifying Cluster Access"
    
    log_info "Testing cluster connectivity..."
    
    if ! kubectl cluster-info &> /dev/null; then
        log_error "Cannot connect to cluster. Check kubeconfig and AWS credentials."
        exit 1
    fi
    
    log_info "✓ Cluster connected"
    
    # Show cluster info
    echo ""
    kubectl cluster-info
    echo ""
    
    log_info "Nodes:"
    kubectl get nodes -o wide
}

apply_configmap() {
    log_step "Step 4: Applying ConfigMap"
    
    log_info "Applying configmap.yaml..."
    kubectl apply -f "${K8S_DIR}/configmap.yaml"
    
    log_info "✓ ConfigMap applied"
}

check_secrets() {
    log_step "Step 5: Checking Secrets"
    
    if kubectl get secret rag-backend-secrets &> /dev/null; then
        log_info "✓ Secrets already exist"
    else
        log_warn "Secrets not found!"
        log_warn "Create secrets manually:"
        echo ""
        echo "  1. Copy secrets template:"
        echo "     cp ${K8S_DIR}/secrets.yaml.example ${K8S_DIR}/secrets.yaml"
        echo ""
        echo "  2. Edit with base64-encoded values:"
        echo "     echo -n 'your-key' | base64"
        echo ""
        echo "  3. Apply:"
        echo "     kubectl apply -f ${K8S_DIR}/secrets.yaml"
        echo ""
        
        read -p "Continue without secrets? (y/N) " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            log_error "Deployment aborted. Create secrets and try again."
            exit 1
        fi
    fi
}

apply_serviceaccount() {
    log_step "Step 6: Applying ServiceAccount"
    
    log_info "Applying serviceaccount.yaml..."
    kubectl apply -f "${K8S_DIR}/serviceaccount.yaml"
    
    log_info "✓ ServiceAccount applied"
    
    log_warn "Ensure IRSA is configured:"
    echo "  eksctl create iamserviceaccount \\"
    echo "    --name=rag-backend-sa \\"
    echo "    --namespace=default \\"
    echo "    --cluster=${CLUSTER_NAME} \\"
    echo "    --attach-policy-arn=arn:aws:iam::aws:policy/AmazonBedrockFullAccess \\"
    echo "    --attach-policy-arn=arn:aws:iam::aws:policy/AmazonOpenSearchServiceFullAccess \\"
    echo "    --approve"
}

apply_deployment() {
    log_step "Step 7: Applying Deployment"
    
    log_info "Applying deployment.yaml..."
    kubectl apply -f "${K8S_DIR}/deployment.yaml"
    
    log_info "✓ Deployment applied"
}

apply_service() {
    log_step "Step 8: Applying Service"
    
    log_info "Applying service.yaml..."
    kubectl apply -f "${K8S_DIR}/service.yaml"
    
    log_info "✓ Service applied"
}

apply_hpa() {
    log_step "Step 9: Applying HPA"
    
    # Check if Metrics Server is installed
    if kubectl get deployment metrics-server -n kube-system &> /dev/null; then
        log_info "✓ Metrics Server found"
    else
        log_warn "Metrics Server not installed. HPA won't work without it."
        log_warn "Install with:"
        echo "  kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml"
    fi
    
    log_info "Applying hpa.yaml..."
    kubectl apply -f "${K8S_DIR}/hpa.yaml"
    
    log_info "✓ HPA applied"
}

apply_ingress() {
    log_step "Step 10: Applying Ingress"
    
    # Check if ALB controller is installed
    if kubectl get deployment aws-load-balancer-controller -n kube-system &> /dev/null; then
        log_info "✓ AWS Load Balancer Controller found"
    else
        log_warn "AWS Load Balancer Controller not installed. Ingress won't work without it."
        log_warn "Install from: https://kubernetes-sigs.github.io/aws-load-balancer-controller/"
    fi
    
    log_info "Applying ingress.yaml..."
    kubectl apply -f "${K8S_DIR}/ingress.yaml"
    
    log_info "✓ Ingress applied"
}

wait_for_rollout() {
    log_step "Step 11: Waiting for Rollout"
    
    log_info "Waiting for deployment to complete (timeout: 5 minutes)..."
    
    if kubectl rollout status deployment/rag-backend --timeout=5m; then
        log_info "✓ Deployment completed successfully"
    else
        log_error "Deployment failed or timed out"
        log_error "Check logs: kubectl logs -l app=rag-backend --tail=100"
        exit 1
    fi
}

verify_deployment() {
    log_step "Step 12: Verifying Deployment"
    
    echo ""
    log_info "Deployment Status:"
    kubectl get deployment rag-backend
    
    echo ""
    log_info "Pods:"
    kubectl get pods -l app=rag-backend -o wide
    
    echo ""
    log_info "Service:"
    kubectl get service rag-backend-service
    
    echo ""
    log_info "HPA:"
    kubectl get hpa rag-backend-hpa
    
    echo ""
    log_info "Ingress:"
    kubectl get ingress rag-backend-ingress
}

get_access_url() {
    log_step "Step 13: Getting Access URL"
    
    # Get ALB DNS name
    ALB_DNS=$(kubectl get ingress rag-backend-ingress -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || echo "")
    
    if [ -n "${ALB_DNS}" ]; then
        log_info "✓ ALB provisioned"
        echo ""
        echo "ALB DNS: ${ALB_DNS}"
        echo ""
        log_info "Configure Route53 CNAME:"
        echo "  rag-api.example.com -> ${ALB_DNS}"
    else
        log_warn "ALB not provisioned yet. Check back in a few minutes:"
        echo "  kubectl get ingress rag-backend-ingress"
    fi
}

display_summary() {
    echo ""
    log_step "Deployment Summary"
    
    log_info "✅ Deployment complete!"
    echo ""
    echo "Resources created:"
    echo "  ✓ ConfigMap: rag-backend-config"
    echo "  ✓ ServiceAccount: rag-backend-sa"
    echo "  ✓ Deployment: rag-backend (2 replicas)"
    echo "  ✓ Service: rag-backend-service (ClusterIP)"
    echo "  ✓ HPA: rag-backend-hpa (2-10 replicas)"
    echo "  ✓ Ingress: rag-backend-ingress (ALB)"
    echo ""
    log_info "Useful commands:"
    echo "  View logs:      kubectl logs -l app=rag-backend --tail=100 -f"
    echo "  Get pods:       kubectl get pods -l app=rag-backend"
    echo "  Describe pod:   kubectl describe pod <pod-name>"
    echo "  Check HPA:      kubectl get hpa rag-backend-hpa"
    echo "  Get events:     kubectl get events --sort-by='.lastTimestamp'"
    echo "  Port-forward:   kubectl port-forward svc/rag-backend-service 8000:8000"
    echo ""
}

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# Main Execution
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

main() {
    log_info "Starting EKS deployment..."
    
    check_prerequisites
    update_kubeconfig
    verify_cluster_access
    apply_configmap
    check_secrets
    apply_serviceaccount
    apply_deployment
    apply_service
    apply_hpa
    apply_ingress
    wait_for_rollout
    verify_deployment
    get_access_url
    display_summary
}

# Run main function
main
