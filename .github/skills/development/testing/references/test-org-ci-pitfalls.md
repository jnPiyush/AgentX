# Test Organization, CI/CD & Common Pitfalls

## Layout

```
tests/
  unit/<mirrors src/>/UserService.test
  integration/api/UserEndpoints.test
  e2e/checkout/CheckoutFlow.test
```

Name tests `method_scenario_expected`, e.g. `processPayment_insufficientFunds_throws`.

## CI order
Lint -> unit -> integration -> coverage report (fail below 80%) -> e2e (may be a
separate pipeline). Block PRs on failure; run in parallel. CI runs are separate from
the in-loop rule: never run suites inside a quality loop or review.

## Pitfalls

| Issue | Fix |
|-------|-----|
| Flaky | Remove timing and shared-state dependencies; do not auto-retry until green |
| Slow | Parallelize; containers or in-memory stores; stub external services |
| Brittle | Assert behavior, not implementation; stable selectors |
| Over-mocking | Cover real wiring with integration tests |
| Untestable code | Inject dependencies; smaller functions |
