# API Response Format, Versioning & Pagination

## Errors: RFC 7807 Problem Details (`application/problem+json`)

```json
{
  "type": "https://api.example.com/errors/validation",
  "title": "Validation failed",
  "status": 422,
  "detail": "2 fields are invalid",
  "instance": "/api/v1/users",
  "errors": [{ "field": "email", "message": "Email is required" }],
  "traceId": "abc-123-xyz"
}
```

## Collections

```json
{
  "data": [{ "id": 1, "name": "User 1" }],
  "pagination": { "nextCursor": "xyz789", "hasMore": true }
}
```

- Cursor (default, mutable data): `GET /api/v1/users?limit=20&cursor=abc123`.
- Offset (static data, page jumps needed): `?page=2&pageSize=20` returning
  `page`, `pageSize`, `totalPages`, `totalItems`.

## Versioning
- URL path `/api/v1/...` (default); header `Accept: application/vnd.myapi.v1+json`
  only when URLs must stay stable.
- Deprecation: announce 6-12 months ahead, send `Deprecation` and `Sunset` headers,
  publish a migration guide, then retire.

## Query conventions
- Filter: `?status=active&createdAfter=2024-01-01`
- Sort: `?sort=createdAt:desc,name:asc`
- Search: `?q=john`
- Sparse fields: `?fields=id,email,name`
