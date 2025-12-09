# AWS Lambda Function for RAG with Bedrock

This directory contains a standalone AWS Lambda function that demonstrates serverless RAG using AWS Bedrock.

## Overview

The Lambda function provides:
- **Serverless RAG endpoint** - No need to run FastAPI backend
- **Direct Bedrock access** - Invoke Claude models for generation
- **Vector search integration** - Query OpenSearch or Weaviate
- **API Gateway ready** - CORS enabled for web access
- **Event-driven** - Can be triggered by S3, EventBridge, etc.

## Architecture

```
User Request → API Gateway → Lambda → Bedrock (Claude)
                              ↓
                         Vector DB (OpenSearch/Weaviate)
```

## Files

- **`lambda_function.py`** - Main Lambda handler with RAG logic
- **`requirements.txt`** - Python dependencies (boto3, etc.)
- **`README.md`** - This file

## Prerequisites

### 1. AWS Resources

- **IAM Role** for Lambda with permissions:
  ```json
  {
    "Version": "2012-10-17",
    "Statement": [
      {
        "Effect": "Allow",
        "Action": [
          "bedrock:InvokeModel",
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ],
        "Resource": "*"
      }
    ]
  }
  ```

- **Bedrock Models** enabled in your region:
  - Claude 3.5 Sonnet (inference profile: `us.anthropic.claude-3-5-sonnet-20241022-v2:0`)
  - Titan Embeddings (`amazon.titan-embed-text-v2:0`)

### 2. Local Tools

- AWS CLI configured
- Python 3.11+
- pip

## Deployment

### Option 1: AWS CLI

```bash
# 1. Package function
cd lambda
zip -r lambda.zip lambda_function.py

# 2. Create Lambda function
aws lambda create-function \
  --function-name rag-bedrock-lambda \
  --runtime python3.11 \
  --role arn:aws:iam::<ACCOUNT_ID>:role/lambda-bedrock-role \
  --handler lambda_function.lambda_handler \
  --zip-file fileb://lambda.zip \
  --timeout 60 \
  --memory-size 512 \
  --region us-east-1

# 3. Set environment variables
aws lambda update-function-configuration \
  --function-name rag-bedrock-lambda \
  --environment Variables="{BEDROCK_MODEL_ID=us.anthropic.claude-3-5-sonnet-20241022-v2:0,AWS_REGION=us-east-1}"
```

### Option 2: AWS Console

1. Go to Lambda console → **Create function**
2. Choose **Author from scratch**
3. Runtime: **Python 3.11**
4. Execution role: **Use existing role** (or create new with Bedrock permissions)
5. Upload `lambda.zip`
6. Set handler: `lambda_function.lambda_handler`
7. Configure:
   - Timeout: **60 seconds**
   - Memory: **512 MB**
   - Environment variables:
     - `BEDROCK_MODEL_ID`: `us.anthropic.claude-3-5-sonnet-20241022-v2:0`
     - `AWS_REGION`: `us-east-1`

## Configuration

### Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `BEDROCK_MODEL_ID` | Claude model inference profile | `us.anthropic.claude-3-5-sonnet-20241022-v2:0` |
| `BEDROCK_EMBED_MODEL_ID` | Embeddings model | `amazon.titan-embed-text-v2:0` |
| `AWS_REGION` | AWS region | `us-east-1` |

### Bedrock Model IDs

**Cross-region inference profiles** (recommended for availability):
- Claude 3.5 Sonnet: `us.anthropic.claude-3-5-sonnet-20241022-v2:0`
- Claude 3 Haiku: `us.anthropic.claude-3-haiku-20240307-v1:0`

**Single-region models**:
- Claude in us-east-1: `anthropic.claude-3-5-sonnet-20241022-v2:0`
- Titan Embeddings: `amazon.titan-embed-text-v2:0` (1024 dims)

## Testing

### Direct Invocation

```bash
# Test with AWS CLI
aws lambda invoke \
  --function-name rag-bedrock-lambda \
  --payload '{"query": "What is RAG?", "top_k": 3}' \
  response.json

# View response
cat response.json | jq .
```

### Local Testing

```bash
# Install dependencies
pip install boto3

# Set credentials
export AWS_REGION=us-east-1
export BEDROCK_MODEL_ID=us.anthropic.claude-3-5-sonnet-20241022-v2:0

# Run locally
python lambda_function.py
```

### Expected Response

```json
{
  "statusCode": 200,
  "body": {
    "query": "What is RAG?",
    "answer": "RAG (Retrieval Augmented Generation) is a technique...",
    "sources": [
      "RAG combines information retrieval with text generation...",
      "It retrieves relevant documents from a knowledge base...",
      "This approach helps reduce hallucinations..."
    ],
    "model": "us.anthropic.claude-3-5-sonnet-20241022-v2:0"
  }
}
```

## API Gateway Integration

### Create REST API

```bash
# 1. Create API
aws apigateway create-rest-api \
  --name rag-api \
  --description "RAG API with Bedrock"

# 2. Get API ID and root resource ID
API_ID=$(aws apigateway get-rest-apis --query "items[?name=='rag-api'].id" --output text)
ROOT_ID=$(aws apigateway get-resources --rest-api-id $API_ID --query "items[0].id" --output text)

# 3. Create /query resource
aws apigateway create-resource \
  --rest-api-id $API_ID \
  --parent-id $ROOT_ID \
  --path-part query

# 4. Create POST method
RESOURCE_ID=$(aws apigateway get-resources --rest-api-id $API_ID --query "items[?path=='/query'].id" --output text)
aws apigateway put-method \
  --rest-api-id $API_ID \
  --resource-id $RESOURCE_ID \
  --http-method POST \
  --authorization-type NONE

# 5. Integrate with Lambda
aws apigateway put-integration \
  --rest-api-id $API_ID \
  --resource-id $RESOURCE_ID \
  --http-method POST \
  --type AWS_PROXY \
  --integration-http-method POST \
  --uri arn:aws:apigateway:us-east-1:lambda:path/2015-03-31/functions/arn:aws:lambda:us-east-1:<ACCOUNT_ID>:function:rag-bedrock-lambda/invocations

# 6. Deploy API
aws apigateway create-deployment \
  --rest-api-id $API_ID \
  --stage-name prod

# 7. Get endpoint URL
echo "API Endpoint: https://${API_ID}.execute-api.us-east-1.amazonaws.com/prod/query"
```

