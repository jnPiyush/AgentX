#!/usr/bin/env pwsh
#Requires -Version 7.4

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:pass = 0
$script:fail = 0
$script:repoRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$script:recommendScript = Join-Path $script:repoRoot 'scripts' 'recommend-skills.ps1'
$script:workspace = Join-Path $PSScriptRoot ('.skill-accounting-behavior-' + [guid]::NewGuid().ToString('N'))
$script:fixture = Join-Path $script:workspace 'fixture-workspace'
$script:pluginHome = Join-Path $script:workspace 'plugin-home'
$script:prompt = 'review code quality and security'

function Assert-True([bool]$Condition, [string]$Label) {
    if ($Condition) { $script:pass++; Write-Host "[PASS] $Label" } else { $script:fail++; Write-Host "[FAIL] $Label" }
}

function Assert-Equal($Actual, $Expected, [string]$Label) {
    Assert-True ($Actual -ceq $Expected) "$Label (expected '$Expected', actual '$Actual')"
}

# A case that throws (for example on a missing field) counts as one failure and the run continues.
function Invoke-Case([string]$Name, [scriptblock]$Body) {
    Write-Host "-- $Name"
    try { & $Body } catch { Assert-True $false "$Name raised: $($_.Exception.Message)" }
}

function Invoke-Recommend([string]$Workspace, [string[]]$Arguments) {
    $info = [System.Diagnostics.ProcessStartInfo]::new('pwsh')
    $info.WorkingDirectory = $script:repoRoot
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.UseShellExecute = $false
    foreach ($name in @('FRONTIER_STATE_ROOT', 'FRONTIER_STATE_WORKSPACE', 'FRONTIER_STATE_AUTHORITY', 'FRONTIER_WORKSPACE_ROOT', 'HVE_PLUGIN_HOME')) {
        [void]$info.Environment.Remove($name)
    }
    # An empty plugin store keeps routing core-only, so only registry skills compete.
    $info.Environment['FRONTIER_PLUGIN_HOME'] = $script:pluginHome
    foreach ($item in @('-NoProfile', '-NonInteractive', '-File', $script:recommendScript) + $Arguments + @('-WorkspaceRoot', $Workspace, '-Json')) {
        $info.ArgumentList.Add([string]$item)
    }
    $process = [System.Diagnostics.Process]::Start($info)
    $stdoutTask = $process.StandardOutput.ReadToEndAsync()
    $stderrTask = $process.StandardError.ReadToEndAsync()
    if (-not $process.WaitForExit(180000)) { $process.Kill($true); throw 'recommend-skills.ps1 did not exit within 180 s' }
    $stdout = $stdoutTask.GetAwaiter().GetResult()
    $stderr = $stderrTask.GetAwaiter().GetResult()
    $json = $null
    if ($stdout.Trim()) { try { $json = $stdout | ConvertFrom-Json -AsHashtable } catch { $json = $null } }
    return [pscustomobject]@{ c = $process.ExitCode; j = $json; err = $stderr.Trim() }
}

# What a host reads: the SKILL.md text as UTF-8 with CRLF -> LF, measured as chars / 4 rounded up.
function Get-LfMeasure([string]$Path) {
    $text = [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8).Replace("`r`n", "`n")
    $digest = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.UTF8Encoding]::new($false).GetBytes($text))).ToLowerInvariant()
    return @{ tokens = [long][Math]::Ceiling($text.Length / 4.0); sha256 = $digest }
}

function Get-SummaryTokens([long]$Full) {
    return [long][Math]::Min($Full, [Math]::Max(120L, [long][Math]::Round($Full * 0.25)))
}

# Registry skill paths are relative to the catalog base; plugin skill paths are absolute.
function Assert-Loadout($Receipt, [long]$MaxTokens, [string]$Base, [string]$Basis, [string]$Label) {
    $loaded = @($Receipt['loaded'])
    $budgetSum = [long](@($loaded | ForEach-Object { $_['budgetTokens'] }) | Measure-Object -Sum).Sum
    $fullSum = [long](@($loaded | ForEach-Object { $_['fullTokens'] }) | Measure-Object -Sum).Sum
    Assert-True ($loaded.Count -ge 1) "$Label loads at least one skill ($(@($loaded | ForEach-Object { $_['id'] }) -join ', '))"
    Assert-True ($Receipt['totalSkills'] -eq $loaded.Count -and $Receipt['totalTokens'] -eq $budgetSum -and $budgetSum -le $MaxTokens) "$Label totalTokens $($Receipt['totalTokens']) is the sum of loaded budgetTokens and <= $MaxTokens"
    Assert-Equal $Receipt['totalFullTokens'] $fullSum "$Label totalFullTokens is the sum of loaded fullTokens"
    foreach ($item in $loaded) {
        $path = [IO.Path]::IsPathRooted($item['path']) ? $item['path'] : (Join-Path $Base $item['path'])
        $measure = Get-LfMeasure $path
        Assert-True ($item['sha256'] -ceq $measure.sha256 -and $item['fullTokens'] -eq $measure.tokens) "$Label $($item['id']) sha256 and fullTokens ($($item['fullTokens'])) match its LF-normalized SKILL.md"
        $summary = Get-SummaryTokens $measure.tokens
        $budget = ($Basis -eq 'full') ? $measure.tokens : $summary
        Assert-True ($item['budgetTokens'] -eq $budget -and $item['loadoutTokens'] -eq $summary) "$Label $($item['id']) budgets $budget tokens with loadoutTokens $summary"
    }
}

