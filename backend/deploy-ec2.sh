#!/bin/bash
# EC2 Deployment Script for RAG Backend

echo "=========================================="
echo "RAG Backend Deployment Script"
echo "=========================================="

# Update system
echo "Updating system packages..."
sudo apt-get update -y
sudo apt-get upgrade -y

# Install Docker
echo "Installing Docker..."
sudo apt-get install -y docker.io docker-compose
sudo systemctl start docker
sudo systemctl enable docker
sudo usermod -aG docker $USER

# Install Python and dependencies
echo "Installing Python..."
sudo apt-get install -y python3 python3-pip python3-venv

# Install Ollama
echo "Installing Ollama..."
curl -fsSL https://ollama.com/install.sh | sh

# Pull Ollama models (in background)
echo "Pulling Ollama models (this may take a while)..."
ollama pull llama3.2:latest &
ollama pull nomic-embed-text &

# Clone your repository or copy files
echo "Please upload your backend code to /home/ubuntu/rag-backend"
echo "Then run: cd /home/ubuntu/rag-backend && ./start.sh"

echo "=========================================="
echo "Deployment script completed!"
echo "=========================================="
