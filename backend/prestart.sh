#!/bin/bash
# =============================================================================
# Pre-start validation script for RAG backend
# =============================================================================
# This script runs before the FastAPI server starts to:
# 1. Validate required environment variables
# 2. Wait for external services (Ollama, Weaviate) to become available
# 3. Test connectivity to backends
#
# Usage: ./prestart.sh
# Expected: Script exits with 0 if all checks pass, non-zero otherwise
# =============================================================================

set -e  # Exit on any error

echo "=================================="
echo "RAG Backend Pre-Start Validation"
echo "=================================="
echo ""

# -----------------------------------------------------------------------------
# 1. Check required environment variables
# -----------------------------------------------------------------------------
echo "[1/4] Checking environment variables..."

check_env_var() {
    if [ -z "${!1}" ]; then
        echo "  ✗ Missing required environment variable: $1"
        return 1
    else
        echo "  ✓ $1 is set"
        return 0
    fi
}

# Check backend selection vars
check_env_var "VECTOR_BACKEND" || exit 1
check_env_var "LLM_BACKEND" || exit 1

# Check backend-specific vars
if [ "$VECTOR_BACKEND" = "weaviate" ]; then
    check_env_var "WEAVIATE_URL" || exit 1
elif [ "$VECTOR_BACKEND" = "opensearch" ]; then
    check_env_var "AWS_OPENSEARCH_COLLECTION_ID" || exit 1
    check_env_var "AWS_REGION" || exit 1
fi

if [ "$LLM_BACKEND" = "local" ]; then
    check_env_var "OLLAMA_URL" || exit 1
elif [ "$LLM_BACKEND" = "bedrock" ]; then
    check_env_var "AWS_API_URL" || check_env_var "BEDROCK_MODEL_ID" || exit 1
fi

echo ""

# -----------------------------------------------------------------------------
# 2. Wait for Ollama (if using local LLM)
# -----------------------------------------------------------------------------
if [ "$LLM_BACKEND" = "local" ]; then
    echo "[2/4] Waiting for Ollama at $OLLAMA_URL..."
    MAX_RETRIES=30
    RETRY_COUNT=0
    
    while [ $RETRY_COUNT -lt $MAX_RETRIES ]; do
        if curl -s -f "$OLLAMA_URL/api/tags" > /dev/null 2>&1; then
            echo "  ✓ Ollama is ready"
            break
        fi
        
        RETRY_COUNT=$((RETRY_COUNT + 1))
        echo "  ⏳ Waiting for Ollama... ($RETRY_COUNT/$MAX_RETRIES)"
        sleep 2
    done
    
    if [ $RETRY_COUNT -eq $MAX_RETRIES ]; then
        echo "  ✗ Ollama not available after $MAX_RETRIES retries"
        echo "  💡 Make sure Ollama is running: ollama serve"
        exit 1
    fi
else
    echo "[2/4] Skipping Ollama check (LLM_BACKEND=$LLM_BACKEND)"
fi

echo ""

# -----------------------------------------------------------------------------
# 3. Wait for Weaviate (if using weaviate vector backend)
# -----------------------------------------------------------------------------
if [ "$VECTOR_BACKEND" = "weaviate" ]; then
    echo "[3/4] Waiting for Weaviate at $WEAVIATE_URL..."
    MAX_RETRIES=30
    RETRY_COUNT=0
    
    while [ $RETRY_COUNT -lt $MAX_RETRIES ]; do
        if curl -s -f "$WEAVIATE_URL/v1/.well-known/ready" > /dev/null 2>&1; then
            echo "  ✓ Weaviate is ready"
            break
        fi
        
        RETRY_COUNT=$((RETRY_COUNT + 1))
        echo "  ⏳ Waiting for Weaviate... ($RETRY_COUNT/$MAX_RETRIES)"
        sleep 2
    done
    
    if [ $RETRY_COUNT -eq $MAX_RETRIES ]; then
        echo "  ✗ Weaviate not available after $MAX_RETRIES retries"
        echo "  💡 Make sure Weaviate is running: docker-compose up -d weaviate"
        exit 1
    fi
else
    echo "[3/4] Skipping Weaviate check (VECTOR_BACKEND=$VECTOR_BACKEND)"
fi

echo ""

# -----------------------------------------------------------------------------
# 4. Final validation
# -----------------------------------------------------------------------------
echo "[4/4] Running final checks..."

# Check Python version
PYTHON_VERSION=$(python3 --version 2>&1 | awk '{print $2}')
echo "  ✓ Python version: $PYTHON_VERSION"

# Check if running in container
if [ -f /.dockerenv ]; then
    echo "  ✓ Running in Docker container"
else
    echo "  ℹ️  Running on host system"
fi

echo ""
echo "===================================="
echo "✓ All pre-start checks passed!"
echo "===================================="
echo ""
echo "Starting FastAPI server..."
echo ""

exit 0
