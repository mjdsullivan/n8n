# Complete RAG Workflow with Qdrant + Ollama in n8n

This guide shows you how to build a **Retrieval Augmented Generation (RAG)** system in n8n using Qdrant for vector storage and Ollama for LLM responses.

## What This Does

1. **Store documents** in Qdrant with embeddings
2. **Search** for relevant documents based on user questions
3. **Generate answers** using Ollama with retrieved context

---

## Part 1: Setup - Create Qdrant Collection (One-Time)

### Workflow: "Setup Qdrant Collection"

**Node 1: Manual Trigger**
- Just to start the workflow

**Node 2: HTTP Request - Create Collection**
- **Method**: `PUT`
- **URL**: `http://qdrant:6333/collections/knowledge_base`
- **Headers**:
  - `Content-Type`: `application/json`
- **Body** (JSON):
```json
{
  "vectors": {
    "size": 384,
    "distance": "Cosine"
  }
}
```

> **Note**: We're using 384 dimensions because we'll use Ollama's built-in embedding model (nomic-embed-text) which outputs 384-dim vectors.

**Run this workflow once** to create the collection.

---

## Part 2: Add Documents to Qdrant

### Workflow: "Add Documents"

**Node 1: Manual Trigger**
- Set test data with documents you want to store

**Node 2: Set Documents**
- **Node Type**: Set
- **Mode**: Manual Mapping
- **Values**:
```json
{
  "documents": [
    {
      "id": 1,
      "text": "Paris is the capital of France. It is known for the Eiffel Tower and the Louvre Museum."
    },
    {
      "id": 2,
      "text": "London is the capital of England. Famous landmarks include Big Ben and Buckingham Palace."
    },
    {
      "id": 3,
      "text": "Tokyo is the capital of Japan. It is known for its modern architecture and traditional temples."
    },
    {
      "id": 4,
      "text": "Python is a programming language known for its simplicity and readability."
    },
    {
      "id": 5,
      "text": "JavaScript is primarily used for web development and runs in browsers."
    }
  ]
}
```

**Node 3: Split Out Items**
- **Node Type**: Split Out
- **Field to Split Out**: `documents`

**Node 4: HTTP Request - Get Embedding from Ollama**
- **Method**: `POST`
- **URL**: `http://ollama:11434/api/embeddings`
- **Headers**:
  - `Content-Type`: `application/json`
- **Body** (JSON):
```json
{
  "model": "nomic-embed-text",
  "prompt": "{{ $json.text }}"
}
```

**Node 5: Code - Prepare Qdrant Payload**
- **Node Type**: Code
- **Language**: JavaScript
- **Code**:
```javascript
const item = $input.item.json;

return {
  id: item.id,
  vector: item.embedding,
  payload: {
    text: item.text
  }
};
```

**Node 6: HTTP Request - Insert into Qdrant**
- **Method**: `PUT`
- **URL**: `http://qdrant:6333/collections/knowledge_base/points`
- **Headers**:
  - `Content-Type`: `application/json`
- **Body** (JSON):
```json
{
  "points": [
    {
      "id": {{ $json.id }},
      "vector": {{ JSON.stringify($json.vector) }},
      "payload": {{ JSON.stringify($json.payload) }}
    }
  ]
}
```

**Run this workflow** to populate your knowledge base.

---

## Part 3: RAG Question Answering

### Workflow: "RAG Q&A System"

**Node 1: Webhook (or Manual Trigger for testing)**
- **Method**: POST
- **Path**: `rag-qa`
- **Expected body**:
```json
{
  "question": "What is the capital of France?"
}
```

**Node 2: HTTP Request - Get Question Embedding**
- **Method**: `POST`
- **URL**: `http://ollama:11434/api/embeddings`
- **Headers**:
  - `Content-Type`: `application/json`
- **Body** (JSON):
```json
{
  "model": "nomic-embed-text",
  "prompt": "{{ $json.body.question }}"
}
```

