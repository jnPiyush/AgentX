# Frontier CLI module 'wrappers': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# Thin script wrappers (presentation, experimentation, orchestration)
# ---------------------------------------------------------------------------

function Invoke-ScriptWrapper {
    param([string]$ScriptRelPath, [string]$Label)
    # Private profiles execute installed framework scripts. Explicit repository
    # setups retain workspace overrides with the installed runtime as fallback.
    $scriptRoot = if ((Get-FrontierStateBinding $Script:ROOT).mode -eq 'private') {
        $Script:INSTALL_ROOT
    } else { $Script:ROOT }
    $full = Join-Path $scriptRoot $ScriptRelPath
    if (-not (Test-Path $full)) {
        $bundled = Join-Path $Script:INSTALL_ROOT $ScriptRelPath
        if (Test-Path $bundled) { $full = $bundled }
    }
    if (-not (Test-Path $full)) {
        Write-CliOutput "$($C.r)[FAIL]$($C.n) $Label script missing at $ScriptRelPath"
        exit 1
    }
    $extra = @()
    if ($Script:SubArgs -and $Script:SubArgs.Count -gt 0) { $extra = @($Script:SubArgs) }
    Push-Location -LiteralPath $Script:ROOT
    try { & pwsh -NoProfile -File $full @extra; $code = $LASTEXITCODE }
    finally { Pop-Location }
    exit $code
}

function Invoke-ScrubCmd        { Invoke-ScriptWrapper -ScriptRelPath 'scripts/scrub.ps1'             -Label 'scrub' }

function Invoke-CursorCmd {
    if ($IsWindows) {
        $extensions = @($env:PATHEXT -split ';' | Where-Object { $_ })
        $missing = @('.EXE', '.CMD' | Where-Object { $extensions -notcontains $_ })
        if ($missing.Count -gt 0) {
            [Console]::Error.WriteLine('[frontier-cursor] Restoring process-local Windows executable extensions for the restricted host environment.')
            $env:PATHEXT = (@($extensions) + @($missing)) -join ';'
        }
    }
    $nodeName = if ($IsWindows) { 'node.exe' } else { 'node' }
    $node = Get-Command $nodeName -CommandType Application -ErrorAction Stop | Select-Object -First 1
    & $node.Source (Join-Path $Script:INSTALL_RUNTIME_DIR 'cursor.js') --workspace $Script:ROOT @Script:SubArgs
    exit $LASTEXITCODE
}

function Invoke-DreamCmd        { Invoke-ScriptWrapper -ScriptRelPath 'scripts/dream.ps1'             -Label 'dream' }

function Invoke-ResearchCmd      { Invoke-ScriptWrapper -ScriptRelPath 'scripts/research.ps1'          -Label 'research' }

function Invoke-ShipCmd          { Invoke-ScriptWrapper -ScriptRelPath 'scripts/ship.ps1'            -Label 'ship' }

function Invoke-TakeoffCmd       { Invoke-ScriptWrapper -ScriptRelPath 'scripts/takeoff.ps1'          -Label 'takeoff' }

function Invoke-LandCmd          { Invoke-ScriptWrapper -ScriptRelPath 'scripts/land.ps1'             -Label 'land' }

function Invoke-GhcpReviewResolveCmd { Invoke-ScriptWrapper -ScriptRelPath 'scripts/ghcp-review-resolve.ps1' -Label 'ghcp-review-resolve' }

function Invoke-ManifestCmd      { Invoke-ScriptWrapper -ScriptRelPath 'scripts/install-manifest.ps1' -Label 'install-manifest' }

function Invoke-ScanCmd          { Invoke-ScriptWrapper -ScriptRelPath 'scripts/scan.ps1'             -Label 'scan' }

function Invoke-StocktakeCmd     { Invoke-ScriptWrapper -ScriptRelPath 'scripts/stocktake.ps1'        -Label 'stocktake' }

function Invoke-RouteCmd         { Invoke-ScriptWrapper -ScriptRelPath 'scripts/model-route.ps1'      -Label 'route' }

function Invoke-CouncilCmd       { Invoke-ScriptWrapper -ScriptRelPath 'scripts/model-council.ps1'    -Label 'council' }

function Invoke-BudgetCmd        { Invoke-ScriptWrapper -ScriptRelPath 'scripts/budget.ps1'          -Label 'budget' }

function Invoke-ProvenanceCmd    { Invoke-ScriptWrapper -ScriptRelPath 'scripts/provenance.ps1'      -Label 'provenance' }

function Invoke-TemplatesCmd     { Invoke-ScriptWrapper -ScriptRelPath 'scripts/templates.ps1'       -Label 'templates' }

function Invoke-PluginCmd        { Invoke-ScriptWrapper -ScriptRelPath 'scripts/plugins.ps1'         -Label 'plugin' }

function Invoke-RecommendSkillsCmd { Invoke-ScriptWrapper -ScriptRelPath 'scripts/recommend-skills.ps1' -Label 'recommend-skills' }

function Invoke-ContextLoadCmd   { $Script:SubArgs = @('-Mode', 'context-load') + @($Script:SubArgs); Invoke-ScriptWrapper -ScriptRelPath 'scripts/recommend-skills.ps1' -Label 'context-load' }

function Invoke-TaskCmd         { Invoke-ScriptWrapper -ScriptRelPath 'scripts/task-records.ps1'    -Label 'task' }
