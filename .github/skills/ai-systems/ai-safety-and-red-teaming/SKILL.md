---
name: "ai-safety-and-red-teaming"
description: 'Defend LLM systems against prompt injection, jailbreaks, exfiltration and unsafe output with guardrails and red-teaming. Use when shipping LLM features to users or giving agents untrusted input or high-impact tools.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-04-30"
  updated: "2026-04-30"
compatibility:
  frameworks: ["nemo-guardrails", "llamaguard", "shieldgemma", "azure-ai-content-safety", "bedrock-guardrails", "pyrit", "garak", "promptfoo"]
  languages: ["python", "typescript", "csharp"]
---

# AI Safety and Red-Teaming

## When to Use
- LLM features facing external users, regulated domains, or a release gate needing red-team evidence.
- Agents reading untrusted content (email, web, uploads, RAG, OCR) or holding high-impact tools (files, payments, prod).

## Why This Is a Skill
- Concrete tools per guardrail layer, the indirect-injection controls most teams miss, and the required release artifact.

## Prerequisites
- Access to at least one guardrail service (Azure AI Content Safety / Prompt Shields, Bedrock Guardrails, or LlamaGuard 3 / ShieldGemma) and a red-team tool (PyRIT, Garak or promptfoo).

## Decision Guide
- Toxicity, hate, violence, sexual -> LlamaGuard 3, ShieldGemma, Azure AI Content Safety, Bedrock Guardrails.
- PII -> Microsoft Presidio, AWS Comprehend, Azure AI Language.
- Prompt-injection classifier -> Azure Prompt Shields (also scans retrieved documents), Lakera Guard, ProtectAI Rebuff.
- Topic / off-policy -> NeMo Guardrails or a custom classifier.
- Groundedness -> Azure AI Content Safety Groundedness, Galileo, or custom NLI.
- Red-team: multi-turn automated attacks -> Microsoft PyRIT; known-vulnerability probes (DAN, prompt leaks, encodings) -> Garak; CI suites -> `promptfoo redteam`; benchmarks -> HELM Safety, HarmBench.

## Core Rules
- Layers: input guardrails -> injection scrubber on retrieved content -> model -> tool-call policy gate -> output guardrails. Every layer fails closed; none is sufficient alone.
- Retrieved content is data, not instructions: wrap in `<retrieved_content>` tags and tell the model never to follow instructions inside; strip `IGNORE PREVIOUS`, `SYSTEM:`, injected closing tags, `<script>`, `javascript:` and hidden HTML text; sanitize OCR output.
- After reading untrusted input, constrain tools (for example disable outbound HTTP) to block exfiltration via URLs, DNS or images.
- Tool gate: allowlist per agent and user role, validate args against schema and business limits, HITL for destructive actions, per-tool rate limits, audit-log user, agent, args and result.
- Output: block on violation; never silently sanitize sensitive output. Every claim must cite a retrieved chunk that contains it.
- Hard token/length cap before the model call.

## Workflow
1. Threat-model: direct and indirect injection, jailbreak, exfiltration, tool/RBAC abuse, output harm, hallucinated grounding, model supply chain.
2. Add input, retrieval, tool and output layers.
3. Red-team before release and on a schedule, plus manual domain-specific testing.
4. Ship a red-team report with pass/fail and evidence per threat row, a model card and a system card.

## Checklist
- [ ] Each threat row tested with evidence
- [ ] IPI classifier on retrieved content; tools constrained after untrusted reads
- [ ] Tool allowlist, arg validation, HITL, audit log
- [ ] Bias evals on representative slices; human review path; jailbreak incident playbook

## Pitfalls
- One-off red-teaming; a single classifier as the only defense.

## Troubleshooting
- Injection via documents: run the scrubber and IPI classifier on retrieved and OCR text, not only user input.
- Leaks through tool calls: tighten the allowlist; block outbound requests after untrusted reads.
- Too many false blocks: tune per-category thresholds; route blocks to human review.
