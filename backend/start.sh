#!/bin/bash
# Start script for RAG backend on EC2

echo "Starting RAG Backend Services..."

# Start Weaviate
echo "Starting Weaviate..."
cd /home/ubuntu/rag-backend
docker-compose up -d weaviate

# Wait for Weaviate to be ready
echo "Waiting for Weaviate to start..."
sleep 10

# Start Ollama service
echo "Starting Ollama service..."
sudo systemctl start ollama

# Activate virtual environment and install dependencies
echo "Setting up Python environment..."
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt

# Start FastAPI backend
echo "Starting FastAPI backend..."
nohup uvicorn app.main:app --host 0.0.0.0 --port 8000 > backend.log 2>&1 &

echo "=========================================="
echo "Backend started successfully!"
echo "API running on: http://$(curl -s http://169.254.169.254/latest/meta-data/public-ipv4):8000"
echo "Logs: tail -f backend.log"
echo "=========================================="
