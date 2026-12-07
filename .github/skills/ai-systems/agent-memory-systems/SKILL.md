---
name: "agent-memory-systems"
description: 'Design agent memory (working, episodic, semantic, procedural, shared) with mem0, Zep, Letta, LangMem or a custom store. Use when agents need continuity, personalization or auditable forgetting.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-04-30"
  updated: "2026-04-30"
compatibility:
  frameworks: ["mem0", "zep", "letta", "memgpt", "langmem", "openai-memory", "langgraph", "agent-framework"]
  languages: ["python", "typescript"]
---

# Agent Memory Systems

## When to Use
- Users expect continuity or personalization across sessions.
- Long-running tasks exceed one context window, or several agents share state.
- Compliance requires auditable retention and erasure.

## Why This Is a Skill
- Fixes memory taxonomy, write policy, privacy controls and framework choice that generic RAG advice skips.

## Prerequisites
- A memory store (one of the frameworks below, or pgvector plus tables) and a stable `user_id` for namespacing.

## Decision Guide
- Lightweight drop-in, multi-store -> mem0.
- Temporal facts and knowledge-graph search -> Zep.
- OS-style core/archival hierarchy, self-managed -> Letta / MemGPT.
- Already on LangGraph -> LangMem long-term store.
- ChatGPT-style product, opacity acceptable -> OpenAI Memory.
- Full control and audit -> pgvector + tables + writer agent.
- External knowledge, not user/agent/task facts -> RAG (`cognitive-architecture`).

## Core Rules
- Types: working (one task), episodic (specific past interactions), semantic (distilled facts, preferences), procedural (learned tool macros, recovery patterns), shared (cross-agent).
- Memory is about the user, agent or task; RAG is external knowledge. One vector store can serve both via namespaces.
- Tag every record with `user_id`, type, TTL and `data_class` (PII, sensitive, public); never retrieve across users.
- Keep injected memory small; over ~2K tokens often hurts quality.
- Write only stable preferences, established facts, task outcomes and user corrections; score importance (LLM judge and/or rules) and drop low scores.
- Never store secrets, OTPs or payment details. Erasure is a hard delete by `user_id`, embeddings included.
- Users can list, edit and delete their memories.

## Workflow
1. Retrieve: recency-weighted semantic search filtered by `user_id`, type and age, plus always-on canonical facts, slot-fill profile fields and a rolling summary of the last N turns.
2. Compose: system + retrieved memories + working state + turn.
3. Run the model and tools.
4. Write: extract candidates, score importance, dedupe or merge, persist with type, TTL and privacy tags.
5. Consolidate on a schedule: merge duplicates, promote frequent episodic items to semantic, decay or archive stale ones.

## Checklist
- [ ] Per-user namespace and `data_class` on every record
- [ ] Erasure deletes rows and embeddings
- [ ] Memory token budget enforced; user-visible list/edit/delete
- [ ] Evals: retrieval recall on probes, personalization win-rate (with vs without memory), cross-session consistency, forgetting after delete, added latency

## Pitfalls
- Dumping an append-only log of every turn into context.
- One global namespace (cross-user leakage).
- Embedding-only memory with no structure: hard to update or audit.

## Troubleshooting
- Agent contradicts earlier sessions: check that consolidation merged duplicates and decayed stale items.
- Deleted data still influences answers: summaries or embeddings survived; purge by `user_id` in every store.
- Quality dropped after adding memory: shrink the memory budget and raise the importance threshold.
