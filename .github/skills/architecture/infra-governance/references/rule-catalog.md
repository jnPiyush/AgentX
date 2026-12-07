# Governance Rule Catalog

Rules IG-01 to IG-10 applied by
[check-infra-governance.ps1](../scripts/check-infra-governance.ps1).
`Blocking` fails the gate under `-FailOnBlocking`; `Advisory` reports only.
Detection is text-based: confirm each finding against the file.

## Blocking Rules

| ID | Check (trigger) | Fix |
|----|-----------------|-----|
| IG-01 | Key/password auth disabled (`local_auth_enabled = false`, `disableLocalAuth: true`, `shared_access_key_enabled = false`, ARM `allowSharedKeyAccess: false`) and the scanned deployment unit has no role assignment linking a managed identity to that target | Add a managed identity to the consumer plus a least-privilege role assignment on the target, in the same deployment unit |
| IG-02 | Literal value assigned to a `password`, `secret`, `connection_string`, `access_key` or `client_secret` field (the assigned value is evaluated, not surrounding lines). Exempt: variable, parameter, secret-store or data-source references; placeholders `REPLACE`, `EXAMPLE`, `CHANGEME`, `xxx`, `***` | Reference a secret store or inject a secure parameter at deploy time |
| IG-03 | String literal with an absolute resource path such as `/subscriptions/<guid>/...` | Consume the producing module's output or a remote-state/parameter reference |
| IG-04 | Output named with `secret`, `password`, `key`, `token` or `connection` lacking Terraform `sensitive = true`, Bicep `@secure()`, or ARM `secureString`/`secureObject` | Stop exporting it (preferred; consumers read the secret store) or mark it sensitive |
| IG-05 | Transport/storage encryption set to `false`, or minimum TLS below 1.2 | Restore the secure default and fix the client |

## Advisory Rules

| ID | Check (trigger) | Fix |
|----|-----------------|-----|
| IG-06 | `public_network_access_enabled = true` with no adjacent `# rationale` or `// rationale` comment | Write the rationale next to the setting, or disable public access |
| IG-07 | Reviewer-applied: name differs from the resolver output for the same inputs | Generate with [resolve-resource-name.ps1](../scripts/resolve-resource-name.ps1) |
| IG-08 | Provider/module version constraint `>=`, `~> 0` or `*` | Pin an exact version |
| IG-09 | Known billable resource declaration and no cost model/envelope reference in the deployment unit (outputs and comments that only mention a type do not count) | Add it to the cost model and rerun the estimator ([cost-analysis](../../cost-analysis/SKILL.md)) |
| IG-10 | Web app, container app or function app declaration with no diagnostic settings, log workspace or app telemetry in the deployment unit | Wire a log sink before deploy |

## Recording Exceptions

```hcl
# governance-exception: legacy client cannot negotiate TLS 1.2; removed when client v3 ships (#412)
min_tls_version = "1.1"
```

An exception needs a reason and an exit condition; reviewers reject one without them.
Never edit a rule pattern to make a scan pass.

## See Also

- [SKILL.md](../SKILL.md)
- [Naming and Topologies](naming-and-topologies.md)
- [Security](../../security/SKILL.md)
