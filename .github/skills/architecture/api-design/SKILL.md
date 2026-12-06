---
name: "api-design"
description: 'Design REST APIs with consistent resources, versioning, pagination, errors and rate limits; use when creating endpoints, adding pagination or filtering, or documenting APIs with OpenAPI.'
metadata:
 author: "Frontier"
 version: "1.1.0"
 created: "2025-01-15"
 updated: "2025-01-15"
---

# API Design

## When to Use
- Designing or reviewing REST endpoints, resource names, status codes or versioning.
- Adding pagination, filtering, sorting, rate limiting, CORS or webhooks.
- Producing an OpenAPI 3.1 spec for a new service.

## Why This Is a Skill
Fixes the house conventions (URL versioning, RFC 7807 errors, cursor pagination) and
bundles an OpenAPI scaffolder plus reference patterns so every API looks the same.

## Prerequisites
Python 3 to run `scripts/scaffold-openapi.py`; otherwise no tools are needed.

## Decision Guide
- Collection endpoint -> paginate (cursor for mutable data, offset only for static data) + filter + sort.
- Versioning -> URL path `/api/v1/...` by default; header versioning only when URLs must stay stable.
- Errors -> RFC 7807 Problem Details with the matching 4xx/5xx status.
- Public API -> API key + rate limit; private/user API -> OAuth2/JWT with scopes.
- Long-running work -> 202 Accepted plus a status resource.

## Core Rules
- Plural kebab-case nouns, lowercase, nesting at most 2 levels (`/users/{id}/orders`).
- POST returns 201 with a `Location` header; DELETE returns 204; 429 for rate limits.
- 400 for malformed input, 422 for semantic validation, 409 for conflicts.
- Version from day one; never break a published version.
- CORS: list specific origins, never `*` on authenticated endpoints.
- Rate limit per user/key (token bucket), not only per IP.

## Workflow
1. List resources and operations; map each to a method and status code.
2. Scaffold the spec: `python scripts/scaffold-openapi.py --name "My API" --endpoints "GET /users, POST /users"` (also `--version`, `--url`, `--output`).
3. Add pagination, error schema, auth scheme and rate-limit headers.
4. Review against the checklist; link the spec from the TechSpec.

## Checklist
- [ ] Every collection paginated; every error is Problem Details.
- [ ] Status codes match the rules above; versioned path.
- [ ] Auth, rate limit and CORS stated per endpoint group.

## Pitfalls
- Verbs in paths (`/get_users`), action endpoints like `POST /users/delete/{id}`.
- Unpaginated collections; overfetching with no field selection.

## Troubleshooting
- Browser CORS errors -> set explicit `Access-Control-Allow-Origin` origins.
- Items skipped or duplicated across pages -> switch to cursor pagination.
- Clients bypass limits -> key the limiter on user/API key.

## References
- [references/api-response-patterns.md](references/api-response-patterns.md)
- [references/api-security-patterns.md](references/api-security-patterns.md)
- [references/api-docs-webhooks.md](references/api-docs-webhooks.md)
- [scripts/scaffold-openapi.py](scripts/scaffold-openapi.py)
