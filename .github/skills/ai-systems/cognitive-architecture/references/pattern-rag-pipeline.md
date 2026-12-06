# Pattern: RAG Pipeline

Documents -> chunk -> embed -> vector store; query -> embed -> hybrid search -> rerank -> LLM context.

## Ingestion

- Chunking: fixed 512-1024 tokens with 10-15% overlap, or semantic (split on headers/paragraphs for
  Markdown and code). Frontier default: `RecursiveCharacterTextSplitter`, chunk 1024, overlap 100.
- Embedding: `text-embedding-3-small` (1536 dimensions); at most 100 documents per batch.

## Retrieval

- Hybrid: keyword (BM25) top 10 plus vector (cosine) top 10, merged with Reciprocal Rank Fusion;
  keep the top 5.
- Rerank for high-precision agents (Azure AI Search semantic ranker, Cohere Rerank).

## Chunk Payload

```json
{
  "id": "<uuid>",
  "content": "Text chunk...",
  "embedding": [0.12, -0.05],
  "metadata": {"source": "manual.pdf", "page": 12, "last_updated": "<YYYY-MM-DD>", "access_level": "public"}
}
```
