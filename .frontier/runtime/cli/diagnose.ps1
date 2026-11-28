# Frontier CLI module 'diagnose': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# DIAGNOSE: Aggregated workspace health checks
# ---------------------------------------------------------------------------

function Invoke-DiagnoseCmd {
    # Aggregate the existing validate-* scripts and runtime invariants behind one
    # entry point. Each check returns: { id, label, passed, summary, hint }.
    # JSON output is supported via the global --json / -j flag.
    $verbose = Test-Flag @('--verbose', '-v')
    $checks = [System.Collections.Generic.List[object]]::new()

    function Add-DiagnoseCheck {
        param(
            [Parameter(Mandatory)] $List,
            [Parameter(Mandatory)] [string]$Id,
            [Parameter(Mandatory)] [string]$Label,
            [Parameter(Mandatory)] [bool]$Passed,
            [Parameter(Mandatory)] [string]$Summary,
            [string]$Hint = '',
            [string]$VerboseTail = ''
        )
        $List.Add([PSCustomObject]@{
            id          = $Id
            label       = $Label
            passed      = $Passed
            summary     = $Summary
            hint        = $Hint
            verboseTail = $VerboseTail
        })
    }

    # 1. Required workspace files
    $required = @(
        @{ path = (Join-Path $Script:FRONTIER_STATE_DIR 'config.json'); id = 'config'; label = 'Workspace config (.frontier/config.json)'; hint = 'Run: Frontier: Initialize Local Runtime' },
        @{ path = (Join-Path $Script:ROOT '.github'); id = 'github-dir'; label = 'Frontier assets directory (.github/)'; hint = 'Create .github/ or run Frontier: Initialize CLI' }
    )
    foreach ($r in $required) {
        $exists = Test-Path $r.path
        Add-DiagnoseCheck -List $checks -Id $r.id -Label $r.label -Passed $exists `
            -Summary $(if ($exists) { 'present' } else { 'missing' }) -Hint $r.hint
    }
    $workspaceCli = Join-Path $Script:FRONTIER_STATE_DIR 'runtime' 'frontier-cli.ps1'
    $installedCli = Join-Path $Script:INSTALL_RUNTIME_DIR 'frontier-cli.ps1'
    $cliPath = @($workspaceCli, $installedCli) | Where-Object {
        Test-Path -LiteralPath $_ -PathType Leaf
    } | Select-Object -First 1
    Add-DiagnoseCheck -List $checks -Id 'cli' -Label 'CLI runtime' -Passed ($null -ne $cliPath) `
        -Summary $(if ($cliPath) { "resolved: $cliPath" } else { 'workspace and bundled CLI missing' }) `
        -Hint 'Reinstall the Frontier extension, then run Frontier: Initialize Local Runtime'

    # 2. Git hooks installed
    $gitDir = Join-Path $Script:ROOT '.git'
    if (Test-Path $gitDir) {
        $preCommit = Join-Path $gitDir 'hooks/pre-commit'
        $hookOk = Test-Path $preCommit
        Add-DiagnoseCheck -List $checks -Id 'git-hooks' -Label 'Git pre-commit hook installed' -Passed $hookOk `
            -Summary $(if ($hookOk) { 'pre-commit hook present' } else { 'pre-commit hook missing' }) `
            -Hint 'Run: frontier hooks install'
    } else {
        Add-DiagnoseCheck -List $checks -Id 'git-hooks' -Label 'Git pre-commit hook installed' -Passed $true -Summary 'no .git directory (skipped)'
    }

    # 3. Frontmatter validation
    $workspaceFrontmatterScript = Join-Path $Script:ROOT 'scripts/validate-frontmatter.ps1'
    $fmScript = Resolve-FrontierRuntimeScript 'scripts/validate-frontmatter.ps1'
    if ($fmScript) {
        $fmTargetRoot = if (Test-Path -LiteralPath $workspaceFrontmatterScript -PathType Leaf) {
            $Script:ROOT
        } else {
            $Script:INSTALL_ROOT
        }
        $fmOutput = & pwsh -NoProfile -File $fmScript -Path $fmTargetRoot 2>&1
        $fmExit = $LASTEXITCODE
        $fmTailMatch = $fmOutput | Select-String -Pattern '^\s*Results:' | Select-Object -Last 1
        $fmTail = if ($fmTailMatch) { $fmTailMatch.ToString().Trim() } else { 'no summary line' }
        Add-DiagnoseCheck -List $checks -Id 'frontmatter' -Label 'Frontmatter (skills, agents, instructions, prompts)' `
            -Passed ($fmExit -eq 0) -Summary $fmTail -Hint 'Run: pwsh scripts/validate-frontmatter.ps1'
    } else {
        Add-DiagnoseCheck -List $checks -Id 'frontmatter' -Label 'Frontmatter validator' -Passed $false `
            -Summary 'scripts/validate-frontmatter.ps1 missing from workspace and Frontier runtime' `
            -Hint 'Reinstall the Frontier extension'
    }

    # 4. Reference / link validation
    $refScript = Resolve-FrontierRuntimeScript 'scripts/validate-references.ps1'
    if ($refScript) {
        $refOutput = & pwsh -NoProfile -File $refScript -Quiet 2>&1
        $refExit = $LASTEXITCODE
        $refSummary = if ($refExit -eq 0) { 'all internal links resolve' } else { 'broken links detected' }
        $refTail = if ($refExit -ne 0) { ($refOutput | Select-Object -Last 5) -join "`n" } else { '' }
        Add-DiagnoseCheck -List $checks -Id 'references' -Label 'Cross-reference link validity' `
            -Passed ($refExit -eq 0) -Summary $refSummary -Hint 'Run: pwsh scripts/validate-references.ps1' `
            -VerboseTail $refTail
    } else {
        Add-DiagnoseCheck -List $checks -Id 'references' -Label 'Reference validator' -Passed $false `
            -Summary 'scripts/validate-references.ps1 missing from workspace and Frontier runtime' `
            -Hint 'Reinstall the Frontier extension'
    }

    # 5. Token budget check
    $tokScript = Resolve-FrontierRuntimeScript 'scripts/token-counter.ps1'
    if ($tokScript) {
        $tokOutput = & pwsh -NoProfile -File $tokScript -Action check 2>&1
        $tokExit = $LASTEXITCODE
        $tokSummary = if ($tokExit -eq 0) { 'all files within token limits' } else { 'one or more files exceed token limits' }
        $tokTail = if ($tokExit -ne 0) { ($tokOutput | Select-Object -Last 5) -join "`n" } else { '' }
        Add-DiagnoseCheck -List $checks -Id 'tokens' -Label 'Token budget (skills, instructions)' `
            -Passed ($tokExit -eq 0) -Summary $tokSummary -Hint 'Run: frontier tokens report' `
            -VerboseTail $tokTail
    } else {
        Add-DiagnoseCheck -List $checks -Id 'tokens' -Label 'Token budget check' -Passed $false `
            -Summary 'scripts/token-counter.ps1 missing from workspace and Frontier runtime' `
            -Hint 'Reinstall the Frontier extension'
    }
    if ($tokScript) {
        $contextJson = & pwsh -NoProfile -File $tokScript -Action context -Json 2>$null | Out-String
        $contextExit = $LASTEXITCODE
        $context = try { $contextJson | ConvertFrom-Json -ErrorAction Stop } catch { $null }
        $contextStatus = if ($context -and $context.PSObject.Properties['status']) { [string]$context.status } else { '' }
        # Without any token policy the figure is informational. A policy that omits the
        # alwaysOn budget, or an exceeded budget, fails.
        $hasTokenPolicy = Test-Path -LiteralPath (Join-Path $Script:ROOT '.token-limits.json') -PathType Leaf
        $contextPassed = $contextExit -eq 0 -and ($contextStatus -eq 'within' -or ($contextStatus -eq 'unconfigured' -and -not $hasTokenPolicy))
        $contextSummary = if ($contextStatus) {
            $note = if ($contextStatus -eq 'unconfigured' -and -not $hasTokenPolicy) { ' (no token policy; not a verified budget)' } else { '' }
            "always-on ~$($context.alwaysOnTokens) tokens (limit: $($context.limits.maxTokens)); status: $contextStatus$note"
        } else { 'context analysis returned no result' }
        Add-DiagnoseCheck -List $checks -Id 'context-budget' -Label 'Always-on context budget (paid every request)' `
            -Passed $contextPassed -Summary $contextSummary `
            -Hint 'Run: frontier tokens context  (set alwaysOn in .token-limits.json; replace links in always-on files with plain paths)'
    }

    # 6. Loop state schema sanity
    $loopOk = $true
    $loopSummary = 'no active loop'
    if (Test-Path $Script:LOOP_STATE_FILE) {
        try {
            $loopState = Get-Content $Script:LOOP_STATE_FILE -Raw -Encoding utf8 | ConvertFrom-Json
            if ($null -eq $loopState) { throw 'empty loop state' }
            $statusVal = if ($loopState.PSObject.Properties['status']) { $loopState.status } else { 'unknown' }
            $loopSummary = "loop status: $statusVal"
        } catch {
            $loopOk = $false
            $loopSummary = "loop-state.json unreadable: $($_.Exception.Message)"
        }
    }
    Add-DiagnoseCheck -List $checks -Id 'loop-state' -Label 'Loop state file readable' -Passed $loopOk -Summary $loopSummary -Hint 'Run: frontier loop status'

    # 7. Bundle sync (vscode-extension/.github/frontier) -- advisory only when present
    # copy-assets.js intentionally rewrites internal markdown links in bundled
    # files, so hash comparison would produce constant false positives. Drift
    # in practice means files added/removed/renamed without re-running the
    # bundle sync, so check by relative path existence instead.
    $bundleDir = Join-Path $Script:ROOT 'vscode-extension/.github/frontier'
    if (Test-Path $bundleDir) {
        $srcSkillRoot = Join-Path $Script:ROOT '.github/skills'
        $bndSkillRoot = Join-Path $bundleDir 'skills'
        $srcFiles = @(Get-ChildItem -Path $srcSkillRoot -Recurse -Filter 'SKILL.md' -ErrorAction SilentlyContinue)
        $bndFiles = @(Get-ChildItem -Path $bndSkillRoot -Recurse -Filter 'SKILL.md' -ErrorAction SilentlyContinue)
        $srcSkills = $srcFiles.Count
        $bndSkills = $bndFiles.Count

        $drift = [System.Collections.Generic.List[string]]::new()
        # Skill paths must round-trip in both directions.
        foreach ($f in $srcFiles) {
            $rel = ($f.FullName.Substring($srcSkillRoot.Length).TrimStart('\','/')) -replace '\\','/'
            if (-not (Test-Path (Join-Path $bndSkillRoot $rel))) { $drift.Add("missing in bundle: skills/$rel") }
        }
        foreach ($f in $bndFiles) {
            $rel = ($f.FullName.Substring($bndSkillRoot.Length).TrimStart('\','/')) -replace '\\','/'
            if (-not (Test-Path (Join-Path $srcSkillRoot $rel))) { $drift.Add("orphaned in bundle: skills/$rel") }
        }
        # Critical non-skill files: existence-only.
        $critical = @(
            @{ src = 'Skills.md';        bnd = 'Skills.md' },
            @{ src = 'AGENTS.md';        bnd = 'AGENTS.md' },
            @{ src = '.github/copilot-instructions.md'; bnd = 'copilot-instructions.md' }
        )
        $instrDir = Join-Path $Script:ROOT '.github/instructions'
        if (Test-Path $instrDir) {
            foreach ($i in (Get-ChildItem -Path $instrDir -Filter '*.instructions.md' -ErrorAction SilentlyContinue)) {
                $critical += @{ src = ".github/instructions/$($i.Name)"; bnd = "instructions/$($i.Name)" }
            }
        }
        $agentsDir = Join-Path $Script:ROOT '.github/agents'
        if (Test-Path $agentsDir) {
            foreach ($a in (Get-ChildItem -Path $agentsDir -Recurse -Filter '*.agent.md' -ErrorAction SilentlyContinue)) {
                $relA = (($a.FullName.Substring($agentsDir.Length).TrimStart('\','/')) -replace '\\','/')
                $critical += @{ src = ".github/agents/$relA"; bnd = "agents/$relA" }
            }
        }
        foreach ($pair in $critical) {
            $srcPath = Join-Path $Script:ROOT $pair.src
            $bndPath = Join-Path $bundleDir $pair.bnd
            if (-not (Test-Path $srcPath)) { continue }
            if (-not (Test-Path $bndPath)) { $drift.Add("missing in bundle: $($pair.src)") }
        }

        $synced = ($drift.Count -eq 0) -and ($srcSkills -gt 0)
        $bndSummary = if ($synced) { "in sync (skills=$srcSkills)" } else { "$($drift.Count) drift(s) (skills src=$srcSkills bnd=$bndSkills)" }
        $bndTail = if ($drift.Count -gt 0) { ($drift | Select-Object -First 5) -join "`n" } else { '' }
        Add-DiagnoseCheck -List $checks -Id 'bundle-sync' -Label 'VS Code extension bundle in sync' `
            -Passed $synced -Summary $bndSummary `
            -Hint 'Run: node vscode-extension/scripts/copy-assets.js' `
            -VerboseTail $bndTail
    }

    # 8. Skills index count drift
    $skillsIndex = Join-Path $Script:ROOT 'Skills.md'
    if (Test-Path $skillsIndex) {
        $diskCount = @(Get-ChildItem -Path (Join-Path $Script:ROOT '.github/skills') -Recurse -Filter 'SKILL.md' -ErrorAction SilentlyContinue).Count
        $idxText = Get-Content $skillsIndex -Raw -Encoding utf8
        # Match count claims like "82 skills" but not "3-4 skills" / "max N skills" guidance.
        $countMatches = [regex]::Matches($idxText, '(?<![\d\-])(\d{2,})\s+skills')
        $declared = @($countMatches | ForEach-Object { [int]$_.Groups[1].Value } | Sort-Object -Unique)
        $idxOk = ($declared.Count -eq 1) -and ($declared[0] -eq $diskCount)
        $idxSummary = if ($idxOk) {
            "Skills.md declares $diskCount, disk has $diskCount"
        } else {
            "disk=$diskCount declared=[$([string]::Join(',', $declared))]"
        }
        Add-DiagnoseCheck -List $checks -Id 'skills-index' -Label 'Skills.md count matches disk' `
            -Passed $idxOk -Summary $idxSummary `
            -Hint 'Update count strings in Skills.md (description, anti-pattern, directory header, footer)'
    }

    # 9. Install manifest drift (advisory if absent)
    $manifestScript = Join-Path $Script:ROOT 'scripts/install-manifest.ps1'
    $manifestPath = Join-Path $Script:ROOT '.frontier/runtime/install-manifest.json'
    if (Test-Path $manifestScript) {
        if (Test-Path $manifestPath) {
            $mfOutput = & pwsh -NoProfile -File $manifestScript -Action verify 2>&1
            $mfExit = $LASTEXITCODE
            $mfTail = ($mfOutput | Where-Object { $_ -match '^(\s*Missing|\s*User-modified|\s*Status)' } | Select-Object -First 5) -join "`n"
            if ([string]::IsNullOrWhiteSpace($mfTail)) { $mfTail = ($mfOutput | Select-Object -Last 3) -join "`n" }
            $mfSummary = if ($mfExit -eq 0) { 'manifest verified, no missing files' } else { 'install manifest drift detected' }
            Add-DiagnoseCheck -List $checks -Id 'install-manifest' -Label 'Install manifest integrity' `
                -Passed ($mfExit -eq 0) -Summary $mfSummary `
                -Hint 'Run: pwsh scripts/install-manifest.ps1 -Action verify' `
                -VerboseTail $mfTail
        } else {
            Add-DiagnoseCheck -List $checks -Id 'install-manifest' -Label 'Install manifest integrity' `
                -Passed $true -Summary 'no manifest present (advisory)' `
                -Hint 'Run: pwsh scripts/install-manifest.ps1 -Action generate'
        }
    }

    # Render
    $passedCount = @($checks | Where-Object { $_.passed }).Count
    $failedCount = @($checks | Where-Object { -not $_.passed }).Count
    $total = $checks.Count
    $allOk = $failedCount -eq 0

    $result = [PSCustomObject]@{
        ok      = $allOk
        total   = $total
        passed  = $passedCount
        failed  = $failedCount
        checks  = @($checks)
    }

    if ($Script:JsonOutput) {
        Write-CliOutput ($result | ConvertTo-Json -Depth 6)
    } else {
        Write-CliOutput "`n$($C.c)  Frontier Diagnose$($C.n)"
        Write-CliOutput "$($C.d)  Workspace: $Script:ROOT$($C.n)"
        Write-CliOutput "$($C.d)  Result: $passedCount/$total checks passed$($C.n)`n"
        foreach ($chk in $checks) {
            $mark = if ($chk.passed) { "$($C.g)[PASS]$($C.n)" } else { "$($C.r)[FAIL]$($C.n)" }
            Write-CliOutput "  $mark $($chk.label)"
            Write-CliOutput "      $($C.d)$($chk.summary)$($C.n)"
            if (-not $chk.passed -and $chk.hint) {
                Write-CliOutput "      $($C.y)hint: $($chk.hint)$($C.n)"
            }
            if ($verbose -and $chk.verboseTail) {
                foreach ($line in ($chk.verboseTail -split "`n")) {
                    Write-CliOutput "      $($C.d)$line$($C.n)"
                }
            }
        }
        Write-CliOutput ''
        if ($allOk) {
            Write-CliOutput "$($C.g)  All checks passed.$($C.n)`n"
        } else {
            Write-CliOutput "$($C.r)  $failedCount check(s) failed. See hints above.$($C.n)`n"
        }
    }

    if (-not $allOk) { exit 1 }
}
