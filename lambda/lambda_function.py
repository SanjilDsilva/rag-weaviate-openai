"""
AWS Lambda Function for RAG with Bedrock

This Lambda function demonstrates how to use AWS Bedrock for RAG (Retrieval Augmented Generation)
outside of the main FastAPI backend. This is useful for:
- Serverless RAG endpoints
- Event-driven document processing
- API Gateway integrations
- Direct Bedrock access without backend

Prerequisites:
- AWS Lambda execution role with:
  - bedrock:InvokeModel permission
  - opensearch:*Document permissions (if using OpenSearch)
  - logs:CreateLogGroup, logs:CreateLogStream, logs:PutLogEvents
- Lambda Layer with boto3 >= 1.28.57 (for Bedrock support)

Deployment:
1. Package function:
   zip -r lambda.zip lambda_function.py
   
2. Create Lambda:
   aws lambda create-function \
     --function-name rag-bedrock-lambda \
     --runtime python3.11 \
     --role arn:aws:iam::<ACCOUNT_ID>:role/lambda-bedrock-role \
     --handler lambda_function.lambda_handler \
     --zip-file fileb://lambda.zip \
     --timeout 60 \
     --memory-size 512

3. Set environment variables:
   aws lambda update-function-configuration \
     --function-name rag-bedrock-lambda \
     --environment Variables="{BEDROCK_MODEL_ID=us.anthropic.claude-3-5-sonnet-20241022-v2:0,AWS_REGION=us-east-1}"

4. Test:
   aws lambda invoke \
     --function-name rag-bedrock-lambda \
     --payload '{"query": "What is RAG?"}' \
     response.json
"""

import json
import os
import boto3
from typing import Dict, Any, List

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# Configuration from Environment Variables
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

BEDROCK_MODEL_ID = os.environ.get(
    "BEDROCK_MODEL_ID",
    "us.anthropic.claude-3-5-sonnet-20241022-v2:0"
)

BEDROCK_EMBED_MODEL_ID = os.environ.get(
    "BEDROCK_EMBED_MODEL_ID",
    "amazon.titan-embed-text-v2:0"
)

AWS_REGION = os.environ.get("AWS_REGION", "us-east-1")

# Initialize Bedrock client (reused across invocations)
bedrock_runtime = boto3.client(
    service_name="bedrock-runtime",
    region_name=AWS_REGION
)

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# Helper Functions
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

def generate_embedding(text: str) -> List[float]:
    """
    Generate embedding vector using Bedrock Titan Embeddings.
    
    Args:
        text: Input text to embed
        
    Returns:
        List of floats representing the embedding vector
    """
    request_body = json.dumps({
        "inputText": text
    })
    
    response = bedrock_runtime.invoke_model(
        modelId=BEDROCK_EMBED_MODEL_ID,
        contentType="application/json",
        accept="application/json",
        body=request_body
    )
    
    response_body = json.loads(response["body"].read())
    embedding = response_body.get("embedding", [])
    
    return embedding


def generate_answer(query: str, context_chunks: List[str]) -> str:
    """
    Generate answer using Bedrock Claude with context.
    
    Args:
        query: User query
        context_chunks: List of relevant context chunks
        
    Returns:
        Generated answer string
    """
    # Format context
    context = "\n\n".join([f"[{i+1}] {chunk}" for i, chunk in enumerate(context_chunks)])
    
    # Construct prompt
    prompt = f"""You are a helpful AI assistant. Answer the question based on the provided context.

Context:
{context}

Question: {query}

Answer: Provide a clear, concise answer based on the context above. If the context doesn't contain relevant information, say so."""

    # Prepare request for Claude
    request_body = {
        "anthropic_version": "bedrock-2023-05-31",
        "max_tokens": 1024,
        "temperature": 0.7,
        "messages": [
            {
                "role": "user",
                "content": prompt
            }
        ]
    }
    
    # Invoke model
    response = bedrock_runtime.invoke_model(
        modelId=BEDROCK_MODEL_ID,
        contentType="application/json",
        accept="application/json",
        body=json.dumps(request_body)
    )
    
    # Parse response
    response_body = json.loads(response["body"].read())
    answer = response_body.get("content", [{}])[0].get("text", "No answer generated")
    
    return answer


