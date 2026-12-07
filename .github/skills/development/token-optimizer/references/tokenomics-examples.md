# Tokenomics Examples

Synthetic fixtures for offline documentation and testing only.

## Example 1: priced, cache-aware request

```json
{"version":1,"suppliedCapabilities":["tool-calls"],"enforce":{"contextWindow":true,"outputCap":true,"pricing":true,"capabilities":true,"hostCredits":false},"caps":{"costUSD":0.00175},"rates":[{"id":"synthetic-fast","model":"example/fast","currency":"USD","source":"synthetic-fixture","asOf":"2026-09-05T08:07:47Z","perMillion":{"input":2.0,"cacheRead":0.5,"cacheWrite":3.0,"output":5.0}}],"calls":[{"id":"primary","model":"example/fast","rateId":"synthetic-fast","contextWindowTokens":1000,"outputCapTokens":50,"promptTokens":900,"reservedOutputTokens":50,"safetyMarginTokens":50,"requiredCapabilities":["tool-calls"],"inputTokens":1000,"cacheReadTokens":400,"cacheWriteTokens":100,"outputTokens":50}]}
```

Expected: `uncachedInputTokens = 500`, `costUSD = 0.00175`, context/output/cost caps
`within`. Selected response fields:

```json
{"status":"ok","estimatesOnly":true,"totals":{"costUSD":0.00175,"knownCostSubtotalUSD":0.00175,"hostCreditsUsed":null,"knownHostCreditsSubtotal":0},"unknown":{"hostCreditsCallIds":["primary"]}}
```

## Example 2: host credits without USD conversion

```json
{"version":1,"caps":{"hostCredits":2.0},"calls":[{"id":"credit-only","model":"example/hosted","contextWindowTokens":100,"outputCapTokens":10,"promptTokens":90,"reservedOutputTokens":5,"safetyMarginTokens":5,"inputTokens":90,"cacheReadTokens":0,"cacheWriteTokens":0,"outputTokens":5,"hostCreditsUsed":1.5}]}
```

Expected: `totals.costUSD = null`, `totals.knownCostSubtotalUSD = 0`,
`totals.hostCreditsUsed = 1.5`, `caps.hostCredits.status = "within"`.
