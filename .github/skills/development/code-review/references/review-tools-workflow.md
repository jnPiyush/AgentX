# Code Review Tools & Workflow

## Static analysis (.NET)

| Tool | Command |
|------|---------|
| Roslyn / .NET analyzers | `dotnet build /p:EnableNETAnalyzers=true /p:AnalysisLevel=latest` |
| SonarQube | `dotnet sonarscanner begin /k:"project-key"` ... `dotnet sonarscanner end` |
| StyleCop | `dotnet add package StyleCop.Analyzers` |

## Coverage (CI or approved post-loop only; in review, read an existing report)

```bash
dotnet test --collect:"XPlat Code Coverage"
dotnet tool install -g dotnet-reportgenerator-globaltool
reportgenerator -reports:"**/coverage.cobertura.xml" -targetdir:coveragereport -reporttypes:Html
```

## Self-review before a PR (non-test only)

```bash
dotnet build --no-restore
git diff main...HEAD
git diff --name-only main...HEAD
git log main..HEAD --oneline
```

## Final approval
- [ ] All review comments addressed; CI passing
- [ ] Coverage maintained where measured; security scan clean
- [ ] Required approvals received
