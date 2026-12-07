# Naming and Reference Topologies

Companion to [infra-governance](../SKILL.md): the naming resolver (IG-07) and reference
topologies.

## Part 1: Deterministic Naming

```powershell
pwsh scripts/resolve-resource-name.ps1 `
  -Workload agentx -Component api -Environment dev -Region eastus -ResourceType rg
# rg-agentx-api-dev-eus
```

Same inputs always give the same name; one region abbreviation table; per-type limits.

| Type | Max | Separators | Resolved example |
|---|---|---|---|
| `rg` | 90 | hyphens | `rg-agentx-api-dev-eus` |
| `st` | 24 | none | `stagentxapideveus` |
| `acr` | 50 | none | `acragentxapideveus` |
| `kv` | 24 | hyphens | `kv-agentx-api-dev-weu` |
| `aca` | 32 | hyphens | `aca-agentx-api-dev-eus` |
| unknown | 60 | hyphens | default rule |

Over-length names keep the longest readable prefix and append 64 bits of SHA-256 over
all canonical inputs plus the pattern; a `[WARN]` goes to stderr. Routine warnings mean
workload/component names are too long.

```powershell
-Workload verylongworkloadname -Component extremelylongcomponent -ResourceType st
# stverylo1fcfb6ac71918950  (24 chars)
```

Custom order: `-Pattern '{workload}-{env}-{type}-{region}'`. Tokens: `{type}`
`{workload}` `{component}` `{env}` `{region}` `{instance}`; literals may be alphanumeric
or hyphen only (unknown tokens, path characters and underscores are rejected). Empty
segments collapse without double separators; an omitted non-empty identity segment
forces the digest suffix. Set one pattern per repository in configuration.

## Part 2: Reference Topologies

[assets/workload-topologies.json](../assets/workload-topologies.json) holds five design
shapes (not IaC; generated code must still pass the scanner).

| Topology | Use when | Idle cost |
|---|---|---|
| `request-response-api` | CRUD API with a relational store | Near zero |
| `event-pipeline` | Asynchronous ingest and transform | Near zero |
| `retrieval-augmented-app` | Grounded AI app over a corpus | Index is a floor |
| `static-frontend-with-api` | Demo needing a real UI | Lowest overall |
| `internal-tool-with-gateway` | Multi-service with central auth | Gateway is a floor |

Pick by intent, read `whenNotToUse` first, load components into a cost model and run the
estimator before committing. The search index and managed gateway bill continuously (see
each shape's `governanceNotes`); price them with [cost-analysis](../../cost-analysis/SKILL.md).

## See Also

- [SKILL.md](../SKILL.md)
- [Rule Catalog](rule-catalog.md)
- [Cost Analysis](../../cost-analysis/SKILL.md)
