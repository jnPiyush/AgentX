---
name: "infra-governance"
description: 'Enforce infrastructure invariants in Terraform, Bicep or ARM before apply; use when writing or reviewing IaC, when a stack disables auth or encryption, or when resource names drift.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-08-06"
  updated: "2026-08-06"
compatibility:
  providers: ["azure", "aws", "gcp"]
  frameworks: ["terraform", "bicep", "arm"]
  platforms: ["windows", "linux", "macos"]
  agents: ["architect", "devops", "engineer", "reviewer"]
---

# Infrastructure Governance

## When to Use
- Writing, generating or reviewing Terraform, Bicep or ARM before it is applied.
- A stack turns off a default protection (auth, encryption, network isolation).
- Resource names are inconsistent across modules.

## Why This Is a Skill
Linters check syntax; this checks intent. Disabling a capability creates an obligation
(for example key auth off -> managed identity plus role assignment). The rule catalog,
scanner and naming resolver catch the missing companion while it is still text.

## Prerequisites
PowerShell 7 and a local directory of IaC source. The scanner never authenticates to a
cloud or inspects deployed resources.

## Decision Guide
- Disabling a capability -> add the companion in the same deployment unit (IG-01).
- Need a secret -> reference a secret store, never a literal (IG-02).
- Crossing modules -> consume an output, never an absolute id (IG-03).
- Naming a resource -> `resolve-resource-name.ps1` (IG-07).
- Genuine exception -> `# governance-exception` with owner, reason and exit condition.

## Core Rules
- Blocking: IG-01 auth off without identity + role binding; IG-02 hardcoded secret; IG-03 hardcoded cross-module ref; IG-04 secret in unmasked output; IG-05 encryption/TLS disabled or downgraded.
- Advisory: IG-06 public access without rationale; IG-07 name not from resolver; IG-08 unpinned provider/module; IG-09 billable component without cost envelope; IG-10 runtime service without diagnostics.
- Scan the whole deployment unit; identity, network and diagnostics may live in other files.
- Findings are heuristic evidence, not compliance proof; never weaken a rule to force a pass.

## Workflow
1. Read the ADR, deployment boundaries and provider constraints.
2. Generate IaC applying the rules; resolve names:
   `pwsh .github/skills/architecture/infra-governance/scripts/resolve-resource-name.ps1 -Workload agentx -Component api -Environment dev -Region eastus -ResourceType rg` -> `rg-agentx-api-dev-eus`
3. Scan: `pwsh .github/skills/architecture/infra-governance/scripts/check-infra-governance.ps1 -Path infra` (`-Format text|json`).
4. Triage each finding against the catalog; fix or record a bounded exception.
5. Gate: rerun with `-FailOnBlocking` and attach the clean result to handoff.

## Checklist
- [ ] `-FailOnBlocking` run exits 0.
- [ ] Every advisory fixed or excepted with a reason and exit condition.
- [ ] Names come from the resolver; billable components have a cost envelope (IG-09).

## Pitfalls
- Scanning one file; copying resolved names or IDs instead of using outputs.
- Treating a clean scan as deployment authorization.

## Troubleshooting
- Exit codes: 0 clean or advisory-only, 1 blocking findings with `-FailOnBlocking`, 2 bad invocation or path not found.
- IG-01 fires but the role binding lives elsewhere -> widen `-Path` or record a `governance-exception`.
- Suspected false positive -> confirm against the file before acting.

## References
- [references/rule-catalog.md](references/rule-catalog.md) - detection logic and safe-pattern exemptions
- [references/naming-and-topologies.md](references/naming-and-topologies.md) - naming limits and topologies
- [assets/workload-topologies.json](assets/workload-topologies.json) - starting topologies (design inputs, not IaC; scan the generated code)
- [scripts/check-infra-governance.ps1](scripts/check-infra-governance.ps1) - scanner
- [scripts/resolve-resource-name.ps1](scripts/resolve-resource-name.ps1) - naming resolver
