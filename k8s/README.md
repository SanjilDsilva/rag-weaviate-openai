# Kubernetes Manifests for RAG Backend

This directory contains Kubernetes manifests for deploying the RAG backend to AWS EKS.

## Files

- **`namespace.yaml`** - Namespace for isolating resources (if needed)
- **`configmap.yaml`** - Non-sensitive configuration (backend selection, endpoints, settings)
- **`secrets.yaml.example`** - Template for sensitive credentials (AWS keys, API keys)
- **`serviceaccount.yaml`** - Service account with IAM role annotation for IRSA
- **`deployment.yaml`** - Pod template with resource limits, health checks, and security settings
- **`service.yaml`** - ClusterIP service exposing backend on port 8000
- **`hpa.yaml`** - Horizontal Pod Autoscaler for automatic scaling based on CPU/memory
- **`ingress.yaml`** - AWS ALB ingress for external HTTPS access with ACM certificate

## Prerequisites

1. **EKS Cluster** with:
   - Kubernetes 1.28+
   - AWS Load Balancer Controller installed
   - Metrics Server installed (for HPA)
   - IAM OIDC provider associated

2. **AWS Resources**:
   - ECR repository for container images
   - ACM certificate for your domain
   - IAM role for service account (IRSA)
   - OpenSearch Serverless collection (if using OpenSearch)

3. **Local Tools**:
   - `kubectl` configured for your cluster
   - `aws` CLI configured with credentials
   - `eksctl` (recommended for IRSA setup)

## Quick Start

### 1. Create Secrets

```bash
# Copy secrets template and fill in real values
cp secrets.yaml.example secrets.yaml

# Encode credentials to base64
echo -n "your-actual-key" | base64

# Edit secrets.yaml with encoded values
# Then apply (DO NOT commit this file!)
kubectl apply -f secrets.yaml
```

### 2. Update ConfigMap

Edit `configmap.yaml` and replace placeholders:
- `<AWS_ACCOUNT_ID>` - Your AWS account ID
- `<AWS_REGION>` - Your AWS region (e.g., us-east-1)
- `your-collection-id` - Your OpenSearch collection ID
- `your-api-gateway-id` - Your API Gateway ID (if using Bedrock via API Gateway)

### 3. Update Deployment

Edit `deployment.yaml` and replace:
- `<AWS_ACCOUNT_ID>` - Your AWS account ID
- `<AWS_REGION>` - Your AWS region
- Container image URI with your ECR repository

### 4. Update ServiceAccount

Edit `serviceaccount.yaml` and replace:
- `<AWS_ACCOUNT_ID>` - Your AWS account ID
- IAM role ARN with your IRSA role

### 5. Update Ingress

Edit `ingress.yaml` and replace:
- `rag-api.example.com` - Your domain name
- `<AWS_REGION>` - Your AWS region
- `<AWS_ACCOUNT_ID>` - Your AWS account ID
- `<CERTIFICATE_ID>` - Your ACM certificate ID

### 6. Deploy to EKS

```bash
# Apply all manifests
kubectl apply -f namespace.yaml          # Optional
kubectl apply -f configmap.yaml
kubectl apply -f secrets.yaml
kubectl apply -f serviceaccount.yaml
kubectl apply -f deployment.yaml
kubectl apply -f service.yaml
kubectl apply -f hpa.yaml
kubectl apply -f ingress.yaml

# Or apply all at once
kubectl apply -f .

# Check deployment status
kubectl rollout status deployment/rag-backend
kubectl get pods -l app=rag-backend
kubectl get service rag-backend-service
kubectl get ingress rag-backend-ingress
```

## Configuration

### Backend Selection

The system supports hybrid configuration through `configmap.yaml`:

**Vector Backend Options:**
- `weaviate` - Weaviate Cloud or self-hosted
- `opensearch` - AWS OpenSearch Serverless

**LLM Backend Options:**
- `ollama` - Local Ollama (not recommended for production EKS)
- `bedrock` - AWS Bedrock (recommended for production)

### IAM Roles for Service Accounts (IRSA)

IRSA allows pods to assume IAM roles without embedding credentials:

