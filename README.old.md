# RAG Application with Weaviate and OpenAI

A Retrieval-Augmented Generation (RAG) system using Weaviate as the vector database and OpenAI for embeddings and language generation.

## Project Structure

```
rag-weaviate-openai/
├── backend/              # FastAPI backend
│   ├── app/
│   │   ├── main.py      # FastAPI application
│   │   ├── config.py    # Configuration settings
│   │   ├── models/      # LLM and embedding models
│   │   ├── rag/         # RAG components
│   │   └── api/         # API routes
│   ├── requirements.txt
│   ├── Dockerfile
│   └── uvicorn_start.sh
├── weaviate/            # Weaviate configuration
├── data/                # Document storage
│   └── docs/
├── docker-compose.yml   # Docker orchestration
└── README.md
```

## Features

- **Document Ingestion**: Support for PDF, DOCX, and TXT files
- **Vector Storage**: Weaviate vector database for efficient similarity search
- **OpenAI Integration**: GPT-4 for generation and text-embedding-3-small for embeddings
- **RESTful API**: FastAPI-based API with automatic documentation
- **Streaming Responses**: Real-time answer generation
- **Docker Support**: Complete containerized setup

## Prerequisites

- Docker and Docker Compose
- OpenAI API key
- Python 3.11+ (for local development)

## Quick Start

1. **Clone the repository and navigate to the project directory**

2. **Set up environment variables**
   
   Create a `.env` file in the root directory:
   ```env
   OPENAI_API_KEY=your_openai_api_key_here
   OPENAI_MODEL=gpt-4
   OPENAI_EMBEDDING_MODEL=text-embedding-3-small
   WEAVIATE_URL=http://weaviate:8080
   ```

3. **Start the services**
   ```bash
   docker-compose up -d
   ```

4. **Access the API**
   - API: http://localhost:8000
   - API Docs: http://localhost:8000/docs
   - Weaviate: http://localhost:8080

## API Endpoints

### Ingestion
- `POST /api/ingest/upload` - Upload and ingest a single file
- `POST /api/ingest/directory` - Ingest all files in a directory
- `DELETE /api/ingest/clear` - Clear all documents

### Query
- `POST /api/query/ask` - Ask a question and get an answer
- `POST /api/query/ask-stream` - Ask a question with streaming response
- `POST /api/query/retrieve` - Retrieve relevant documents

## Usage Example

### Ingest a Document
```bash
curl -X POST "http://localhost:8000/api/ingest/upload" \
  -F "file=@document.pdf" \
  -F "chunk_size=1000" \
  -F "overlap=200"
```

### Query
```bash
curl -X POST "http://localhost:8000/api/query/ask" \
  -H "Content-Type: application/json" \
  -d '{
    "query": "What is the main topic of the documents?",
    "top_k": 5,
    "temperature": 0.7
  }'
```

## Local Development

1. **Install Python dependencies**
   ```bash
   cd backend
   pip install -r requirements.txt
   ```

2. **Start Weaviate**
   ```bash
   cd weaviate
   docker-compose up -d
   ```

3. **Run the backend**
   ```bash
   cd backend
   uvicorn app.main:app --reload
   ```

## Configuration

Edit `backend/app/config.py` to customize:
- OpenAI models
- Weaviate connection settings
- Application settings

## Document Processing

- **Supported formats**: PDF, DOCX, TXT
- **Chunking**: Configurable chunk size and overlap
- **Embeddings**: Automatic generation using OpenAI
- **Storage**: Persistent storage in Weaviate

## Next Steps

- [ ] Add frontend (Next.js)
- [ ] Implement user authentication
- [ ] Add support for more document formats
- [ ] Implement local LLM support
- [ ] Add monitoring and logging

## License

MIT
