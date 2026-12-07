---
name: "iterative-retrieval"
description: 'Progressive scope, probe, filter, read and cite loop for subagents with tight context budgets. Use when delegating research, code reading or document Q and A that must return cited evidence.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-17"
  updated: "2026-05-30"
compatibility:
  frameworks: ["frontier", "copilot", "claude-code"]
---

# Iterative Retrieval for Subagents

## When to Use
- A subagent must read large files, long docs or many search hits and return a short, cited answer.
- One search query would miss evidence, or a one-shot context dump would overflow the subagent.
- Not for single-file reads, filename-only questions, or content the parent already holds.

## Why This Is a Skill
- Defines the Frontier delegation contract: fixed budgets, a 70% read stop, mandatory citations and open questions, and requery rules that avoid re-reading.

## Prerequisites
No prerequisites.

## Decision Guide
- Parent says "you missed X" -> add X to probe terms; rerun the probe with previous candidates as the negative set.
- "Go deeper on file Y" -> skip the probe; read Y with a wider line range.
- "Anything else?" -> rerun the probe with synonyms; mark `coverage: partial` if budget runs out.
- Retrieval over a vector store instead of files -> pair with `cognitive-architecture`.

## Core Rules
- Parent MUST give: a specific question, in/out scope, budget (turns, read size; default 6 turns), and output shape (answer + citations + open questions).
- Subagent MUST stop reading at 70% of the read budget (bytes, not turns); the last 30% is reserved for one requery.
- One citation (path + line range) per significant claim; uncited claims are dropped or marked `unverified`.
- The open-questions list is mandatory: it states what was not read.
- Parent treats `unverified` as unverified, uses open questions to decide on a requery, and never silently widens scope.
- A requery never re-reads the same files.

## Workflow
1. Scope: restate the question, list in/out of scope, declare the budget.
2. Probe: one cheap high-recall regex/glob search; read filenames and one-line previews only.
3. Filter: drop tests, mocks, vendor code and docs unless asked; keep the top 3-5.
4. Read: line-ranged reads of matched regions only.
5. Synthesize: short answer, one citation per claim, open questions last.

## Checklist
- [ ] Every non-trivial claim cited
- [ ] Open-questions list present and honest
- [ ] Read budget respected; no out-of-scope reads
- [ ] Partial coverage stated, not hidden

## Pitfalls
- Reading every probe hit before filtering.
- Unscoped asks like "summarize the codebase".
- Re-delegating the same question without refining it.

## Troubleshooting
- Budget hit before an answer: narrow the scope or split the question, return `coverage: partial` with open questions.
- Parent cannot verify the answer: citations missing; re-read only the cited ranges and add path:line.
- Probe returns too many hits: tighten the regex or glob, exclude tests and vendor paths.
