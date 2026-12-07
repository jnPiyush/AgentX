# API & Architecture Documentation Patterns

## API docs
Per endpoint: method and path, purpose, auth requirement, path/query parameters,
request schema and example, status codes with response schema and example, error codes.

```yaml
/users/{userId}:
  get:
    summary: Get user by ID
    description: Requires authentication; non-admins can read only their own record.
    parameters:
      - { name: userId, in: path, required: true, schema: { type: integer } }
    responses:
      '200':
        description: User found
        content:
          application/json:
            example: { id: 123, email: user@example.com, name: Jane Doe }
      '403': { description: Access denied }
      '404': { description: User not found }
```

## ADRs
- Location: `docs/artifacts/adr/ADR-NNN.md` from
  [ADR-TEMPLATE.md](../../../../templates/ADR-TEMPLATE.md), plus a matching `COUNCIL-*.md`.
- Write one for technology choices, architecture patterns, security decisions,
  integration style (sync vs async) and breaking changes to existing patterns.

## Tools

| Type | Tools |
|------|-------|
| API | OpenAPI, Redoc, Swagger UI |
| Code | DocFX, Sphinx, JSDoc, TypeDoc |
| Diagrams | Mermaid, PlantUML, C4 (see diagram-as-code) |
| Sites | MkDocs, DocFX |