### Test API Gateway

```bash
# POST request
curl -X POST https://<API_ID>.execute-api.us-east-1.amazonaws.com/prod/query \
  -H "Content-Type: application/json" \
  -d '{"query": "What is RAG?", "top_k": 3}'
```

## Vector Database Integration

The placeholder `search_vector_db()` function needs to be implemented based on your vector DB:

### Option 1: OpenSearch Serverless

```python
import boto3
from opensearchpy import OpenSearch, RequestsHttpConnection
from requests_aws4auth import AWS4Auth

def search_vector_db(query_embedding, top_k=5):
    # AWS auth
    credentials = boto3.Session().get_credentials()
    awsauth = AWS4Auth(
        credentials.access_key,
        credentials.secret_key,
        'us-east-1',
        'aoss',
        session_token=credentials.token
    )
    
    # OpenSearch client
    client = OpenSearch(
        hosts=[{'host': '<collection-id>.us-east-1.aoss.amazonaws.com', 'port': 443}],
        http_auth=awsauth,
        use_ssl=True,
        connection_class=RequestsHttpConnection
    )
    
    # KNN search
    response = client.search(
        index='document-chunks',
        body={
            'size': top_k,
            'query': {
                'knn': {
                    'embedding': {
                        'vector': query_embedding,
                        'k': top_k
                    }
                }
            }
        }
    )
    
    return [hit['_source']['text'] for hit in response['hits']['hits']]
```

### Option 2: Weaviate Cloud

```python
import weaviate

def search_vector_db(query_embedding, top_k=5):
    client = weaviate.Client(
        url="https://your-cluster.weaviate.network",
        auth_client_secret=weaviate.AuthApiKey(api_key="your-api-key")
    )
    
    result = client.query.get(
        "DocumentChunk",
        ["text", "metadata"]
    ).with_near_vector({
        "vector": query_embedding
    }).with_limit(top_k).do()
    
    return [item['text'] for item in result['data']['Get']['DocumentChunk']]
```

## Monitoring

### CloudWatch Logs

```bash
# View recent logs
aws logs tail /aws/lambda/rag-bedrock-lambda --follow

# Filter errors
aws logs filter-log-events \
  --log-group-name /aws/lambda/rag-bedrock-lambda \
  --filter-pattern "ERROR"
```

### Metrics

- **Invocations** - Total function calls
- **Duration** - Execution time (optimize if >30s)
- **Errors** - Failed invocations
- **Throttles** - Concurrent execution limit reached

## Cost Optimization

### Bedrock Costs
- Claude 3.5 Sonnet: $3 per 1M input tokens, $15 per 1M output tokens
- Titan Embeddings: $0.0001 per 1K tokens

### Lambda Costs
- First 1M requests/month: Free
- After: $0.20 per 1M requests
- Duration: $0.0000166667 per GB-second

### Optimization Tips
1. **Increase memory** if CPU-bound (more vCPU)
2. **Enable response streaming** for large responses
3. **Cache embeddings** in DynamoDB
4. **Use provisioned concurrency** for consistent latency
5. **Batch requests** when possible

## Security

### IAM Best Practices
- Use **least privilege** IAM roles
- Enable **AWS CloudTrail** for audit logs
- Use **Secrets Manager** for API keys
- Enable **VPC** for private resource access

### Input Validation
- Limit query length (max 1000 chars)
- Sanitize inputs to prevent injection
- Rate limit API Gateway requests
- Enable WAF for DDoS protection

## Troubleshooting

### Common Errors

**"AccessDeniedException: User is not authorized"**
- Check IAM role has `bedrock:InvokeModel` permission
- Verify model ID is correct
- Ensure Bedrock is enabled in your region

**"ResourceNotFoundException: Could not find model"**
- Use cross-region inference profile (e.g., `us.anthropic.claude-...`)
- Or request model access in Bedrock console

**"Task timed out after 3 seconds"**
- Increase Lambda timeout (Configuration → General → Timeout)
- Optimize vector search queries

**"Container failed to initialize"**
- Check Lambda Layer compatibility
- Verify boto3 version >= 1.28.57

## Next Steps

1. **Implement vector search** - Replace placeholder with actual OpenSearch/Weaviate query
2. **Add caching** - Cache embeddings in DynamoDB or ElastiCache
3. **Enable streaming** - Use Bedrock streaming for real-time responses
4. **Add authentication** - Use API Gateway authorizers (JWT, IAM, etc.)
5. **Monitor performance** - Set up CloudWatch alarms for errors and latency
6. **A/B testing** - Try different models and compare results

## References

- [AWS Bedrock Documentation](https://docs.aws.amazon.com/bedrock/)
- [Lambda Best Practices](https://docs.aws.amazon.com/lambda/latest/dg/best-practices.html)
- [API Gateway Integration](https://docs.aws.amazon.com/apigateway/latest/developerguide/set-up-lambda-integrations.html)
- [Bedrock Pricing](https://aws.amazon.com/bedrock/pricing/)
