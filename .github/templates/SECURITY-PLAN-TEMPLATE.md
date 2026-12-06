---
inputs:
  project_name:
    description: "Name of the project or system"
    required: true
    default: ""
  author:
    description: "Document author"
    required: false
    default: "Security Architect"
  date:
    description: "Creation date (YYYY-MM-DD)"
    required: false
    default: "${current_date}"
---

# Security Plan: ${project_name}

**Status**: Draft | Review | Approved
**Author**: ${author}
**Date**: ${date}
**Classification**: {Public | Internal | Confidential}

> Diagrams: Mermaid by default; other formats only when Mermaid cannot express it, a Visio round-trip is required, or the user asks, with the reason in a header comment ([diagram-as-code](../skills/diagrams/diagram-as-code/SKILL.md)).

## Table of Contents

{Links to the sections below; sections 8 and 9 only if applicable.}

## 1. Security Overview

{System being secured, 2-3 sentences.}

| Objective | Priority | Requirement |
|-----------|----------|-------------|
| Confidentiality | {High/Med/Low} | {...} |
| Integrity | {High/Med/Low} | {...} |
| Availability | {High/Med/Low} | {...} |

```mermaid
flowchart LR
    subgraph Public["Trust boundary: Internet"]
        GW["{Gateway / WAF}"]
    end
    subgraph App["Trust boundary: App tier"]
        API["{Service}"]
    end
    subgraph Data["Trust boundary: Data tier"]
        DB[("{Store}")]
    end
    GW --> API --> DB
```

## 2. Threat Model

| STRIDE | Threat | Likelihood | Impact | Mitigation | Status |
|--------|--------|------------|--------|------------|--------|
| Spoofing | {...} | {L/M/H} | {L/M/H} | {...} | {Open/Mitigated} |
| Tampering | | | | | |
| Repudiation | | | | | |
| Information disclosure | | | | | |
| Denial of service | | | | | |
| Elevation of privilege | | | | | |

Risk register columns: ID, risk, probability (1-5), impact (1-5), score (P x I), owner, mitigation, target date.

## 3. Authentication & Authorization

| Component | Method | Provider |
|-----------|--------|----------|
| User-facing app | {OIDC / OAuth 2.0 / SAML} | {Entra ID / ...} |
| API | {JWT / mTLS / API key} | {...} |
| Service-to-service | {Managed Identity / client credentials} | {...} |

Authorization: {RBAC / ABAC}, least privilege, documented permission boundaries. Roles table: role, permissions, assignment.

## 4. Data Protection

| Data type | Classification | Encryption at rest | Encryption in transit |
|-----------|----------------|--------------------|-----------------------|
| {type} | {Public / Internal / Confidential / Secret} | {AES-256} | {TLS 1.2+} |

Keys in Azure Key Vault (HSM-backed), rotated every {90/180/365} days; HTTPS only.

## 5. Network Security

{VNet subnet isolation, NSGs deny-all by default, Private Endpoints for PaaS, WAF for internet-facing services, DDoS protection.}

| Source | Destination | Port | Protocol | Purpose |
|--------|-------------|------|----------|---------|
| Internet | WAF/LB | 443 | HTTPS | User traffic |

## 6. Secrets Management

| Secret | Storage | Rotation | Access method |
|--------|---------|----------|---------------|
| {secret} | Key Vault | {days / auto-renew} | Managed Identity |

- MUST NOT hardcode secrets or keep them in plain environment variables (use Key Vault references)
- MUST use Managed Identity for Azure service authentication
- MUST enable secret scanning in CI/CD and audit secret access via Key Vault diagnostics

## 7. Monitoring & Incident Response

| Signal | Tool | Alert threshold | Response |
|--------|------|-----------------|----------|
| {failed logins / privilege escalation / off-hours secret access / critical CVE} | {...} | {...} | {...} |

Incident response: detect -> triage (P0-P3) -> contain -> eradicate (patch, rotate credentials) -> recover -> post-mortem.

## 8. GenAI & LLM Security (if applicable)

Include when the system uses LLMs, agents or GenAI inference.

| OWASP LLM Top 10 (2025) | Applicable | Mitigation | Status |
|-------------------------|------------|------------|--------|
| LLM01 Prompt Injection | | | |
| LLM02 Sensitive Information Disclosure | | | |
| LLM03 Supply Chain | | | |
| LLM04 Data and Model Poisoning | | | |
| LLM05 Improper Output Handling | | | |
| LLM06 Excessive Agency | | | |
| LLM07 System Prompt Leakage | | | |
| LLM08 Vector and Embedding Weaknesses | | | |
| LLM09 Misinformation | | | |
| LLM10 Unbounded Consumption | | | |

- Prompt injection defense layers: input filter -> system prompt hardening -> model -> output schema validation -> confirmation gate for destructive actions
- Guardrails (type, trigger, action): {topic boundary, PII redaction, content safety, token budget, groundedness check}

## 9. MCP Security (if applicable)

Include when the system exposes an MCP Server or MCP App. Skill: `.github/skills/ai-systems/mcp-server-development/SKILL.md`.

| Control | Implementation | Status |
|---------|----------------|--------|
| Tool input JSON Schema validation | | |
| Path sandboxing (no traversal) | | |
| SSRF prevention (URL allowlist) | | |
| Rate limit per session | | |
| Authentication (OAuth / API key / none for stdio) | | |
| TLS 1.2+ for SSE/HTTP transport | | |
| Audit log of tool calls; no internals in errors | | |
| Confirmation gate for write/delete tools | | |

## 10. Compliance

- [ ] OWASP Top 10 (current edition) and OWASP LLM Top 10 (if AI) reviewed
- [ ] Azure Well-Architected Security pillar
- [ ] {GDPR / HIPAA / SOC 2 / PCI-DSS}: data residency, right to deletion, audit logging, data processing agreements

## 11. Security Checklist

- [ ] Pre-deployment: sections 2-7 complete, dependency scan passed, security code review done, pen test scheduled if needed
- [ ] GenAI (if applicable): section 8 assessed, injection defenses tested, PII filtering verified, model version pinned with eval baseline, token budgets and fallback model set
- [ ] MCP (if applicable): section 9 controls tested
- [ ] Post-deployment: alerts test-fired, incident plan tested, quarterly access reviews, secret rotation verified

## Appendix A: OWASP Threat Modeling, MITRE ATT&CK, and NIST CSF (v8.4.43+)

Optional: DFD with trust boundaries; entry points (protocol, auth, authz, rate limit, validation) and exit points (destination, data class, encryption, logged); trust levels T0 anonymous to T4 break-glass; threat tree per critical asset; MITRE ATT&CK mapping (tactic, technique ID, detection, owner); NIST CSF 2.0 coverage (GV, ID, PR, DE, RS, RC); STRIDE per DFD element.

## Appendix B: Rich Visual Diagrams (v8.4.43+)

Optional Mermaid diagrams (incident response sequence, threat mindmap, data-flow sankey, control coverage).
