# Frontier CLI module 'audit': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# AUDIT: Deterministic harness audit
# ---------------------------------------------------------------------------




function Get-HarnessMarkdownFiles([string]$dirPath, [string]$prefix) {
    if (-not (Test-Path $dirPath)) { return @() }

    return @(
        Get-ChildItem -Path $dirPath -Filter '*.md' -File -ErrorAction SilentlyContinue |
            Sort-Object Name |
            ForEach-Object { "$prefix/$($_.Name)" }
    )
}

function Get-HarnessLoopAuditResult([string]$workspaceRoot) {
    $startInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = 'pwsh'
    $startInfo.WorkingDirectory = $workspaceRoot
    $startInfo.RedirectStandardInput = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $startInfo.UseShellExecute = $false
    $startInfo.ArgumentList.Add('-NoProfile')
    $startInfo.ArgumentList.Add('-NonInteractive')
    $startInfo.ArgumentList.Add('-File')
    $startInfo.ArgumentList.Add((Join-Path $Script:INSTALL_RUNTIME_DIR 'frontier-cli.ps1'))
    $startInfo.ArgumentList.Add('loop')
    $startInfo.ArgumentList.Add('gate')
    $startInfo.Environment['FRONTIER_WORKSPACE_ROOT'] = $workspaceRoot

    $execution = Invoke-LoopCheckProcess -StartInfo $startInfo
    $output = $execution.output

    if ($execution.exitCode -eq 0) {
        return [PSCustomObject]@{
            passed = $true
            attribution = 'clear'
            summary = 'Quality loop completed successfully.'
        }
    }

    $summary = if ($output -match 'BLOCK:\s*(.+)') { $Matches[1].Trim() } else { "Quality loop checker failed (exit $($execution.exitCode)): $output" }
    return [PSCustomObject]@{
        passed = $false
        attribution = 'policy'
        summary = $summary
    }
}

