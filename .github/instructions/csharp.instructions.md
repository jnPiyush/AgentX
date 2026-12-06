---
description: 'C# and .NET specific coding instructions for production code.'
applyTo: '**/*.cs, **/*.csx'
---

# C# / .NET

- File-scoped namespaces, nullable enabled, `record` for DTOs, `Async` suffix,
  `ConfigureAwait(false)` in library code, never `.Result` or `.Wait()`.
- Data access through EF Core or Dapper `@param` only. Secrets through
  `IConfiguration` plus Key Vault. `[Authorize]` on every non-public endpoint.
- `ILogger<T>` structured logging with correlation IDs; rethrow with `throw;`.
- Tests: xUnit, AAA, names `MethodName_Scenario_ExpectedResult`,
  `WebApplicationFactory` for integration, FluentAssertions or Verify.
  Coverage 80%+; pyramid 70% unit, 20% integration, 10% e2e.
