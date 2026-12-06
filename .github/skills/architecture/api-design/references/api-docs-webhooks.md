# API Documentation, Content Negotiation & Webhooks

## OpenAPI skeleton

```yaml
openapi: 3.1.0
info: { title: User API, version: 1.0.0 }
paths:
  /users:
    get:
      summary: List users
      parameters:
        - { name: cursor, in: query, schema: { type: string } }
      responses:
        '200':
          description: OK
          content:
            application/json:
              schema: { type: array, items: { $ref: '#/components/schemas/User' } }
components:
  schemas:
    User:
      type: object
      properties: { id: { type: integer }, email: { type: string } }
```

Document per endpoint: auth scheme, request/response example, error responses,
rate limits.

## Content negotiation
- Request body type in `Content-Type`; response type chosen by `Accept`
  (`application/json`, `application/xml`, `text/csv`). Unsupported `Accept` -> 406.

## Webhooks
1. Register: `POST /api/v1/webhooks` `{"url": "https://client.example/hook", "events": ["user.created"]}`.
2. Deliver: `POST` to the URL with `{"event", "data", "timestamp"}`; client replies 2xx.
3. Sign: `X-Webhook-Signature: sha256=<HMAC-SHA256(secret, rawBody)>`; client compares
   in constant time and rejects mismatches with 401.
