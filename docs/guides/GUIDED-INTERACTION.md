---
title: Guided interaction
description: The shared inspect, clarify, plan, approve and report contract for Frontier tasks.
---

The rules are in `.github/AGENT-PROTOCOL.md` section "0. Guided Interaction"
(consequential questions only, short plan, explicit approval per plan revision;
silence, dismissal, timeout or a clarification answer is never approval; one
parent owns the conversation). This guide covers how surfaces implement it.

## Native `frontier run`

Guided by default. Before approval it allows bounded read-only discovery and
exposes `request_user_input`, `propose_plan` and `report_progress`; the runtime
assigns plan versions, milestone IDs and hashes. A proposal or question suspends
the run with durable pending state; later tool calls in that batch are declined,
not replayed. A plain final reply cannot bypass the plan.

| Exit | Meaning |
| --- | --- |
| 0 | Execution finished; independent review and test gates are not implied |
| 1 | Error, incomplete work or failed verification |
| 2 | Existing session awaits user input |
| 3 | Candidate awaits owner review or verification |
| 4 | Task cancelled; history preserved |

`frontier` is the workspace's `.frontier/runtime/frontier.ps1` launcher:

```powershell
frontier run engineer "Implement the agreed fixture change"
frontier run --session-info '<session-id>' --json
frontier run --resume-session '<session-id>' --input-id '<input-id>' --input-decision approve --plan-version 1 --plan-digest '<sha256>'
frontier run --resume-session '<session-id>' --input-id '<input-id>' --input-decision revise --plan-version 1 --plan-digest '<sha256>' --clarification-response "Keep the existing API"
frontier run --resume-session '<session-id>' --input-id '<input-id>' --input-decision answer --clarification-response "Use the existing API"
frontier run --resume-session '<session-id>' --input-id '<input-id>' --input-decision cancel
```

- Use IDs and hashes from the current pending record. Approval with edits is
  rejected: revise, then approve the new version. A consequential new question
  removes the old approval.
- Interrupted authorized run: inspect its effects, then `--input-decision
  continue` (or `cancel`) with the current plan version and hash, no input ID.
  Missing tool results are marked unknown, never replayed.
- Sessions are bound to workspace, role, engine, provider, model and permissions,
  locked while running and capped at 32 MB; stale, corrupt or cross-workspace
  records fail explicitly. A finished run cannot reuse an approval.
- After a plan is recorded, model failures never move authorization to a fallback
  model: cancel and start a new task. Per-run iteration and token budgets survive
  resume; omitting `--max` does not reset a smaller limit to 30.

`frontier run engineer "Approved scope" --interaction autonomous` records caller
preauthorization, not a user-approved plan; required questions still pause.
`watch --execute` and `sprint` pause on pending input unless given `--autonomous`
(`ship` has no such flag). Neither waives role permissions, budgets, quality
review or test consent.

## Surfaces

| Surface | Interaction support |
| --- | --- |
| Native Copilot/direct API runner | Enforced plan state, guarded writes, durable input and progress |
| Frontier VS Code chat | Plan display, explicit approve/revise/cancel replies, stale-input checks, streamed milestones |
| MCP `frontier_run` / `frontier_resume` | Client form elicitation when supported; otherwise durable pending state and CLI continuation |
| Direct Copilot/Claude/Cursor role invocation | Conversational guidance only; Frontier does not enforce approval on host-owned tools |
| Native Claude Code bridge | Text-only; no guided tool execution and no provider fallback |
| HydraFusion candidates | Explicit bounded automation authorization; no guided plan transfer |

MCP form acceptance alone is not plan approval. Host confirmation is trusted
client input, not proof of a human. Milestone evidence is agent-reported; run
completion does not close the quality loop, approve review or show that deferred
suites passed.