```bash
# 1. Associate OIDC provider with cluster
eksctl utils associate-iam-oidc-provider \
  --cluster=my-cluster \
  --approve

# 2. Create IAM service account with policies
eksctl create iamserviceaccount \
  --name=rag-backend-sa \
  --namespace=default \
  --cluster=my-cluster \
  --attach-policy-arn=arn:aws:iam::aws:policy/AmazonBedrockFullAccess \
  --attach-policy-arn=arn:aws:iam::aws:policy/AmazonOpenSearchServiceFullAccess \
  --approve

# 3. Get the role ARN and update serviceaccount.yaml
kubectl describe serviceaccount rag-backend-sa
```

### Autoscaling

HPA automatically scales replicas (2-10) based on:
- **CPU threshold**: 70%
- **Memory threshold**: 80%

View autoscaling status:
```bash
kubectl get hpa rag-backend-hpa
kubectl describe hpa rag-backend-hpa
```

### External Access

The Ingress creates an AWS ALB with:
- HTTPS termination (ACM certificate)
- HTTP to HTTPS redirect
- Health checks on `/`
- Session stickiness enabled

Get ALB DNS name:
```bash
kubectl get ingress rag-backend-ingress
# Create Route53 CNAME: rag-api.example.com -> ALB DNS
```

## Monitoring

### View Logs

```bash
# All pods
kubectl logs -l app=rag-backend --tail=100 -f

# Specific pod
kubectl logs rag-backend-xxxxx-yyyyy --tail=100 -f
```

### Check Health

```bash
# Pod status
kubectl get pods -l app=rag-backend

# Pod events
kubectl describe pod rag-backend-xxxxx-yyyyy

# Service endpoints
kubectl get endpoints rag-backend-service

# Ingress status
kubectl describe ingress rag-backend-ingress
```

### Resource Usage

```bash
# Current usage
kubectl top pods -l app=rag-backend

# HPA status
kubectl get hpa rag-backend-hpa
```

## Troubleshooting

### Pods Not Starting

```bash
# Check pod events
kubectl describe pod rag-backend-xxxxx-yyyyy

# Check logs
kubectl logs rag-backend-xxxxx-yyyyy

# Common issues:
# - Image pull errors (check ECR permissions)
# - ConfigMap/Secret not found (check names match)
# - Health check failures (check prestart.sh validation)
```

### No External Access

```bash
# Check ingress
kubectl describe ingress rag-backend-ingress

# Check ALB controller logs
kubectl logs -n kube-system deployment/aws-load-balancer-controller

# Common issues:
# - ALB controller not installed
# - ACM certificate ARN incorrect
# - Security groups blocking traffic
# - Subnets not tagged for ALB
```

### HPA Not Scaling

```bash
# Check metrics server
kubectl get deployment metrics-server -n kube-system

# Check HPA status
kubectl describe hpa rag-backend-hpa

# Common issues:
# - Metrics server not installed
# - Resource requests not defined
# - Metrics not available yet (wait 2-3 minutes)
```

## Security Best Practices

1. **Never commit `secrets.yaml`** - Add to `.gitignore`
2. **Use IRSA** instead of embedding AWS credentials
3. **Enable Pod Security Standards** in namespace
4. **Use Network Policies** to restrict traffic
5. **Enable ALB access logs** for audit trail
6. **Rotate secrets regularly** via AWS Secrets Manager
7. **Scan container images** for vulnerabilities
8. **Use private ECR repositories** with image scanning

## Production Checklist

- [ ] IRSA configured for AWS service access
- [ ] Secrets created and applied (not committed!)
- [ ] ConfigMap updated with actual endpoints
- [ ] Deployment image URI points to ECR
- [ ] Resource limits tuned for workload
- [ ] HPA thresholds adjusted for traffic patterns
- [ ] Ingress domain and certificate configured
- [ ] Monitoring and alerting set up (CloudWatch, Prometheus)
- [ ] Backup strategy for persistent data
- [ ] Disaster recovery plan documented
- [ ] Load testing completed
- [ ] Security scan passed

## References

- [AWS Load Balancer Controller](https://kubernetes-sigs.github.io/aws-load-balancer-controller/)
- [EKS Best Practices](https://aws.github.io/aws-eks-best-practices/)
- [IAM Roles for Service Accounts](https://docs.aws.amazon.com/eks/latest/userguide/iam-roles-for-service-accounts.html)
- [Horizontal Pod Autoscaler](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale/)
