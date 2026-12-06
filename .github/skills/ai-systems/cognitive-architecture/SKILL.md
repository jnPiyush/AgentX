---
name: "cognitive-architecture"
description: 'Design agent cognition: short-term context, RAG knowledge and long-term state. Use when defining agent memory strategy, building RAG pipelines, managing state across sessions or selecting a vector store.'
metadata:
 author: "Frontier"
 version: "1.1.0"
 created: "2026-02-11"
 updated: "2026-02-11"
compatibility:
 model_providers: ["azure-openai", "openai", "anthropic"]
 vector_stores: ["azure-ai-search", "cosmos-db-mongo", "qdrant", "chroma"]
---

# Cognitive Architecture

## When to Use
- Designing memory (conversation history, user profiles, entity tracking) or agent state across sessions.
- Building RAG pipelines (chunking, embedding, retrieval, reranking) or choosing a vector store.

## Why This Is a Skill
- Fixes a three-layer model and ships a scaffold script plus RAG and memory reference patterns used across Frontier agents.

## Prerequisites
- Python for the scaffold; a vector store (ChromaDB default, Azure AI Search optional).

## Decision Guide
- Conversation history -> short-term memory (context window).
- Factual knowledge -> RAG (vector store + retrieval).
- Preferences across sessions -> long-term, database-backed memory.
- Entity or task progress -> episodic structured state store.
- Unsure -> start with RAG, add memory later. User/agent memory frameworks -> `agent-memory-systems`.

## Core Rules
- Keep context, knowledge and state as independent modules with clear interfaces.
- Allocate a token budget per layer; never exceed the model context limit.
- Retrieve before generating; instruct the model to answer only from retrieved context and refuse when it is insufficient.
- Every chunk stores source, timestamp and relevance score.
- Define TTL and eviction per layer (short-term expires, long-term persists); refresh indexes on a schedule.
- Evaluate retrieval quality, memory recall and state consistency separately.

## Workflow
1. Pick layers with the Decision Guide.
2. Scaffold: `python scripts/scaffold-cognitive.py --name my-agent --component all` (`rag`, `memory` or `all`; add `--vector-store azure-ai-search` to replace ChromaDB).
3. Implement ingestion and retrieval per the RAG pattern, memory per the memory pattern.
4. Set per-layer budgets, TTLs and metadata, then test each layer.

## Checklist
- [ ] Layers separated with budgets
- [ ] Metadata attached at ingestion
- [ ] Reranking and top-K limit in place
- [ ] TTL and refresh schedule per layer

## Pitfalls
- Unbounded history in context; one flat store for all memory types; over-retrieving without reranking.

## Troubleshooting
- Hallucinations: raise the groundedness threshold or reduce `top_k`.
- Context overflow: summarize history or use a sliding window.
- Slow retrieval: hybrid search (keyword + semantic) with metadata filters.

## References
- [pattern-rag-pipeline.md](references/pattern-rag-pipeline.md)
- [pattern-memory-systems.md](references/pattern-memory-systems.md)
- [scaffold-cognitive.py](scripts/scaffold-cognitive.py)
