---
name: "security-roles"
description: 'Author Dataverse security roles and field security profiles in an unpacked solution; use when defining or reviewing least-privilege table and column access for an app.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-30"
compatibility:
  surfaces: ["power-platform-builder", "low-code-builder", "agent-x", "engineer"]
  platforms: ["power-platform", "dataverse", "security"]
---

# Dataverse Security Roles

## When to Use
- Defining who can read or write each table for an app, adding a persona role, or reviewing over-grants.

## Why This Is a Skill
Pins role XML, privilege naming and depth values that every surface (model-driven, canvas, flows, plugins, portals) honors.

## Prerequisites
- `pac` CLI for local `pac solution pack`. Assigning roles to test users is maker-run.

## Decision Guide
- Own and shared records: `Basic` (User). User's business unit: `Local`. BU plus child BUs: `Deep`. All records: `Global` (Organization), only with justification.
- Cross-BU sharing: owner or access teams, not Global depth. Sensitive column: field security profile.
- Portal visitors: web roles in [power-pages](../power-pages/SKILL.md).

## Core Rules
- Layout: `src/Roles/<rolename>/<rolename>.xml` and `src/FieldSecurityProfiles/<name>.xml`.
- XML: `<Role><RoleName>Issue Contributor</RoleName><RolePrivileges><RolePrivilege name="prvCreateagx_issue" level="Basic" />...</RolePrivileges></Role>`.
- Privilege name `prv<Action><tablelogicalname>`; actions Create, Read, Write, Delete, Append, AppendTo, Assign, Share; `level` is `Basic|Local|Deep|Global`.
- Relating records (notes, child rows) needs both Append and AppendTo.
- Secured column: `IsSecured=true` in Entity.xml plus a profile granting Read/Update/Create; table Read does not reveal it.
- Compose small per-persona roles; users can hold several. Keep the BU tree shallow.

## Workflow
1. List personas and their per-table actions.
2. Start every privilege at `Basic`; raise only with a stated reason.
3. Emit role XML and field security profiles; run `pac solution pack` locally.
4. Give the maker a test-user check: exactly the intended access, no more.

## Checklist
- No unjustified `Global`; Append and AppendTo paired; every secured column has a profile.

## Pitfalls
- One mega-role for all personas.

## Troubleshooting
- Relating records fails silently: add the missing Append or AppendTo.
- Nobody, including makers, sees a column: it is secured without a profile grant.
- Import dependency error: the role references a table outside the solution.
