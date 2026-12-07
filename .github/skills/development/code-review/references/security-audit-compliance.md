# Security Audit Procedures & Compliance Verification

## Automated scans

```bash
dotnet list package --vulnerable --include-transitive
dotnet build /p:EnableNETAnalyzers=true /p:AnalysisLevel=latest
docker run -t ghcr.io/zaproxy/zaproxy:stable zap-baseline.py -t https://api.example.com   # running APIs only
```

GitHub code scanning covers the rest in CI when enabled.

## Manual pattern scan (C#)

```powershell
$patterns = @{
  'Hardcoded secrets' = '(password|apikey|secret|connectionstring)\s*=\s*"[^"]+"'
  'SQL injection risk' = 'SELECT.*\+|ExecuteSqlRaw.*\+'
  'CORS wildcard'      = 'AllowAnyOrigin'
  'Blocking async'     = '\.Wait\(\)|\.Result[^a-zA-Z]'
}
foreach ($p in $patterns.GetEnumerator()) {
  Get-ChildItem -Recurse -Include *.cs | Select-String -Pattern $p.Value
}
```

## OWASP Top 10:2025

| ID | Category | Check |
|----|----------|-------|
| A01 | Broken Access Control (includes SSRF) | Server-side authz on every endpoint; outbound URL allowlist |
| A02 | Security Misconfiguration | No default credentials; hardened config |
| A03 | Software Supply Chain Failures | Pinned, scanned dependencies; trusted build pipeline |
| A04 | Cryptographic Failures | TLS; encryption at rest |
| A05 | Injection | Parameterized queries; input validation |
| A06 | Insecure Design | Threat model; secure patterns |
| A07 | Authentication Failures | MFA, rate limits, secure sessions |
| A08 | Software or Data Integrity Failures | Signed packages; CI/CD integrity |
| A09 | Security Logging and Alerting Failures | Security events logged and alerted |
| A10 | Mishandling of Exceptional Conditions | No fail-open paths; errors handled, not swallowed |

## Production readiness
- Input validated; no hardcoded secrets; queries parameterized; authn/authz in place.
- Linters pass; verification proportional to the change (80%+ coverage where measured).
- Structured logging, metrics, alerts; liveness/readiness checks.
- Config per environment; dependencies pinned; migrations tested; rollback defined.
