# API Rate Limiting, CORS & Auth Patterns

## Rate limiting
- Headers: `X-RateLimit-Limit`, `X-RateLimit-Remaining`, `X-RateLimit-Reset`
  (Unix seconds); on 429 add `Retry-After` (seconds).
- Example tiers per key: anonymous 100/h, authenticated 1000/h, premium 10000/h.

## CORS
```
Access-Control-Allow-Origin: https://example.com
Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS
Access-Control-Allow-Headers: Content-Type, Authorization
Access-Control-Max-Age: 86400
```
Preflight `OPTIONS` returns 204 with the same headers.

## Auth
- User APIs: `Authorization: Bearer <JWT>`; check scope (`users:write`) -> 403 when missing.
- Public/server APIs: `X-API-Key: <key>`.
- Ownership: allow only if `resource.ownerId == currentUser.id` or the caller is admin; else 403.

## Idempotency
`POST /api/v1/payments` with `Idempotency-Key: <uuid>`: server stores key + response;
a repeated key returns the stored response instead of re-executing.
