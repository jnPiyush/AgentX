# Pattern: Memory Systems

| Type | Persistence | Storage | Holds |
|---|---|---|---|
| Short-term | Session | Redis / in-memory | Conversation history, immediate context |
| Long-term | Indefinite | Cosmos DB / SQL | User preferences, learned facts |
| Working | Task | Agent state | Plan steps, reasoning scratchpad |

## Short-term (conversation history)

```json
{
  "session_id": "sess_123",
  "messages": [{"role": "user", "content": "..."}, {"role": "assistant", "content": "..."}],
  "window_strategy": "sliding_window_summary",
  "max_tokens": 4000
}
```

When history exceeds the threshold: summarize the oldest 50% of messages into the system message
and keep the newest 50% raw.

## Long-term (entity store, Cosmos DB NoSQL)

```json
{
  "user_id": "user_456",
  "facts": [{"key": "programming_language", "value": "python", "confidence": 0.9, "source_message_id": "msg_88"}],
  "preferences": {"tone": "concise", "theme": "dark"}
}
```

Per interaction: append the pair to short-term history, extract facts in a background task and
upsert them with `confidence` and `source_message_id`; build context from recent history (k=10)
plus relevant profile facts.