function Assert-LegacyReceipt($Receipt, [string]$Prompt, [int]$MaxSkills, [int]$MaxTokens, [string]$Label) {
    $fields = @('version', 'basis', 'estimator', 'generatedAt', 'prompt', 'budget', 'pluginRouting', 'totalSkills', 'totalTokens',
        'totalFullTokens', 'loaded', 'deferred', 'receiptPath')
    Assert-Equal (@($fields | Where-Object { -not $Receipt.Contains($_) }) -join ',') '' "$Label receipt keeps every legacy field and adds basis fields"
    Assert-True ($Receipt['prompt'] -ceq $Prompt -and $Receipt['budget']['maxSkills'] -eq $MaxSkills -and $Receipt['budget']['maxTokens'] -eq $MaxTokens) "$Label receipt echoes the prompt and budget"
    $expectedPath = Join-Path $script:workspace '.frontier' 'state' 'skills-loadout.json'
    $stored = (Test-Path -LiteralPath $expectedPath -PathType Leaf) ? (Get-Content -LiteralPath $expectedPath -Raw | ConvertFrom-Json -AsHashtable) : $null
    Assert-True ($Receipt['receiptPath'] -eq $expectedPath -and $null -ne $stored -and $stored['basis'] -ceq $Receipt['basis'] -and $stored['totalTokens'] -eq $Receipt['totalTokens']) "$Label receipt file at <state>/state/skills-loadout.json matches stdout"
}

Write-Host ''
Write-Host 'Skill accounting behavior tests'
Write-Host '==============================='

