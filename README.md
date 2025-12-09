# 🚀 Hybrid RAG System

A production-ready **Retrieval-Augmented Generation (RAG)** system with flexible backend switching between local and cloud infrastructure. Built for real-world applications with Kubernetes deployment, CI/CD pipelines, and comprehensive documentation.

[![Python](https://img.shields.io/badge/Python-3.11-blue.svg)](https://www.python.org/)
[![FastAPI](https://img.shields.io/badge/FastAPI-0.109-green.svg)](https://fastapi.tiangolo.com/)
[![Docker](https://img.shields.io/badge/Docker-Ready-blue.svg)](https://www.docker.com/)
[![Kubernetes](https://img.shields.io/badge/Kubernetes-Ready-blue.svg)](https://kubernetes.io/)
[![AWS](https://img.shields.io/badge/AWS-Integrated-orange.svg)](https://aws.amazon.com/)

---

## ✨ Features

### Core Capabilities
- 📄 **Document Ingestion**: PDF, DOCX, TXT support with intelligent chunking
- 🔍 **Semantic Search**: Vector-based retrieval with configurable top-k
- 🤖 **Answer Generation**: Context-aware responses using state-of-the-art LLMs
- 🔄 **Hybrid Architecture**: Seamlessly switch between local and cloud backends
- 📊 **RESTful API**: FastAPI with automatic OpenAPI/Swagger documentation
- ☸️ **Production Ready**: Docker, Kubernetes, CI/CD, autoscaling

### Backend Flexibility

| Component | Local (Dev) | Cloud (Production) |
|-----------|-------------|-------------------|
| **Vector DB** | Weaviate | AWS OpenSearch Serverless |
| **LLM** | Ollama (Llama 3.1, TinyLlama) | AWS Bedrock (Meta Llama) |
| **Embeddings** | Ollama (nomic-embed-text) | AWS Bedrock Titan (1536-dim) |

---

## 🏗️ Architecture

```
┌──────────────────────────────────────────────────────────┐
│                    Frontend / Client                      │
│              (React, HTML, Mobile, AWS Lex)               │
└────────────────────────┬─────────────────────────────────┘
                         │ HTTP/HTTPS
                         ▼
┌──────────────────────────────────────────────────────────┐
│                  FastAPI Backend (Python 3.11)            │
│  ┌────────────┐  ┌────────────┐  ┌─────────────┐        │
│  │  Ingest    │  │   Query    │  │  Health/    │        │
│  │  Endpoint  │  │  Endpoint  │  │  Stats      │        │
│  └─────┬──────┘  └─────┬──────┘  └─────────────┘        │
│        │                │                                  │
│        ▼                ▼                                  │
│  ┌─────────────────────────────────────────┐             │
│  │         Services Layer                   │             │
│  │  • Ingest  • Query  • Embeddings        │             │
│  │  • Vector Store  • LLM Loader           │             │
│  └─────────────────────────────────────────┘             │
└──────────┬────────────────────┬──────────────────────────┘
           │                    │
     ┌─────▼──────┐      ┌─────▼─────────┐
     │  Vector DB  │      │  LLM Service  │
     │             │      │               │
     │  Weaviate   │      │  Ollama      │
     │  OpenSearch │      │  Bedrock     │
     └────────────┘      └───────────────┘
```

### Data Flow

**Ingestion:** Upload → Extract Text → Chunk → Embed → Store
**Query:** Question → Embed → Search Vectors → Retrieve Context → Generate Answer

---

## 🛠️ Tech Stack

- **Backend**: FastAPI, Python 3.11, Pydantic
- **Vector DBs**: Weaviate 1.28.4, AWS OpenSearch Serverless
- **LLMs**: Ollama (local), AWS Bedrock (cloud)
- **Embeddings**: nomic-embed-text, AWS Titan
- **Infrastructure**: Docker, Kubernetes (EKS), AWS ECR
- **CI/CD**: GitHub Actions
- **Document Processing**: PyPDF2, python-docx

---

## 📂 Project Structure

```
rag-weaviate-openai/
├── backend/
│   ├── app/
│   │   ├── core/              # Config & models
│   │   ├── services/          # Business logic
│   │   ├── routes/            # API endpoints
│   │   └── main.py
│   ├── Dockerfile
│   └── requirements.txt
├── frontend/                  # Web UI
├── k8s/                       # Kubernetes manifests
├── lambda/                    # AWS Lambda functions
├── scripts/                   # Deployment scripts
├── .github/workflows/         # CI/CD
├── docker-compose.yml
└── .env.template
```

---

## 🚀 Quick Start

### Local Development

**Prerequisites:** Docker, Python 3.11+, Git

```bash
# Clone repository
git clone https://github.com/yourusername/rag-weaviate-openai.git
cd rag-weaviate-openai

# Configure environment
cp .env.template .env
# Edit .env: set VECTOR_BACKEND=weaviate, LLM_BACKEND=local

# Start services
./scripts/local_up.sh  # Linux/Mac
# OR
.\scripts\local_up.ps1  # Windows
# OR
docker-compose up -d

# Verify
curl http://localhost:8000/health
open http://localhost:8000/docs
```

**Test It:**
```bash
# Upload document
curl -X POST "http://localhost:8000/ingest" \
  -F "file=@sample.pdf"

# Query
curl -X POST "http://localhost:8000/query" \
  -H "Content-Type: application/json" \
  -d '{"question": "What is this document about?"}'
```

---

### Cloud Deployment (AWS EKS)

**Prerequisites:** AWS account, kubectl, AWS CLI, EKS cluster

```bash
# 1. Create ECR repository
aws ecr create-repository --repository-name rag-backend --region us-east-1

# 2. Build and push Docker image
./scripts/push_ecr.sh

# 3. Configure secrets
cp k8s/secret-template.yaml k8s/secret.yaml
# Edit with your AWS credentials (or use IAM roles)

# 4. Deploy to EKS
kubectl apply -f k8s/

# 5. Verify
kubectl get pods -n rag
kubectl get svc -n rag
```

**Get LoadBalancer URL:**
```bash
kubectl get svc rag-backend -n rag -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'
```

---

## ⚙️ Configuration

All configuration via `.env` file:

### Backend Selection
```bash
VECTOR_BACKEND=weaviate     # weaviate | opensearch
LLM_BACKEND=local           # local | bedrock
EMBEDDING_BACKEND=local     # local | bedrock
```

### Local (Development)
```bash
OLLAMA_URL=http://host.docker.internal:11434
OLLAMA_MODEL=tinyllama
WEAVIATE_URL=http://weaviate:8080
```

### Cloud (Production)
```bash
AWS_REGION=us-east-1
AWS_OPENSEARCH_COLLECTION_ID=your-collection-id
AWS_OPENSEARCH_INDEX_NAME=rag-index
AWS_API_URL=https://your-api-gateway/prod/rag
BEDROCK_EMBED_MODEL=amazon.titan-embed-text-v1
VECTOR_DIMENSION=1536
```

### Document Processing
```bash
CHUNK_SIZE=500
CHUNK_OVERLAP=50
MAX_UPLOAD_SIZE_MB=10
```

---

## 📚 API Documentation

### Interactive Docs
- **Swagger UI**: `http://localhost:8000/docs`
- **ReDoc**: `http://localhost:8000/redoc`

### Key Endpoints

#### `POST /ingest`
Upload and process documents.

**Request:**
```bash
curl -X POST "http://localhost:8000/ingest" \
  -F "file=@document.pdf"
```

**Response:**
```json
{
  "status": "success",
  "filename": "document.pdf",
  "chunks_stored": 16
}
```

#### `POST /query`
Ask questions about ingested documents.

**Request:**
```bash
curl -X POST "http://localhost:8000/query" \
  -H "Content-Type: application/json" \
  -d '{
    "question": "What are the main findings?",
    "top_k": 5
  }'
```

**Response:**
```json
{
  "answer": "The main findings include...",
  "chunks": [...],
  "backend_info": {
    "llm": "local",
    "vector_db": "weaviate"
  }
}
```

#### Other Endpoints
- `GET /health` - Health check
- `GET /stats` - Document statistics
- `DELETE /clear-data` - Clear all data
- `POST /recreate-index` - Recreate OpenSearch index

---

## 🧪 Testing

```bash
# Health check
curl http://localhost:8000/health

# Upload test
curl -X POST "http://localhost:8000/ingest" -F "file=@test.pdf"

# Query test
curl -X POST "http://localhost:8000/query" \
  -H "Content-Type: application/json" \
  -d '{"question": "test question"}'

# Load test (Apache Bench)
ab -n 100 -c 10 http://localhost:8000/health
```

---

## 🔄 CI/CD

GitHub Actions pipeline (`.github/workflows/ci-cd.yaml`):
1. Build Docker image on push to `main`
2. Run health checks
3. Push to AWS ECR
4. Deploy to EKS

**Manual deployment:**
```bash
# Build
docker build -t rag-backend:latest ./backend

# Push to ECR
./scripts/push_ecr.sh

# Update K8s
kubectl set image deployment/rag-backend \
  rag-backend=<ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/rag-backend:latest \
  -n rag
```

---

## 📊 Monitoring

```bash
# Pod status
kubectl get pods -n rag -w

# Logs
kubectl logs -f deployment/rag-backend -n rag

# Resource usage
kubectl top pods -n rag

# Health endpoint
curl http://<load-balancer-url>/health
```

---

## 🐛 Troubleshooting

### Common Issues

**Docker not starting:**
```bash
docker info  # Check Docker daemon
docker-compose down -v && docker-compose up -d
```

**Weaviate connection error:**
```bash
curl http://localhost:8080/v1/.well-known/ready
docker logs weaviate
```

**Ollama not responding:**
```bash
ollama serve
ollama pull tinyllama nomic-embed-text
```

**EKS pod failures:**
```bash
kubectl describe pod <pod-name> -n rag
kubectl logs <pod-name> -n rag
```

**OpenSearch 403 errors:**
- Check IAM role permissions
- Verify data access policy includes your IAM principal
- Ensure pods use correct service account

---

## 🤝 Contributing

Contributions welcome! Please:
1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

---

## 📄 License

MIT License - see [LICENSE](LICENSE) file for details.

---

## 🗺️ Roadmap

See [TODO.md](TODO.md) for planned features.

### Upcoming
- [ ] Advanced web UI with chat history
- [ ] Multi-user authentication
- [ ] Document versioning
- [ ] Streaming responses
- [ ] More LLM providers (OpenAI, Anthropic)
- [ ] Advanced search filters
- [ ] Caching layer (Redis)
- [ ] Observability (Prometheus, Grafana)

---

## 📧 Contact

- **Issues**: [GitHub Issues](https://github.com/yourusername/rag-weaviate-openai/issues)
- **Email**: your.email@example.com
- **LinkedIn**: [Your Profile](https://linkedin.com/in/yourprofile)

---

**Built with ❤️ for production RAG applications**
