---
description: 'TypeScript and Node.js backend specific coding instructions for server-side development.'
applyTo: '**/*.ts'
---

# TypeScript / Node.js Backend

React and TSX rules are in `react.instructions.md`.

- `"strict": true`, ESM only, no `any`; 100-column Prettier; `biome` or
  `eslint` plus `prettier`.
- Branded types for domain IDs (`string & { readonly __brand: "UserId" }`);
  discriminated unions for state.
- Files kebab-case (`user-service.ts`); constants UPPER_SNAKE.
- Errors: `AppError(message, statusCode, code)` subclasses such as
  `NotFoundError`; never swallow unknown errors. Timeouts via `AbortController`.
- Layout: `src/{routes,controllers,services,repositories,middleware,types,utils,config}`
  plus `index.ts`; controllers stay thin; constructor injection of interfaces.
- Validate env with a `zod` schema at startup and inputs with `zod` at routes.
- `helmet`, `cors` with an explicit allowlist (never `*` in production), rate
  limiting; never log passwords, tokens or PII.
- Tests: Vitest (or Jest), Supertest for HTTP, `describe("UserService")` /
  `it("should ...")`, mock external dependencies.