New-Item -ItemType Directory -Path (Join-Path $script:workspace '.frontier' 'state') -Force | Out-Null
try {
    [IO.File]::WriteAllText((Join-Path $script:workspace '.frontier' 'config.json'), "{`"provider`":`"local`"}`n", [Text.UTF8Encoding]::new($false))

    Invoke-Case 'full basis is the default and every loaded body is measured' {
        $r = Invoke-Recommend $script:workspace @('-Prompt', $script:prompt, '-MaxSkills', '10', '-MaxTokens', '4000')
        Assert-Equal $r.c 0 "recommend-skills exits 0 ($($r.err))"
        Assert-True ($r.j['version'] -eq 1 -and $r.j['basis'] -ceq 'full') 'receipt version 1 defaults to basis full'
        Assert-True ($r.j['estimator']['name'] -ceq 'chars-div-4' -and $r.j['estimator']['version'] -eq 1) 'estimator is chars-div-4 version 1'
        Assert-Equal $r.j['pluginRouting']['status'] 'core-only' 'an empty plugin store keeps routing core-only'
        Assert-Loadout $r.j 4000 $script:repoRoot 'full' 'full basis'
        Assert-LegacyReceipt $r.j $script:prompt 10 4000 'full basis'
    }

    Invoke-Case 'a skill larger than MaxTokens is deferred, never partially loaded' {
        $r = Invoke-Recommend $script:workspace @('-Prompt', $script:prompt, '-MaxSkills', '3', '-MaxTokens', '200')
        Assert-Equal $r.c 0 "recommend-skills -MaxTokens 200 exits 0 ($($r.err))"
        Assert-True (@($r.j['loaded'] | Where-Object { $_['budgetTokens'] -gt 200 }).Count -eq 0 -and $r.j['totalTokens'] -le 200) 'nothing over 200 tokens loads at MaxTokens 200'
        $oversized = @($r.j['deferred'] | Where-Object { $_['budgetTokens'] -gt 200 })
        $wrong = @($oversized | Where-Object { $_['reason'] -cne 'exceeds-budget' } | ForEach-Object { "$($_['id'])=$($_['reason'])" })
        Assert-True ($oversized.Count -ge 1 -and $wrong.Count -eq 0) "every oversized candidate is deferred as exceeds-budget ($($oversized.Count) deferred; wrong: $($wrong -join ', '))"
    }

    Invoke-Case 'summary basis budgets the legacy compact estimate' {
        $r = Invoke-Recommend $script:workspace @('-Prompt', $script:prompt, '-MaxSkills', '3', '-MaxTokens', '1200', '-Basis', 'summary')
        Assert-Equal $r.c 0 "recommend-skills -Basis summary exits 0 ($($r.err))"
        Assert-Equal $r.j['basis'] 'summary' 'the receipt is labelled summary'
        Assert-True ($r.j['totalSkills'] -le 3 -and $r.j['totalFullTokens'] -ge $r.j['totalTokens']) 'summary loads at most 3 skills and totalFullTokens >= totalTokens'
        Assert-Loadout $r.j 1200 $script:repoRoot 'summary' 'summary basis'
        Assert-LegacyReceipt $r.j $script:prompt 3 1200 'summary basis'
    }

    Invoke-Case 'a fixture registry: CRLF bodies hash as LF and unreadable skills never load' {
        $skillDir = Join-Path $script:fixture '.github' 'skills' 'fixture' 'tiny-skill'
        $registryDir = Join-Path $script:fixture '.github' 'registries'
        New-Item -ItemType Directory -Path $skillDir, $registryDir, (Join-Path $script:fixture '.frontier' 'state') -Force | Out-Null
        $body = "---`r`nname: tiny-skill`r`ndescription: Fixture skill for accounting tests.`r`n---`r`n`r`n# Tiny skill`r`n`r`nProve full-body accounting.`r`n"
        $skillPath = Join-Path $skillDir 'SKILL.md'
        [IO.File]::WriteAllText($skillPath, $body, [Text.UTF8Encoding]::new($false))
        $registry = [ordered]@{ skills = @(
                [ordered]@{ id = 'fixture/tiny-skill'; name = 'tiny-skill'; category = 'fixture'; path = '.github/skills/fixture/tiny-skill/SKILL.md'; description = 'Fixture skill for accounting tests.' }
                [ordered]@{ id = 'fixture/missing-skill'; name = 'missing-skill'; category = 'fixture'; path = '.github/skills/fixture/missing-skill/SKILL.md'; description = 'Fixture skill whose body is missing.' }
            ) }
        [IO.File]::WriteAllText((Join-Path $registryDir 'skills.json'), (ConvertTo-Json -InputObject $registry -Depth 5), [Text.UTF8Encoding]::new($false))
        $r = Invoke-Recommend $script:fixture @('-Prompt', 'fixture', '-MaxSkills', '3', '-MaxTokens', '1200')
        Assert-Equal $r.c 0 "recommend-skills on the fixture registry exits 0 ($($r.err))"
        $tiny = @($r.j['loaded'] | Where-Object { $_['id'] -ceq 'fixture/tiny-skill' })
        $lfLength = $body.Replace("`r`n", "`n").Length
        Assert-True ($tiny.Count -eq 1 -and $tiny[0]['fullTokens'] -eq [long][Math]::Ceiling($lfLength / 4.0)) 'the fixture skill loads with fullTokens = ceil(LF chars / 4)'
        $rawDigest = (Get-FileHash -LiteralPath $skillPath -Algorithm SHA256).Hash.ToLowerInvariant()
        Assert-True ($tiny.Count -eq 1 -and $tiny[0]['sha256'] -ceq (Get-LfMeasure $skillPath).sha256 -and $tiny[0]['sha256'] -cne $rawDigest) 'sha256 digests the LF-normalized body, not the CRLF bytes'
        $missing = @($r.j['deferred'] | Where-Object { $_['id'] -ceq 'fixture/missing-skill' })
        Assert-True ($missing.Count -eq 1 -and $missing[0]['reason'] -ceq 'unreadable' -and $null -eq $missing[0]['sha256'] -and $null -eq $missing[0]['budgetTokens']) 'an unreadable skill is deferred as unreadable without a digest'
        Assert-True (@($r.j['loaded'] | Where-Object { $_['id'] -ceq 'fixture/missing-skill' }).Count -eq 0) 'an unreadable skill never loads'
        Assert-Loadout $r.j 1200 $script:fixture 'full' 'fixture registry'
    }

    Invoke-Case 'an unknown basis is rejected' {
        $r = Invoke-Recommend $script:workspace @('-Prompt', $script:prompt, '-Basis', 'bogus')
        Assert-True ($r.c -ne 0) "-Basis bogus exits non-zero (exit $($r.c))"
    }
} finally {
    Remove-Item -LiteralPath $script:workspace -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
Write-Host "Skill accounting behavior tests: $script:pass passed, $script:fail failed"
if ($script:fail -gt 0) {
    exit 1
}

exit 0