def search_vector_db(query_embedding: List[float], top_k: int = 5) -> List[str]:
    """
    Search vector database for relevant chunks.
    
    This is a placeholder - implement actual OpenSearch or Weaviate search here.
    
    Args:
        query_embedding: Query vector
        top_k: Number of results to return
        
    Returns:
        List of relevant text chunks
    """
    # TODO: Implement actual vector search
    # For OpenSearch Serverless:
    #   - Use boto3 opensearch client
    #   - Query with kNN search
    # For Weaviate:
    #   - Use weaviate-client
    #   - Query with near_vector
    
    # Placeholder response
    return [
        "RAG (Retrieval Augmented Generation) combines information retrieval with text generation.",
        "It retrieves relevant documents from a knowledge base before generating answers.",
        "This approach helps reduce hallucinations and provides more accurate, grounded responses."
    ]


# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# Lambda Handler
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

def lambda_handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:
    """
    Lambda handler for RAG queries.
    
    Event structure:
        {
            "query": "Your question here",
            "top_k": 5  # Optional, default 5
        }
        
    Or API Gateway proxy format:
        {
            "body": "{\"query\": \"Your question\"}",
            "httpMethod": "POST",
            ...
        }
    
    Returns:
        {
            "statusCode": 200,
            "body": "{\"answer\": \"...\", \"sources\": [...]}"
        }
    """
    try:
        # Parse input
        if "body" in event:
            # API Gateway proxy format
            body = json.loads(event["body"]) if isinstance(event["body"], str) else event["body"]
        else:
            # Direct invocation
            body = event
        
        query = body.get("query")
        top_k = body.get("top_k", 5)
        
        if not query:
            return {
                "statusCode": 400,
                "body": json.dumps({
                    "error": "Missing 'query' parameter"
                })
            }
        
        # Step 1: Generate query embedding
        print(f"Generating embedding for query: {query}")
        query_embedding = generate_embedding(query)
        print(f"Embedding dimension: {len(query_embedding)}")
        
        # Step 2: Search vector database
        print(f"Searching for top {top_k} relevant chunks...")
        context_chunks = search_vector_db(query_embedding, top_k)
        print(f"Found {len(context_chunks)} chunks")
        
        # Step 3: Generate answer with Bedrock
        print("Generating answer with Bedrock Claude...")
        answer = generate_answer(query, context_chunks)
        print(f"Answer generated: {answer[:100]}...")
        
        # Return response
        return {
            "statusCode": 200,
            "headers": {
                "Content-Type": "application/json",
                "Access-Control-Allow-Origin": "*"  # CORS for API Gateway
            },
            "body": json.dumps({
                "query": query,
                "answer": answer,
                "sources": context_chunks,
                "model": BEDROCK_MODEL_ID
            })
        }
    
    except Exception as e:
        print(f"Error: {str(e)}")
        return {
            "statusCode": 500,
            "headers": {
                "Content-Type": "application/json"
            },
            "body": json.dumps({
                "error": str(e)
            })
        }


# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# Local Testing
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

if __name__ == "__main__":
    # Test event
    test_event = {
        "query": "What is RAG and how does it work?",
        "top_k": 3
    }
    
    # Mock context
    class MockContext:
        aws_request_id = "test-request-id"
        log_group_name = "test-log-group"
        log_stream_name = "test-log-stream"
        function_name = "rag-bedrock-lambda"
        memory_limit_in_mb = 512
    
    # Run handler
    result = lambda_handler(test_event, MockContext())
    print("\n" + "="*80)
    print("Lambda Response:")
    print("="*80)
    print(json.dumps(json.loads(result["body"]), indent=2))
