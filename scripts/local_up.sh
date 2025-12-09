#!/bin/bash
# =============================================================================
# Local Development Startup Script (Linux/Mac)
# =============================================================================
# This script starts all services needed for local RAG development:
# 1. Weaviate vector database (Docker)
# 2. FastAPI backend (Docker or local Python)
# 3. Optional: Ollama (if you want it containerized)
#
# Usage: ./scripts/local_up.sh
# After running: Visit http://localhost:8000/docs to see API documentation
# =============================================================================

set -e  # Exit on error

echo "===================================="
echo "Starting RAG Local Development"
echo "===================================="
echo ""

# Check if docker is running
if ! docker info > /dev/null 2>&1; then
    echo "✗ Docker is not running. Please start Docker Desktop and try again."
    exit 1
fi

# Check if .env file exists
if [ ! -f "backend/.env" ]; then
    echo "✗ No .env file found in backend/"
    echo "💡 Copy .env.template to backend/.env and configure it"
    exit 1
fi

# Start services with docker-compose
echo "[1/3] Starting Weaviate and backend services..."
docker-compose up -d

# Wait for services to be healthy
echo ""
echo "[2/3] Waiting for services to be ready..."
sleep 5

# Check Weaviate
if curl -s -f http://localhost:8080/v1/.well-known/ready > /dev/null 2>&1; then
    echo "✓ Weaviate is ready at http://localhost:8080"
else
    echo "⚠️  Weaviate might still be starting..."
fi

# Check backend API
if curl -s -f http://localhost:8000/ > /dev/null 2>&1; then
    echo "✓ Backend API is ready at http://localhost:8000"
else
    echo "⚠️  Backend API might still be starting..."
fi

# Check Ollama (if running locally)
if curl -s -f http://localhost:11434/api/tags > /dev/null 2>&1; then
    echo "✓ Ollama is ready at http://localhost:11434"
else
    echo "⚠️  Ollama not detected. Make sure it's running: ollama serve"
fi

echo ""
echo "[3/3] Development environment is ready!"
echo ""
echo "===================================="
echo "🚀 Quick Start Commands"
echo "===================================="
echo ""
echo "1. View API docs:"
echo "   http://localhost:8000/docs"
echo ""
echo "2. Test document upload:"
echo "   curl -X POST http://localhost:8000/ingest -F 'file=@sample.pdf'"
echo ""
echo "3. Query documents:"
echo "   curl -X POST http://localhost:8000/query \\"
echo "     -H 'Content-Type: application/json' \\"
echo "     -d '{\"question\":\"What is this about?\",\"vector_backend\":\"weaviate\",\"llm_backend\":\"local\"}'"
echo ""
echo "4. View logs:"
echo "   docker-compose logs -f"
echo ""
echo "5. Stop services:"
echo "   docker-compose down"
echo ""
echo "===================================="

exit 0
