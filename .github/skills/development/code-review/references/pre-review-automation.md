# Pre-Review Automated Check Scripts

Never run test or coverage suites during a quality loop or review, including through a
wrapper script; inspect any wrapper before invoking it. Suites run only in CI or in a
separately approved post-loop task, and test status is reported only from that run.

## Non-test checks (safe during review, .NET example)

```bash
dotnet format --verify-no-changes            # fail -> run `dotnet format`
dotnet build --no-incremental
dotnet list package --vulnerable --include-transitive
```

Each step must exit 0. Optional static analysis when installed:
`dotnet sonarscanner begin /k:"project-key"`, `dotnet build`, `dotnet sonarscanner end`.

## Approved post-loop phase only

```powershell
param([switch]$RunApprovedTests)   # set only after post-loop user consent
if ($RunApprovedTests) {
    dotnet test --no-build --collect:"XPlat Code Coverage"
    $f = Get-ChildItem TestResults -Filter coverage.cobertura.xml -Recurse | Select-Object -First 1
    if ($f) { $pct = [math]::Round([decimal]([xml](Get-Content $f.FullName)).coverage.'line-rate' * 100, 2)
              if ($pct -lt 80) { Write-Warning "Coverage $pct% below 80%" } }
} else { 'Test suites: not run; awaiting a separate post-loop decision.' }
```
