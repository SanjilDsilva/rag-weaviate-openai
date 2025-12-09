# Hybrid RAG Backend - Refactored Architecture

## Overview

This RAG backend now supports **2×2×2 hybrid configuration** allowing dynamic selection of:

### 1. Vector Databases
- **Weaviate** (local Docker container)
- **AWS OpenSearch Serverless** (cloud)

### 2. Embedding Models
- **Local Ollama** (nomic-embed-text)
- **AWS Bedrock Titan Embeddings** (via API Gateway)

### 3. LLMs
- **Local Ollama** (tinyllama, phi3, llama3.2, etc.)
- **AWS Bedrock Llama 3** (via API Gateway)

## Architecture

```
app/
├── config.py                      # Pydantic settings with all env vars
├── main.py                        # FastAPI application
├── rag/
│   ├── embeddings_loader.py      # Routes to local or bedrock embeddings
│   ├── embeddings_local.py       # Ollama embeddings implementation
│   ├── embeddings_bedrock.py     # AWS Titan embeddings via API Gateway
│   ├── llm_loader.py             # Routes to local or bedrock LLM
│   ├── llm_local.py              # Ollama LLM implementation
│   ├── llm_bedrock.py            # AWS Bedrock LLM via API Gateway
│   ├── vector_store_loader.py    # Routes to weaviate or opensearch
│   ├── vector_store_weaviate.py  # Weaviate implementation
│   ├── vector_search_opensearch.py # OpenSearch implementation
│   ├── ingest.py                 # Document processing pipeline
│   └── query.py                  # RAG query pipeline
└── api/
    ├── routes_ingest.py          # POST /ingest endpoint
    └── routes_query.py           # POST /query endpoint
```

## Configuration

All settings in `.env` file (see `.env.template` for reference):

### Backend Selection
```bash
VECTOR_BACKEND=weaviate          # weaviate | opensearch
LLM_BACKEND=local                # local | bedrock
EMBEDDING_BACKEND=local          # local | bedrock
```

### Local Ollama
```bash
OLLAMA_URL=http://host.docker.internal:11434
OLLAMA_MODEL=tinyllama
OLLAMA_EMBED_MODEL=nomic-embed-text
```

### Local Weaviate
```bash
WEAVIATE_URL=http://weaviate:8080
WEAVIATE_GRPC_PORT=50051
```

### AWS OpenSearch
```bash
AWS_REGION=us-east-1
AWS_OPENSEARCH_COLLECTION_ID=your-collection-id
AWS_OPENSEARCH_INDEX_NAME=rag-index
VECTOR_DIMENSION=768
```

### AWS Bedrock API
```bash
AWS_API_URL=https://your-api-gateway-url/prod/llm
AWS_EMBEDDING_API_URL=https://your-api-gateway-url/prod/embeddings
AWS_ACCESS_KEY_ID=your-key
AWS_SECRET_ACCESS_KEY=your-secret
```

## API Endpoints

### POST /ingest
Upload and process documents with optional backend overrides:
```json
{
  "file": "<binary>",
  "vector_backend": "weaviate",      // optional
  "embedding_backend": "local"       // optional
}
```

### POST /query
Query with dynamic backend selection:
```json
{
  "question": "What is this document about?",
  "vector_backend": "weaviate",      // optional, defaults to config
  "llm_backend": "local",            // optional, defaults to config
  "embedding_backend": "local",      // optional, defaults to config
  "top_k": 5                         // optional, defaults to 5
}
```

Response:
```json
{
  "answer": "Generated answer...",
  "chunks": [
    {
      "text": "chunk text",
      "source": "filename.pdf",
      "distance": 0.234
    }
  ],
  "vector_backend": "weaviate",
  "llm_backend": "local",
  "embedding_backend": "local"
}
```

## Module Descriptions

### embeddings_loader.py
Routes embedding requests to appropriate backend based on config.

### embeddings_local.py
Uses Ollama `/api/embeddings` endpoint with nomic-embed-text model.
Returns 768-dimensional vectors.

### embeddings_bedrock.py
Calls API Gateway endpoint that triggers Lambda → Bedrock Titan Embeddings.
Expected API Gateway format:
```json
POST {AWS_EMBEDDING_API_URL}
{
  "text": "text to embed"
}
```

### llm_loader.py
Routes LLM generation requests to appropriate backend.

### llm_local.py
Uses Ollama `/api/generate` endpoint with configurable model.
Formats prompt with context and question.

### llm_bedrock.py
Calls API Gateway endpoint that triggers Lambda → Bedrock Llama 3.
Expected API Gateway format:
```json
POST {AWS_API_URL}
{
  "question": "user question",
  "context": "retrieved context"
}
```

