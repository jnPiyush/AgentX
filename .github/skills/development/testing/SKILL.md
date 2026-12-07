---
name: "testing"
description: 'Design and author unit, integration, and e2e tests with pyramid and coverage targets under Frontier test-consent rules. Use when writing tests, planning suites, or checking coverage.'
metadata:
 author: "Frontier"
 version: "1.1.0"
 created: "2025-01-15"
 updated: "2025-01-15"
---

# Testing

## When to Use

- Writing tests for new code or a bug fix, designing integration or e2e suites.
- Measuring coverage or pyramid balance, or wiring tests into CI.

## Why This Is a Skill

It adds Frontier's test-consent boundary (author in loops, execute only with
approval), the project targets, and bundled coverage, pyramid, and Playwright tools.

## Prerequisites

A test framework for the stack (pytest, Jest/Vitest, xUnit, etc.); PowerShell 7,
bash, or Python 3 for the bundled scripts.

## Decision Guide

- Bug fix -> regression test first (red), then fix (green).
- Feature with acceptance criteria -> e2e for the criteria, then unit tests.
- Refactor -> existing tests must stay green unedited.
- Pure logic -> unit; database, API, or file I/O -> integration; full user flow -> e2e.

## Core Rules

- Inside a Frontier quality loop or review, design and write tests only; never run
  suites, coverage, or adversarial runs. After the loop completes, ask the user;
  no answer or a decline means "not run" (see the Quality Loop section of
  `.github/AGENT-PROTOCOL.md`).
- Never claim pass counts or coverage for tests that were only written or read.
- Targets: 80%+ coverage; pyramid about 70% unit, 20% integration, 10% e2e.
- Every test has a meaningful assertion; test public behavior, not internals.
- Fix flaky tests (timing, shared state); do not rerun until green.

## Workflow

1. Pick test level via the Decision Guide; write the failing test first.
2. Implement until green; isolate state per test.
3. Outside a loop and with approval, check coverage:
   `./scripts/check-coverage.ps1 -MinCoverage 90 -ProjectPath ./src` or
   `./scripts/check-coverage.sh --threshold 80 --path ./src --format summary`
   (both run the project's tests).
4. Check pyramid balance: `./scripts/check-test-pyramid.ps1 -TestPath ./tests -Tolerance 15`.
5. Scaffold e2e: `python scripts/scaffold-playwright.py --lang typescript --url http://localhost:3000 --output ./e2e --ci`.

## Checklist

- [ ] Each behavioral change has at least one regression test.
- [ ] Tests assert outcomes and pass for the right reason.
- [ ] Test runs and coverage are reported only from real output.

## Pitfalls

- Ice-cream-cone suites (mostly e2e), coverage gaming, shared mutable state.

## Troubleshooting

- Flaky in CI: remove timing dependencies, use deterministic data.
- Low coverage despite many tests: check branch coverage and error paths.
- Slow integration tests: use test containers, parallelize, stub external services.

## Rationalization Table

| Excuse | Reality |
|--------|---------|
| "The change is too small to test." | Small changes hide regressions; add one test. |
| "Coverage is 80%, we're fine." | Lines are not behavior; check branches and error paths. |
| "Just rerun the flaky test." | A flaky test is a bug report. |

## References

- [Test type examples](references/test-type-examples.md)
- [Test organization, CI, and pitfalls](references/test-org-ci-pitfalls.md)
- [Frameworks and resources](references/frameworks-and-resources.md)
- [check-coverage.ps1](scripts/check-coverage.ps1)
- [check-coverage.sh](scripts/check-coverage.sh)
- [check-test-pyramid.ps1](scripts/check-test-pyramid.ps1)
- [scaffold-playwright.py](scripts/scaffold-playwright.py)
