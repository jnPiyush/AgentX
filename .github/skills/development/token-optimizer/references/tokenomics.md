# Tokenomics Reference

Contract for the [token-optimizer](../SKILL.md) skill.

## Command

```powershell
pwsh scripts/budget.ps1 -File request.json -Json
```

Offline, deterministic, read-only, caller-evidence-driven: no provider requests, live
prices, text token estimation, or billing enforcement.

Exit codes: `0` valid, no blocking failure; `1` valid but blocked (exceeded cap, a
configured cap whose full total is unknown, missing required capability, or unknown
evidence whose `enforce.*` flag is `true`); `2` invalid JSON/schema/numeric shape,
duplicate or unknown IDs, or other request/runtime error. Known failures always block;
unknown evidence blocks only when enforced.

## Request contract (version 1)

| Field | Type | Notes |
|---|---|---|
| `version` | integer | must be `1` |
| `calls` | array | required; may be empty |
| `rates` | array/null | caller-supplied USD rate cards |
| `suppliedCapabilities` | string array/null | omit or `null` when unknown; applies to every call without its own override |
| `enforce` | object/null | booleans, default `false`: `contextWindow`, `outputCap`, `pricing`, `capabilities`, `hostCredits` |
| `caps` | object/null | `costUSD`, `hostCredits`: non-negative number or `null` |

`rates[]`: `id` (unique), `model` (must match `calls[].model` when referenced by
`rateId`), `currency` (exactly `USD`), `source`, `asOf` (real ISO 8601 date or
timestamp), `perMillion` with non-negative `input`, `cacheRead`, `cacheWrite`, `output`.

`calls[]`: required `id` (unique), `model`; optional `rateId`, `contextWindowTokens`,
`outputCapTokens`, `promptTokens`, `reservedOutputTokens`, `safetyMarginTokens`,
`requiredCapabilities`, `suppliedCapabilities`, `inputTokens`, `cacheReadTokens`,
`cacheWriteTokens`, `outputTokens`, `hostCreditsUsed`.

Rules:
- Each retry, delegation or attempt is its own call item (no averaging).
- `promptTokens` = system + history + tools + user.
- `inputTokens` includes cached subsets; `cacheReadTokens` and `cacheWriteTokens` are
  subsets of it. `outputTokens` includes reasoning when the provider counts it there.
- `reservedOutputTokens` and `safetyMarginTokens` must be explicit (`0` when intended).
- Host credits are tracked separately, never converted to USD.
- Missing or `null` evidence stays unknown, never zero.

Rejected: unknown properties/typos, malformed JSON, duplicate `calls[].id` or
`rates[].id`, unknown `rateId`, non-USD rates, negative or fractional token counts,
strings for numbers, numeric overflow, cache subsets exceeding `inputTokens`.

## Response contract

Fields: `version`, `status` (`ok`|`blocked`|`invalid`), `exitCode`, `estimatesOnly`,
`readOnly`, `callCount`, `suppliedCapabilities`, `enforce`, `totals`, `caps`,
`failures`, `unknown`, `calls`, `notes`.

- `totals.costUSD`: full total only when every call is priced, else `null`;
  `totals.knownCostSubtotalUSD`: priced subset.
- `totals.hostCreditsUsed`: full total only when complete, else `null`;
  `totals.knownHostCreditsSubtotal`: known subset. Unknown credit call IDs are kept
  regardless of call order.
- Cap status: `within`, `exceeded`, `unknown`, `unconfigured`.
- `failures.*CallIds` list known blocking failures; `unknown.*CallIds` list missing
  evidence by category.

## Limitations
- Estimates only; USD rate cards only; no live pricing or capability lookup.
- `promptTokens` and `inputTokens` are not forced to match.
- A known subtotal can prove a cap exceeded but not an unknown total within cap, so
  configured caps block until the full total is known or already exceeded.

Fixtures: [tokenomics-examples.md](tokenomics-examples.md).

## See also

- [SKILL.md](../SKILL.md)
- [tokenomics-examples.md](tokenomics-examples.md)
- [`scripts/budget.ps1`](../../../../../scripts/budget.ps1)