**Node 3: HTTP Request - Search Qdrant**
- **Method**: `POST`
- **URL**: `http://qdrant:6333/collections/knowledge_base/points/search`
- **Headers**:
  - `Content-Type`: `application/json`
- **Body** (JSON):
```json
{
  "vector": {{ JSON.stringify($json.embedding) }},
  "limit": 3,
  "with_payload": true
}
```

**Node 4: Code - Prepare Context**
- **Node Type**: Code
- **Language**: JavaScript
- **Code**:
```javascript
const searchResults = $input.item.json.result;
const question = $('Webhook').item.json.body.question;

// Combine top results into context
const context = searchResults
  .map((result, idx) => `[${idx + 1}] ${result.payload.text}`)
  .join('\n\n');

return {
  question: question,
  context: context
};
```

**Node 5: HTTP Request - Ask Ollama with Context**
- **Method**: `POST`
- **URL**: `http://ollama:11434/api/generate`
- **Headers**:
  - `Content-Type`: `application/json`
- **Body** (JSON):
```json
{
  "model": "qwen2.5:7b",
  "prompt": "Context:\n{{ $json.context }}\n\nQuestion: {{ $json.question }}\n\nAnswer based only on the context above:",
  "stream": false
}
```

**Node 6: Code - Format Response**
- **Node Type**: Code
- **Language**: JavaScript
- **Code**:
```javascript
return {
  question: $('Code').item.json.question,
  context: $('Code').item.json.context,
  answer: $json.response
};
```

**Node 7: Respond to Webhook**
- **Node Type**: Respond to Webhook
- **Response Body**:
```json
{
  "question": "{{ $json.question }}",
  "answer": "{{ $json.answer }}"
}
```

---

## Testing the RAG System

### 1. First, pull the embedding model in Ollama:

From your terminal:
```bash
docker exec ollama ollama pull nomic-embed-text
```

### 2. Run the workflows in order:

1. **Setup Qdrant Collection** (once)
2. **Add Documents** (to populate knowledge base)
3. **RAG Q&A System** (activate the webhook)

### 3. Test with a question:

```bash
curl -X POST http://localhost:5678/webhook/rag-qa \
  -H "Content-Type: application/json" \
  -d '{"question": "What is the capital of France?"}'
```

Expected response:
```json
{
  "question": "What is the capital of France?",
  "answer": "Paris is the capital of France."
}
```

---

## How It Works

1. **Your question** → converted to embedding (vector)
2. **Qdrant searches** for similar document vectors
3. **Top 3 matching documents** retrieved
4. **Ollama generates answer** using retrieved context + your question
5. **Response** includes the answer based on your knowledge base

---

## Next Steps

- Add more documents to your knowledge base
- Adjust the `limit` in search to retrieve more/fewer results
- Use different models (try `llama3.1:8b` instead of `qwen2.5:7b`)
- Add metadata to payloads (dates, categories, sources)
- Implement conversation memory by storing chat history

---

## Troubleshooting

**"Model nomic-embed-text not found"**
```bash
docker exec ollama ollama pull nomic-embed-text
```

**"Collection not found"**
- Run the "Setup Qdrant Collection" workflow first

**Empty search results**
- Make sure you ran "Add Documents" workflow
- Check collection exists: `curl http://localhost:6333/collections`

**Ollama not responding**
- Verify it's running: `docker ps | grep ollama`
- Test: `curl http://localhost:11434/api/tags`

---

## Advanced: Use OpenAI Embeddings Instead

If you want higher quality embeddings, use OpenAI's API:

**Replace "Get Embedding" nodes with:**
- **Method**: `POST`
- **URL**: `https://api.openai.com/v1/embeddings`
- **Headers**:
  - `Content-Type`: `application/json`
  - `Authorization`: `Bearer YOUR_OPENAI_API_KEY`
- **Body**:
```json
{
  "model": "text-embedding-3-small",
  "input": "{{ $json.text }}"
}
```

Then update collection size to `1536` (OpenAI's dimension).
