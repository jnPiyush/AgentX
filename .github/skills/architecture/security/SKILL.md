---
name: "security"
description: 'Apply production security controls for OWASP Top 10, input validation, injection, auth and secrets; use when hardening an app, adding auth, managing secrets, configuring TLS, or auditing code.'
metadata:
 author: "Frontier"
 version: "1.1.0"
 created: "2025-01-15"
 updated: "2025-01-15"
---

# Security

## When to Use
- Hardening an application against OWASP Top 10 (2025).
- Implementing authentication/authorization or handling secrets and credentials.
- Configuring TLS, security headers, CORS, or running a security audit.

## Why This Is a Skill
Bundles repo scanners for secrets and insecure code patterns plus focused references, and
fixes the minimum controls every Frontier service must show before production.

## Prerequisites
PowerShell 7 (or bash for `scan-secrets.sh`) to run the scanners.

## Decision Guide
- Input reaches SQL/NoSQL/LDAP -> parameterized queries only.
- Input reaches HTML -> context-aware output encoding.
- Input reaches a shell -> avoid; call an SDK/API instead.
- New auth -> established OAuth2/OIDC provider; existing -> verify token validation and sessions.
- Secret in code or config -> move to a vault, then run `scan-secrets`.
- Outbound URL from user input -> allowlist to block SSRF.

## Core Rules
- Validate on the server at every trust boundary; client checks are UX only.
- Secrets live in a vault (Key Vault or equivalent), never in source or committed config.
- Passwords: Argon2id, bcrypt or scrypt; never custom crypto.
- TLS 1.2+ with HSTS; no plaintext HTTP in production.
- Least privilege with short-lived, scoped tokens.
- Never log passwords, tokens or PII; log security events as metadata.
- CORS allowlists specific origins on authenticated endpoints.

## Workflow
1. Map trust boundaries and data flows; apply the Decision Guide per boundary.
2. Scan secrets: `./scripts/scan-secrets.ps1 -Path ./src` (bash: `./scripts/scan-secrets.sh --path ./src`).
3. Scan code patterns (secrets, SQL injection, missing validation, insecure config): `./scripts/scan-security.ps1 -Path ./src`; non-zero exit means issues.
4. Run dependency CVE scanning in CI and block on critical findings.
5. Fix findings and rerun until clean.

## Checklist
- [ ] Inputs validated server-side with size limits; uploads validated.
- [ ] Queries parameterized; secrets in a vault; scans clean.
- [ ] HTTPS + HSTS + security headers; rate limits on auth endpoints.
- [ ] Error messages leak nothing; sensitive data encrypted at rest; audit logs on.

## Pitfalls
- Security by obscurity; `Access-Control-Allow-Origin: *` on authenticated APIs.

## Troubleshooting
- Injection found -> replace string concatenation with parameters.
- JWT expiry errors -> add refresh flow; check clock skew between services.
- Secrets in logs -> structured logging with redaction; never log request bodies with credentials.

## References
- [references/input-validation-injection.md](references/input-validation-injection.md)
- [references/auth-patterns.md](references/auth-patterns.md)
- [references/secrets-tls-vulnerabilities.md](references/secrets-tls-vulnerabilities.md)
- [scripts/scan-secrets.ps1](scripts/scan-secrets.ps1)
- [scripts/scan-secrets.sh](scripts/scan-secrets.sh)
- [scripts/scan-security.ps1](scripts/scan-security.ps1)
