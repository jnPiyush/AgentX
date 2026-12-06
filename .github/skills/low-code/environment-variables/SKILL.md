---
name: "environment-variables"
description: 'Author environment variables and connection references in an unpacked Power Platform solution; use when a value, secret or connection differs across dev, test and prod.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-30"
compatibility:
  surfaces: ["power-platform-builder", "low-code-builder", "agent-x", "engineer"]
  platforms: ["power-platform", "dataverse", "alm"]
---

# Environment Variables and Connection References

## When to Use
- Any value that differs per environment: API base URLs, IDs, feature flags, secrets.
- Decoupling flows from concrete connections, or reviewing a solution for hardcoded values.

## Why This Is a Skill
Pins the definition, value and connection reference folders and the Key Vault secret pattern that make one solution portable.

## Prerequisites
- `pac` CLI for local `pac solution pack`. Values and connection mapping are set at import, by the maker.

## Decision Guide
- URL, ID or flag: String, Number or Boolean. Structured config: JSON.
- Per-environment connector data source: Data Source. Credential or key: Secret (Azure Key Vault).
- Any connector used by a flow: connection reference.

## Core Rules
- Definition: `src/environmentvariabledefinitions/<prefix>_<name>/environmentvariabledefinition.xml` (schema name, type, default value). Ship the definition plus a default.
- Current value: `src/environmentvariablevalues/...`; usually not shipped to prod, set on import.
- Secret type ships only the Key Vault reference (vault name + secret name), never the secret; grant the environment identity GET on the secret.
- Connection reference: `src/connectionreferences/<prefix>_<name>/connectionreference.xml` (logical name, connector id); the admin maps it to a real connection on import.
- Flows and apps read the variable, never a literal; every flow connector binding goes through a connection reference.

## Workflow
1. List every environment-specific value and connector.
2. Emit definitions with defaults, and connection references.
3. Replace literals in flows and apps with variable and reference lookups.
4. Run `pac solution pack` locally; give the maker the import and mapping steps.

## Checklist
- No hardcoded URLs, IDs or secrets in flow or app definitions.
- No production current values in the solution; secrets are Key Vault references.

## Pitfalls
- Embedded connections instead of connection references: import binding fails.

## Troubleshooting
- Flow breaks after import: map its connection references and set missing current values.
- Import does not prompt for a value: the definition is missing or a current value was shipped.
