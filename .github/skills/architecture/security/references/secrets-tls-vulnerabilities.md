# Secrets Management, TLS & Common Vulnerabilities

## Secrets
- Never in source or committed config; reference them: `password: ${DB_PASSWORD}`.
- Production: Azure Key Vault, AWS Secrets Manager, GCP Secret Manager or HashiCorp Vault.
- Access: authenticate with managed identity/IAM role, fetch by name, cache in memory
  only, rotate without redeploying. Separate secrets per environment; audit access.

## TLS and headers
- TLS 1.2 or 1.3 only; HSTS; certificates from a trusted CA.

```
Strict-Transport-Security: max-age=31536000; includeSubDomains
Content-Security-Policy: default-src 'self'
X-Content-Type-Options: nosniff
X-Frame-Options: DENY
Referrer-Policy: strict-origin-when-cross-origin
```

Do not rely on `X-XSS-Protection` (deprecated); use CSP.

## Common vulnerabilities

| Vulnerability | Attack | Prevention |
|---------------|--------|------------|
| SQL injection | `' OR '1'='1` | Parameterized queries |
| XSS | `<script>alert(1)</script>` | Output encoding, sanitization, CSP |
| CSRF | Forged cross-site request | CSRF tokens, SameSite cookies |
| Path traversal | `../../etc/passwd` | Canonicalize and allowlist paths |
| XXE | XML external entity | Disable external entities |
| Insecure deserialization | Malicious serialized object | Type allowlists; never deserialize untrusted input to arbitrary types |
| Open redirect | `?redirect=evil.com` | Allowlist redirect targets |
| SSRF | User-supplied outbound URL | Host allowlist; block internal and metadata addresses |
