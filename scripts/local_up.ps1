# =============================================================================
# Local Development Startup Script (Windows PowerShell)
# =============================================================================
# This script starts all services needed for local RAG development:
# 1. Weaviate vector database (Docker)
# 2. FastAPI backend (Docker or local Python)
# 3. Optional: Ollama (if you want it containerized)
#
# Usage: .\scripts\local_up.ps1
# After running: Visit http://localhost:8000/docs to see API documentation
# =============================================================================

Write-Host "====================================" -ForegroundColor Cyan
Write-Host "Starting RAG Local Development" -ForegroundColor Cyan
Write-Host "====================================" -ForegroundColor Cyan
Write-Host ""

# Check if Docker is running
try {
    docker info 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw "Docker not running"
    }
} catch {
    Write-Host "✗ Docker is not running. Please start Docker Desktop and try again." -ForegroundColor Red
    exit 1
}

# Check if .env file exists
if (-not (Test-Path "backend\.env")) {
    Write-Host "✗ No .env file found in backend/" -ForegroundColor Red
    Write-Host "💡 Copy .env.template to backend\.env and configure it" -ForegroundColor Yellow
    exit 1
}

# Start services with docker-compose
Write-Host "[1/3] Starting Weaviate and backend services..." -ForegroundColor Green
docker-compose up -d

# Wait for services to be healthy
Write-Host ""
Write-Host "[2/3] Waiting for services to be ready..." -ForegroundColor Green
Start-Sleep -Seconds 5

# Check Weaviate
try {
    $response = Invoke-WebRequest -Uri "http://localhost:8080/v1/.well-known/ready" -UseBasicParsing -TimeoutSec 5 -ErrorAction SilentlyContinue
    if ($response.StatusCode -eq 200) {
        Write-Host "✓ Weaviate is ready at http://localhost:8080" -ForegroundColor Green
    }
} catch {
    Write-Host "⚠️  Weaviate might still be starting..." -ForegroundColor Yellow
}

# Check backend API
try {
    $response = Invoke-WebRequest -Uri "http://localhost:8000/" -UseBasicParsing -TimeoutSec 5 -ErrorAction SilentlyContinue
    if ($response.StatusCode -eq 200) {
        Write-Host "✓ Backend API is ready at http://localhost:8000" -ForegroundColor Green
    }
} catch {
    Write-Host "⚠️  Backend API might still be starting..." -ForegroundColor Yellow
}

# Check Ollama
try {
    $response = Invoke-WebRequest -Uri "http://localhost:11434/api/tags" -UseBasicParsing -TimeoutSec 5 -ErrorAction SilentlyContinue
    if ($response.StatusCode -eq 200) {
        Write-Host "✓ Ollama is ready at http://localhost:11434" -ForegroundColor Green
    }
} catch {
    Write-Host "⚠️  Ollama not detected. Make sure it's running: ollama serve" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "[3/3] Development environment is ready!" -ForegroundColor Green
Write-Host ""
Write-Host "====================================" -ForegroundColor Cyan
Write-Host "🚀 Quick Start Commands" -ForegroundColor Cyan
Write-Host "====================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "1. View API docs:"
Write-Host "   http://localhost:8000/docs" -ForegroundColor White
Write-Host ""
Write-Host "2. Test document upload:"
Write-Host "   Invoke-WebRequest -Uri http://localhost:8000/ingest -Method Post -InFile sample.pdf" -ForegroundColor White
Write-Host ""
Write-Host "3. Query documents:"
Write-Host "   curl -X POST http://localhost:8000/query -H 'Content-Type: application/json' -d '{""text"":""What is this about?""}'" -ForegroundColor White
Write-Host ""
Write-Host "4. View logs:"
Write-Host "   docker-compose logs -f" -ForegroundColor White
Write-Host ""
Write-Host "5. Stop services:"
Write-Host "   docker-compose down" -ForegroundColor White
Write-Host ""
Write-Host "====================================" -ForegroundColor Cyan

exit 0