### vector_store_loader.py
Provides unified interface for vector operations:
- `init_index(backend)` - Create/verify index exists
- `insert_chunk(text, source, vector, backend)` - Store chunk
- `search_chunks(vector, top_k, backend)` - Find similar chunks
- `clear_data(backend)` - Delete all data

### vector_store_weaviate.py
Full Weaviate implementation with retry logic, connection management, and CRUD operations.

### vector_search_opensearch.py
AWS OpenSearch Serverless implementation with kNN index creation and similarity search.

### ingest.py
Complete ingestion pipeline:
1. Extract text from PDF/DOCX/TXT
2. Chunk text with configurable size and overlap
3. Generate embeddings using selected backend
4. Store in selected vector database

### query.py
Complete RAG pipeline:
1. Embed query using selected embedding backend
2. Search vector database using selected vector backend
3. Build context from retrieved chunks
4. Generate answer using selected LLM backend

## Usage Examples

### Local-only (default)
```bash
VECTOR_BACKEND=weaviate
LLM_BACKEND=local
EMBEDDING_BACKEND=local
```

### Cloud-only
```bash
VECTOR_BACKEND=opensearch
LLM_BACKEND=bedrock
EMBEDDING_BACKEND=bedrock
```

### Hybrid (local embeddings, cloud vector DB and LLM)
```bash
VECTOR_BACKEND=opensearch
LLM_BACKEND=bedrock
EMBEDDING_BACKEND=local
```

### Per-request override
Even with local defaults, you can query with cloud backends:
```bash
curl -X POST http://localhost:8000/query \
  -H "Content-Type: application/json" \
  -d '{
    "question": "What is the document about?",
    "vector_backend": "opensearch",
    "llm_backend": "bedrock",
    "embedding_backend": "bedrock"
  }'
```

## AWS Integration

### Lambda Functions Required

#### 1. Embedding Lambda
Receives text, calls Bedrock Titan Embeddings, returns vector:
```python
import boto3
import json

bedrock = boto3.client('bedrock-runtime')

def lambda_handler(event, context):
    body = json.loads(event['body'])
    text = body['text']
    
    response = bedrock.invoke_model(
        modelId='amazon.titan-embed-text-v1',
        body=json.dumps({"inputText": text})
    )
    
    result = json.loads(response['body'].read())
    return {
        'statusCode': 200,
        'body': json.dumps({'embedding': result['embedding']})
    }
```

#### 2. LLM Lambda
Receives question and context, calls Bedrock Llama 3, returns answer:
```python
import boto3
import json

bedrock = boto3.client('bedrock-runtime')

def lambda_handler(event, context):
    body = json.loads(event['body'])
    question = body['question']
    context = body['context']
    
    prompt = f"Context:\n{context}\n\nQuestion: {question}\n\nAnswer:"
    
    response = bedrock.invoke_model(
        modelId='meta.llama3-70b-instruct-v1:0',
        body=json.dumps({
            "prompt": prompt,
            "max_gen_len": 512,
            "temperature": 0.7
        })
    )
    
    result = json.loads(response['body'].read())
    return {
        'statusCode': 200,
        'body': json.dumps({'answer': result['generation']})
    }
```

## Startup

1. Copy `.env.template` to `.env` and configure
2. Start services:
   ```bash
   docker-compose up -d
   ```
3. Access API docs: http://localhost:8000/docs
4. Upload document via `/ingest`
5. Query via `/query`

## Testing

Test each backend individually:
```python
# Test local embeddings
from app.rag.embeddings_local import embed_text
vector = embed_text("test")

# Test Bedrock embeddings
from app.rag.embeddings_bedrock import embed_text
vector = embed_text("test")

# Test local LLM
from app.rag.llm_local import generate_answer
answer = generate_answer("question", "context")

# Test Bedrock LLM
from app.rag.llm_bedrock import generate_answer
answer = generate_answer("question", "context")
```

## Troubleshooting

### Memory Issues with Ollama
- Use smaller models (tinyllama vs llama3)
- Close other applications
- Restart Docker Desktop

### AWS Permissions
Ensure IAM role/user has:
- `bedrock:InvokeModel`
- `aoss:APIAccessAll` (OpenSearch)

### Connection Errors
- Local: Check Docker network (use `host.docker.internal` for host services)
- Cloud: Verify API Gateway URLs and AWS credentials

## Migration from Old Structure

Old code had mixed concerns. New structure:
- ✅ Clean separation of backends
- ✅ Loader pattern for dynamic routing
- ✅ No duplicate code
- ✅ Easy to add new backends
- ✅ Config-driven with runtime overrides