function Invoke-HarnessComplianceReport([string]$baseRef = '') {
    $scriptPath = Join-Path $Script:ROOT 'scripts' 'check-harness-compliance.ps1'
    if (-not (Test-Path $scriptPath)) {
        return [PSCustomObject]@{
            available = $false
            passed = $false
            requiresPlan = $false
            failureCount = 0
            lines = @('Harness compliance script missing.')
            summary = 'Harness compliance script missing.'
        }
    }

    $startInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = 'pwsh'
    $startInfo.WorkingDirectory = $Script:ROOT
    $startInfo.RedirectStandardInput = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $startInfo.UseShellExecute = $false
    $startInfo.ArgumentList.Add('-NoProfile')
    $startInfo.ArgumentList.Add('-NonInteractive')
    $startInfo.ArgumentList.Add('-File')
    $startInfo.ArgumentList.Add($scriptPath)
    if (-not [string]::IsNullOrWhiteSpace($baseRef)) {
        $startInfo.ArgumentList.Add('-BaseRef')
        $startInfo.ArgumentList.Add($baseRef)
    }
    $startInfo.ArgumentList.Add('-ReportOnly')

    $execution = Invoke-LoopCheckProcess -StartInfo $startInfo
    $lines = @(($execution.output -split "`r?`n") | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    $failures = @($lines | Where-Object { $_ -match '^\[FAIL\]' })
    $requiresPlan = @($lines | Where-Object { $_ -match 'Requires execution plan:\s+True' }).Count -gt 0
    $summary = if ($execution.exitCode -ne 0) {
        "Harness compliance checker failed (exit $($execution.exitCode)): $($execution.output)"
    } elseif ($failures.Count -gt 0) {
        ($failures[0] -replace '^\[FAIL\]\s*', '').Trim()
    } elseif ($lines.Count -gt 0) {
        $lastLine = ($lines | Select-Object -Last 1)
        ($lastLine -replace '^\[[A-Z]+\]\s*', '').Trim()
    } else {
        'Harness compliance check completed.'
    }

    return [PSCustomObject]@{
        available = $true
        passed = ($execution.exitCode -eq 0 -and $failures.Count -eq 0)
        requiresPlan = $requiresPlan
        failureCount = $failures.Count
        lines = $lines
        summary = $summary
    }
}

function Get-HarnessAuditChecks([string]$workspaceRoot, [string]$baseRef = '') {
    $planFiles = @(Get-HarnessMarkdownFiles (Join-Path $workspaceRoot 'docs' 'execution' 'plans') 'docs/execution/plans')
    $progressFiles = @(Get-HarnessMarkdownFiles (Join-Path $workspaceRoot 'docs' 'execution' 'progress') 'docs/execution/progress')
    $harnessState = Read-JsonFile (Join-Path $Script:FRONTIER_STATE_DIR 'state' 'harness-state.json')
    $threadCount = if ($harnessState -and $harnessState.threads) { @($harnessState.threads).Count } else { 0 }
    $evidenceCount = if ($harnessState -and $harnessState.evidence) { @($harnessState.evidence).Count } else { 0 }
    $loopCheck = Get-HarnessLoopAuditResult -workspaceRoot $workspaceRoot
    $compliance = Invoke-HarnessComplianceReport -baseRef $baseRef

    return @(
        [PSCustomObject]@{
            id = 'execution-plan-present'
            pillar = 'planning'
            label = 'Execution plan linked'
            passed = $planFiles.Count -gt 0
            score = if ($planFiles.Count -gt 0) { 20 } else { 0 }
            maxScore = 20
            attribution = if ($planFiles.Count -gt 0) { 'clear' } else { 'harness' }
            summary = if ($planFiles.Count -gt 0) { "$($planFiles.Count) plan file(s) discovered." } else { 'No execution plan found for the current workspace.' }
        }
        [PSCustomObject]@{
            id = 'progress-log-present'
            pillar = 'planning'
            label = 'Progress log tracked'
            passed = $progressFiles.Count -gt 0
            score = if ($progressFiles.Count -gt 0) { 20 } else { 0 }
            maxScore = 20
            attribution = if ($progressFiles.Count -gt 0) { 'clear' } else { 'harness' }
            summary = if ($progressFiles.Count -gt 0) { "$($progressFiles.Count) progress log(s) discovered." } else { 'No progress log found under docs/execution/progress.' }
        }
        [PSCustomObject]@{
            id = 'loop-complete'
            pillar = 'execution'
            label = 'Loop gate satisfied'
            passed = [bool]$loopCheck.passed
            score = if ($loopCheck.passed) { 20 } else { 0 }
            maxScore = 20
            attribution = [string]$loopCheck.attribution
            summary = [string]$loopCheck.summary
        }
        [PSCustomObject]@{
            id = 'harness-thread-recorded'
            pillar = 'execution'
            label = 'Harness thread captured'
            passed = $threadCount -gt 0
            score = if ($threadCount -gt 0) { 20 } else { 0 }
            maxScore = 20
            attribution = if ($threadCount -gt 0) { 'clear' } else { 'harness' }
            summary = if ($threadCount -gt 0) { "$threadCount thread(s) recorded in harness state." } else { 'Harness state has no recorded threads.' }
        }
        [PSCustomObject]@{
            id = 'evidence-recorded'
            pillar = 'evidence'
            label = 'Evidence captured'
            passed = $evidenceCount -gt 0
            score = if ($evidenceCount -gt 0) { 20 } else { 0 }
            maxScore = 20
            attribution = if ($evidenceCount -gt 0) { 'clear' } else { 'harness' }
            summary = if ($evidenceCount -gt 0) { "$evidenceCount evidence item(s) recorded." } else { 'Harness state has no recorded evidence.' }
        }
        [PSCustomObject]@{
            id = 'plan-compliance'
            pillar = 'planning'
            label = 'Plan compliance script'
            passed = [bool]$compliance.passed
            score = if ($compliance.passed) { 20 } else { 0 }
            maxScore = 20
            attribution = if ($compliance.passed) { 'clear' } else { 'harness' }
            summary = [string]$compliance.summary
            metadata = [PSCustomObject]@{
                requiresPlan = [bool]$compliance.requiresPlan
                available = [bool]$compliance.available
            }
        }
    )
}

function Test-HarnessCheckRequired([string]$checkProfile, [string]$checkId) {
    switch ($checkProfile) {
        'strict' { return $true }
        'balanced' { return $checkId -in @('loop-complete', 'harness-thread-recorded', 'evidence-recorded', 'plan-compliance') }
        default { return $false }
    }
}

function Invoke-AuditCmd {
    $auditTarget = if ($Script:SubArgs.Count -gt 0) { [string]$Script:SubArgs[0] } else { 'harness' }
    if ($auditTarget -notin @('harness')) {
        Write-CliOutput 'Usage: frontier audit harness [--profile strict|balanced|advisory|off] [--disable-check <id>] [--base-ref <branch>]'
        return
    }

    $cfg = Get-FrontierConfig
    $profileOverride = Get-Flag @('--profile') ''
    $disableOverrides = @()
    for ($i = 0; $i -lt $Script:SubArgs.Count; $i++) {
        if ($Script:SubArgs[$i] -eq '--disable-check' -and ($i + 1) -lt $Script:SubArgs.Count) {
            $disableOverrides += @(ConvertTo-StringArray $Script:SubArgs[$i + 1])
        }
    }
    $enforcementProfile = Get-HarnessEnforcementProfile -cfg $cfg -override $profileOverride
    $disabledChecks = Get-HarnessDisabledChecks -cfg $cfg -overrides $disableOverrides
    $baseRef = Get-Flag @('--base-ref') ''

    $allChecks = @(Get-HarnessAuditChecks -workspaceRoot $Script:ROOT -baseRef $baseRef)
    $enabledChecks = @($allChecks | Where-Object { $_.id -notin $disabledChecks })
    $requiredChecks = @($enabledChecks | Where-Object { Test-HarnessCheckRequired -checkProfile $enforcementProfile -checkId ([string]$_.id) })
    $failedRequiredChecks = @($requiredChecks | Where-Object { -not $_.passed })
    $earned = ($enabledChecks | Measure-Object -Property score -Sum).Sum
    $max = ($enabledChecks | Measure-Object -Property maxScore -Sum).Sum
    $passedChecks = @($enabledChecks | Where-Object { $_.passed }).Count
    $totalChecks = $enabledChecks.Count
    $scorePercent = if ($max -gt 0) { [int][Math]::Round(($earned / $max) * 100) } else { 0 }
    $allowed = $failedRequiredChecks.Count -eq 0

    $result = [PSCustomObject]@{
        target = 'harness'
        profile = $enforcementProfile
        allowed = $allowed
        disabledChecks = @($disabledChecks)
        requiredChecks = @($requiredChecks | ForEach-Object { $_.id })
        failedRequiredChecks = @($failedRequiredChecks | ForEach-Object { $_.id })
        score = [PSCustomObject]@{
            earned = $earned
            max = $max
            percent = $scorePercent
            passedChecks = $passedChecks
            totalChecks = $totalChecks
        }
        checks = $enabledChecks
    }

    if ($Script:JsonOutput) {
        $json = $result | ConvertTo-Json -Depth 12
        Write-CliOutput $json
    } else {
        Write-CliOutput "$($C.c)  Frontier Harness Audit$($C.n)"
        Write-CliOutput "$($C.d)  Profile: $enforcementProfile$($C.n)"
        Write-CliOutput "$($C.d)  Disabled checks: $(if ($disabledChecks.Count -gt 0) { $disabledChecks -join ', ' } else { 'none' })$($C.n)"
        Write-CliOutput "$($C.d)  Score: $scorePercent% ($passedChecks/$totalChecks checks)$($C.n)"
        Write-CliOutput "$($C.d)  Gate: $(if ($allowed) { 'PASS' } else { 'FAIL' })$($C.n)"
        foreach ($check in $enabledChecks) {
            $mark = if ($check.passed) { '[PASS]' } else { '[FAIL]' }
            $requiredMarker = if (Test-HarnessCheckRequired -checkProfile $enforcementProfile -checkId ([string]$check.id)) { 'required' } else { 'advisory' }
            Write-CliOutput "  $mark $($check.label) [$requiredMarker]"
            Write-CliOutput "      $($check.summary)"
        }
    }

    if (-not $allowed -and $enforcementProfile -notin @('advisory', 'off')) {
        exit 1
    }
}
