---
name: "Security Review"
agent: "Frontier Reviewer"
description: Perform comprehensive security review of code changes
inputs:
 issue_number:
 description: "Issue or pull request number for the security review"
 required: true
 default: ""
---

# Security Review

Review PR/Issue #{{issue_number}} for vulnerabilities. First read
`.github/skills/architecture/security/SKILL.md`.

Cover the current OWASP Top 10 categories, input validation (server-side, allowlists,
parameterized queries), authn/authz on every endpoint, password hashing (bcrypt or
Argon2), secrets kept out of code, encryption at rest and in transit, PII handling,
errors that leak no internals, and security headers (Content-Security-Policy,
X-Frame-Options, X-Content-Type-Options, Strict-Transport-Security).

Dependency audit, per stack: `npm audit`, `pip-audit`, `dotnet list package --vulnerable`;
confirm lock files exist.

## Output

`## Security Review: Issue #{{issue_number}}` with Critical, High, Medium and Low
issues, prioritized recommendations, and a verdict: APPROVED | APPROVED WITH NOTES |
CHANGES REQUESTED | BLOCKED (critical vulnerabilities).
