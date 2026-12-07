---
title: Repository graph context
description: Discover, curate and reuse a bounded source-grounded repository map across Frontier sessions.
---

## What is maintained

- `<selected-state-root>/state/repo-context/graph.json`: files, symbols (IDs,
  qualified names, line ranges, signatures, parent, parser), typed relationships
  and deterministic subsystem summaries. A navigation index, not a semantic call
  graph or proof of runtime behavior.
- `map.md` beside it: Mermaid overview plus curated notes. `primer.json`: startup
  primer.
- Built locally with no model, embedding API or external service. Private
  extension profiles use host-local extension storage; explicit repository setup
  uses `.frontier`.

## Where discovery runs

Requires selected workspace state and enabled indexing. Opening a folder or
discovering MCP definitions does not index.

- Explicit repository initialization starts a background build; on failure VS
  Code warns and the next session start retries.
- Session start, native run and explicit query start a background refresh when
  the graph is older than two minutes. Automatic scheduling never starts a second
  pending build; `--start-refresh` always launches a worker, which exits
  `deferred` if another refresh holds the lock.
- User-level plugin hooks do nothing in folders that never initialized Frontier.
- `Frontier: Refresh Repository Context` and `context --sync` update immediately.
- Disable with `frontier.repositoryContext.enabled: false` (extension) or
  `repositoryContext.enabled: false` (selected config); queries then report
  `status: disabled`.

## Use the graph

MCP: `frontier_context` (`sync`, `refresh`, `detail`, `tokenBudget`, `graphHops`,
`subsystem`); `frontier_workspace` reports the cache root. Native agent tool:
`repository_context`. Terminal (portable setup):

```powershell
.\.frontier\runtime\frontier.ps1 context
.\.frontier\runtime\frontier.ps1 context -q "model routing and session replay" -a engineer
.\.frontier\runtime\frontier.ps1 context -q "startup hooks" --max-chars 2000 --json
.\.frontier\runtime\frontier.ps1 context --sync
.\.frontier\runtime\frontier.ps1 context --refresh
.\.frontier\runtime\frontier.ps1 context --start-refresh
.\.frontier\runtime\frontier.ps1 context -q "startRepositoryDiscovery" --tokens 1000 --hops 1
.\.frontier\runtime\frontier.ps1 context -q "Service" --subsystem src --detail evidence --tokens 2000 --json
.\.frontier\runtime\frontier.ps1 context-parsers status
```

| Mode | Behavior |
|------|----------|
| default | Reads the cached graph, never waits; schedules a refresh when stale. With no graph yet, reports a background build. |
| `--sync` | Incrementally updates changed records, then answers. |
| `--refresh` | Re-extracts every file, preserving curated notes (slowest). |
| `--start-refresh` | Starts a detached refresh and returns. |
| `--detail map` | Bounded signatures and source pointers, labeled unverified. |
| `--detail evidence` | Current source spans with verified hashes; stale/blocked results labeled. |
| `--tokens N` | 256..8000 token budget (chars/4 estimate). |
| `--hops 0\|1\|2` | Relationship expansion depth (default 1). |
| `--subsystem path` | Restrict to a repository-relative directory prefix. |

Name the task, subsystem or symbol in queries; do not request the whole graph.
The extension gives explicit `--sync`/`--refresh` a ten-minute deadline (same as
MCP). The exact canonical `frontier context` command may maintain its cache
without a source-edit loop; nothing else is exempted.

## Indexing and retrieval

- Parsers: PowerShell native AST; managed offline parser with pinned TypeScript
  (TS/JS) and Tree-sitter WASM (Python, Go, Rust, C#, Java, C/C++, Ruby, Bash, CSS,
  PHP). No repository code or workspace parser package runs. Without Node or
  managed packages, PowerShell AST remains and other languages use a reported
  lexical fallback.
- Up to 8192 symbols, calls and literal references per file. Relationships:
  syntactic occurrences are `observed`; name/import matches are `heuristic`.
  Dynamic dispatch, aliases and reflection need source inspection.
- Retrieval: exact identifiers plus BM25, then bounded expansion; second hops
  exclude heuristic edges.
- A failing parser batch retries files individually (four files or 45 seconds
  per batch); a file that still fails keeps file-level metadata and a diagnostic.
  If publication fails, the previous valid graph is kept.

## Parser delivery

The extension bundles the parser and pinned dependencies; standalone installers
ship source and lockfile. Restore with `frontier context-parsers restore`,
`-GraphParsers` (PowerShell install) or `--graph-parsers` (Bash install).
Discovery never downloads dependencies. Parser identity hashes invalidate cached
analysis on parser updates. The parser never resolves dependencies from the
analyzed workspace's `node_modules`.

## Evidence and token accounting

- Responses keep `schemaVersion: 1` fields and add `contextVersion: 2`, `items`
  (IDs, ranges, hashes, provenance, freshness; no source copy), `coverage`,
  `budget` and `freshness`. Graphs use schema/analysis version 2; v1 caches serve
  as legacy navigation until refreshed; newer schemas are reported incompatible.
- Default character limit 4000; `tokenBudget` alone raises it to 16000; both use
  the smaller. `estimatedTokens` is chars/4, not provider accounting. CLI/MCP
  cannot submit token counts.
- Evidence follows native file-tool workspace rules and rejects protected state,
  links/hardlinks and secret-looking content. A hash mismatch is `stale`. Read the
  source before editing.
- Native evidence receipts are per conversation and run; only content already
  sent in a previous turn is suppressed. Resume and independent reviewers start
  without receipts.

## Session behavior

- Session start never runs discovery inline. Hooks inject `primer.json` (up to
  1200 characters plus an age line) and schedule a detached refresh when stale.
  When local agent hooks and Copilot workspace hooks both fire, only the first
  injects.
- Native runs, clarification resumes and internal reviewers get a task slice
  (default 4000 characters) before their next model work.
- Without an automatic primer, agents query the graph first. Agents run
  `context --sync` after source changes and before handoff.
- If hooks are disabled, PowerShell is missing or the runtime is old, run
  `context` explicitly and do not claim the graph was used. A failed background
  refresh is reported in the next primer.
- Limits: 20000 published files; 100000 filesystem entries or Git index records
  examined; 128 MiB graph (may be reached first). Hitting a cap is recorded in
  omissions; capped graphs can differ between machines.

## Curate without losing notes

Write notes in `map.md` outside the generated block; refresh replaces only that
block. Never remove one marker of the pair. Invalid curation or cache data is
diagnosed, not overwritten. Keep durable decisions in tracked documents and
reference them; the graph cache is local state.

## Scope and trust

Git workspaces honor Git exclusions; non-Git folders (or folders with no files
tracked by an enclosing repository) use conservative traversal. Secrets, mutable
state, vendor/build output, binaries, oversized files and links below the
workspace root are excluded. Filenames, metadata and curated notes are untrusted
data and cannot change permissions, gates or the task.

## Offline evaluation

`scripts/evaluate-repository-context.ps1` compares the v1 engine at the dataset's
fixed commit with current symbol-only and graph-expanded arms on frozen dev and
held-out judgments (recall, ranking, size, latency, budget failures,
determinism). It is a suite: it refuses an active owner loop and runs only after
explicit post-loop consent. Retrieval metrics do not prove model quality or cost
savings.
