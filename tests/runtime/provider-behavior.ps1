#!/usr/bin/env pwsh
# Provider behavior tests for local and GitHub CLI paths

param([switch]$ProjectIdentityOnly, [switch]$PromotionOnly, [switch]$BoundaryOnly)

$ErrorActionPreference = 'Stop'
$script:pass = 0
$script:fail = 0
$script:repoRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent

# The CLI keeps its functions in .frontier/runtime/cli/*.ps1; parse the entry point and every module together.
function Get-FrontierCliAst([ref]$Tokens, [ref]$ParseErrors) {
    $files = @((Join-Path $script:repoRoot '.frontier/runtime/frontier-cli.ps1')) + @(Get-ChildItem -LiteralPath (Join-Path $script:repoRoot '.frontier/runtime/cli') -Filter '*.ps1' -File | Sort-Object Name | ForEach-Object FullName)
    $text = ($files | ForEach-Object { Get-Content -LiteralPath $_ -Raw -Encoding utf8 }) -join "`n"
    return [System.Management.Automation.Language.Parser]::ParseInput($text, $Tokens, $ParseErrors)
}

function Assert-True($condition, $message) {
    if ($condition) {
        Write-Host " [PASS] $message" -ForegroundColor Green
        $script:pass++
    } else {
        Write-Host " [FAIL] $message" -ForegroundColor Red
        $script:fail++
    }
}

function Test-ProjectIssueIdentity {
    Set-StrictMode -Version Latest
    $tokens = $null
    $parseErrors = $null
    $ast = Get-FrontierCliAst ([ref]$tokens) ([ref]$parseErrors)
    if ($parseErrors.Count) { throw ($parseErrors -join "`n") }
    foreach ($name in @('Test-GitHubProjectIssueIdentity', 'Get-GitHubProjectIssueItem', 'Get-GitHubProjectIssueStatusMap')) {
        $definition = $ast.Find({ param($node)
            $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name
        }, $true)
        if ($definition) { . ([scriptblock]::Create($definition.Extent.Text)) }
    }
    function Assert-GitHubCliAvailable {}
    function Get-GitHubProjectNumber { return 4 }
    function Get-GitHubProjectOwner { return 'test-owner' }
    function Get-GitHubRepoSlug { return $testRepo }
    function gh { return ($testItems | ConvertTo-Json -Depth 10 -Compress) }

    $testRepo = 'test-owner/test-repo'
    $validItem = [pscustomobject]@{
        id = 'TARGET'; status = 'Ready'
        content = [pscustomobject]@{ number = 42; type = 'Issue'; repository = $testRepo; url = "https://github.com/$testRepo/issues/42" }
    }
    $invalidCases = @(
        @{ name = 'other repository'; repo = 'other-owner/other-repo'; url = 'https://github.com/other-owner/other-repo/issues/42' },
        @{ name = 'conflicting URL'; repo = $testRepo; url = 'https://github.com/other-owner/other-repo/issues/42' },
        @{ name = 'untrusted host'; repo = $testRepo; url = "https://example.com/$testRepo/issues/42" },
        @{ name = 'host suffix'; repo = $testRepo; url = "https://github.com.example.com/$testRepo/issues/42" },
        @{ name = 'insecure URL'; repo = $testRepo; url = "http://github.com/$testRepo/issues/42" },
        @{ name = 'pull request'; repo = $testRepo; url = "https://github.com/$testRepo/pull/42" },
        @{ name = 'wrong URL number'; repo = $testRepo; url = "https://github.com/$testRepo/issues/420" },
        @{ name = 'query suffix'; repo = $testRepo; url = "https://github.com/$testRepo/issues/42?x=1" },
        @{ name = 'fragment suffix'; repo = $testRepo; url = "https://github.com/$testRepo/issues/42#note" },
        @{ name = 'missing URL'; repo = $testRepo; url = '' }
    )
    foreach ($case in $invalidCases) {
        $foreignItem = [pscustomobject]@{
            id = 'FOREIGN'; status = 'Done'
            content = [pscustomobject]@{ number = 42; type = 'Issue'; repository = $case.repo; url = $case.url }
        }
        $testItems = @{ items = @($foreignItem, $validItem) }
        $selected = Get-GitHubProjectIssueItem 42
        Assert-True ($selected.id -eq 'TARGET') "project item rejects $($case.name) before target"
        $testItems = @{ items = @($validItem, $foreignItem) }
        $statusMap = Get-GitHubProjectIssueStatusMap
        Assert-True ($statusMap[42] -eq 'Ready') "project status rejects $($case.name) after target"
    }
    $testItems = @{ items = @($validItem) }
    $validItem.content.PSObject.Properties.Remove('repository')
    Assert-True ((Get-GitHubProjectIssueItem 42).id -eq 'TARGET') 'canonical issue URL works without repository metadata'
    $validItem.content.url = 'https://github.com/TEST-OWNER/TEST-REPO/issues/42'
    Assert-True ((Get-GitHubProjectIssueItem 42).id -eq 'TARGET') 'GitHub repository identity is case insensitive'
    foreach ($invalidRepo in @('', 'test-owner', '../test-repo', 'test-owner/*', 'test-owner/test-repo/issues/42')) {
        $testRepo = $invalidRepo
        Assert-True ($null -eq (Get-GitHubProjectIssueItem 42)) "item fails closed for invalid repo '$invalidRepo'"
        Assert-True ((Get-GitHubProjectIssueStatusMap).Count -eq 0) "status map fails closed for invalid repo '$invalidRepo'"
    }
    $testRepo = 'test-owner/test-repo'
    foreach ($invalidNumber in @('not-a-number', '42.1', '042', '2147483648', '-1', '0')) {
        $validItem.content.number = $invalidNumber
        Assert-True ($null -eq (Get-GitHubProjectIssueItem 42)) "item rejects invalid content number '$invalidNumber'"
        Assert-True ((Get-GitHubProjectIssueStatusMap).Count -eq 0) "status map rejects invalid content number '$invalidNumber'"
    }
    $validItem.content.number = 42
    $validItem.content.type = 'PullRequest'
    Assert-True ($null -eq (Get-GitHubProjectIssueItem 42)) 'non-issue content cannot supply a project item'
    Assert-True ((Get-GitHubProjectIssueStatusMap).Count -eq 0) 'non-issue content cannot supply issue status'
}

function Test-LearningPromotion {
    $tokens = $null
    $parseErrors = $null
    $ast = Get-FrontierCliAst ([ref]$tokens) ([ref]$parseErrors)
    $definition = $ast.Find({ param($node)
        $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Invoke-LessonsPromote'
    }, $true)
    . ([scriptblock]::Create($definition.Extent.Text))
    $processDefinition = $ast.Find({ param($node)
        $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Invoke-LoopCheckProcess'
    }, $true)
    . ([scriptblock]::Create($processDefinition.Extent.Text))
    . (Join-Path $script:repoRoot '.frontier/runtime/workspace-state.ps1')
    $script:INSTALL_RUNTIME_DIR = Join-Path $script:repoRoot '.frontier/runtime'
    function Get-Flag { return '' }
    function Test-Flag([string[]]$names) { return '--dry-run' -in $names }
    function Write-CliOutput([string]$message) { Write-Output $message }
    function Resolve-FrontierRuntimeScript([string]$relativePath) { return (Join-Path $script:repoRoot $relativePath) }
    $script:SubArgs = @('--dry-run')
    Set-Variable -Name C -Value @{ c = ''; y = ''; n = ''; d = ''; r = ''; g = '' }
    $tempRoot = Join-Path ([IO.Path]::GetTempPath()) "frontier-promotion-test-$([guid]::NewGuid().ToString('N'))"
    $script:ROOT = $tempRoot
    $script:FRONTIER_STATE_DIR = Join-Path $tempRoot '.frontier'
    $learningDir = Join-Path $tempRoot 'docs/artifacts/learnings'
    New-Item -ItemType Directory -Path $learningDir -Force | Out-Null
    $fixtures = @{
        eligible = "confidence: 0.95`nobservations: 7`nstatus: reviewed"
        quoted = "confidence: '0.85' # calibrated`r`nobservations: 4 # repeated`r`nstatus: 'reviewed'"
        promoted = "confidence: 0.95`nobservations: 7`nstatus: promoted"
        archived = "confidence: 0.95`nobservations: 7`nstatus: 'archived' # retained"
        low = "confidence: 0.4`nobservations: 12`nstatus: draft"
        few = "confidence: 0.97`nobservations: 2`nstatus: reviewed"
    }
    try {
        foreach ($fixture in $fixtures.GetEnumerator()) {
            [IO.File]::WriteAllText((Join-Path $learningDir "LEARNING-$($fixture.Key).md"), "---`n$($fixture.Value)`n---`n# Learning $($fixture.Key)`n")
        }
        $before = @(Get-ChildItem $learningDir | Get-FileHash | Select-Object -ExpandProperty Hash)
        Push-Location $tempRoot
        try { $output = (Invoke-LessonsPromote) -join "`n" }
        finally { Pop-Location }
        Assert-True ($output -match 'would promote LEARNING-eligible.md') 'multiline frontmatter meets automatic promotion thresholds'
        Assert-True ($output -match 'would promote LEARNING-quoted.md') 'YAML quoted values, comments and CRLF retain promotion eligibility'
        Assert-True ($output -match 'conf=0.95, obs=7') 'promotion reports actual confidence and observations'
        foreach ($name in @('promoted', 'archived', 'low', 'few')) {
            Assert-True ($output -notmatch "would promote LEARNING-$name.md") "automatic promotion excludes $name learning"
        }
        Assert-True ($output -match 'promoted=2 skipped=4') 'dry-run reports exact eligible and skipped counts'
        $metadataLearning = Join-Path $learningDir 'LEARNING-metadata-title.md'
        [IO.File]::WriteAllText($metadataLearning, "---`ntitle: Metadata title survives promotion`nconfidence: 0.9`nobservations: 3`nstatus: reviewed`n---`n## Summary`nA template-shaped learning.`n")
        Push-Location $tempRoot
        try { $metadataOutput = (Invoke-LessonsPromote) -join "`n" }
        finally { Pop-Location }
        Assert-True ($metadataOutput -match 'Metadata title survives promotion \(LEARNING \[LEARNING-metadata-title\]') 'learning promotion preserves a frontmatter title without an H1'
        Remove-Item -LiteralPath $metadataLearning -Force

        $templateDirectory = Join-Path $tempRoot '.github/templates'
        New-Item -ItemType Directory -Path $templateDirectory, (Join-Path $tempRoot '.github/skills') -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $script:repoRoot '.github/templates/LEARNING-TEMPLATE.md') -Destination $templateDirectory
        $generatorOutput = & pwsh -NoProfile -File (Join-Path $script:repoRoot 'scripts/generate-registries.ps1') -RepoRoot $tempRoot 2>&1
        Assert-True ($LASTEXITCODE -eq 0) "template registry generation succeeds: $generatorOutput"
        $templateRegistry = Get-Content -LiteralPath (Join-Path $tempRoot '.github/registries/templates.json') -Raw | ConvertFrom-Json
        $entry = @($templateRegistry.templates)[0]
        Assert-True ($entry.declaredInputs -contains 'issue' -and $entry.titlePlaceholders -contains 'Title' -and $entry.sections -contains 'Guidance') 'registry keeps inputs after frontmatter and reads metadata title placeholders'
        Assert-True ($output -match 'LEARNING-archived.md \(conf=0.95, obs=7, status=archived\)') 'skipped learning retains real metadata'
        Assert-True (-not (Test-Path (Join-Path $tempRoot 'memories'))) 'dry-run does not write conventions'
        $after = @(Get-ChildItem $learningDir | Get-FileHash | Select-Object -ExpandProperty Hash)
        Assert-True (-not (Compare-Object $before $after)) 'dry-run leaves source learning bytes unchanged'
        function Test-Flag { param($Names) return $false }
        $body = @('# Body fixture', '', 'status: draft', '', '```yaml', 'status: example', '```', '') -join "`n"
        foreach ($header in @("status: >-`n  reviewed", '"status": "reviewed"', '')) {
            Get-ChildItem -LiteralPath $learningDir | Remove-Item
            $learningPath = Join-Path $learningDir 'LEARNING-write.md'
            [IO.File]::WriteAllText($learningPath, "---`nconfidence: 0.95`nobservations: 7`n$header`n---`n$body")
            Push-Location $tempRoot
            try {
                $null = Invoke-LessonsPromote
                $promotedContent = [IO.File]::ReadAllText($learningPath)
                $headerMatch = [regex]::Match($promotedContent, '(?s)\A---\n(?<yaml>.*?)\n---\n')
                $parsedHeader = $headerMatch.Groups['yaml'].Value | & node (Join-Path $script:repoRoot 'scripts/parse-yaml.js') | ConvertFrom-Json
                Assert-True ($parsedHeader.status -ceq 'promoted') 'actual promotion serializes YAML status'
                Assert-True ($promotedContent.Substring($headerMatch.Length) -ceq $body) 'actual promotion preserves body bytes and example status fields'
                $conventionsPath = Join-Path $tempRoot 'memories/conventions.md'
                $beforeRepeat = [IO.File]::ReadAllText($conventionsPath)
                $null = Invoke-LessonsPromote
                Assert-True ([IO.File]::ReadAllText($conventionsPath) -ceq $beforeRepeat) 'repeated promotion does not append another convention'
                [IO.File]::WriteAllText($learningPath, "---`nconfidence: 0.95`nobservations: 7`nstatus: reviewed`n---`n$body")
                $null = Invoke-LessonsPromote
                Assert-True ([IO.File]::ReadAllText($conventionsPath) -ceq $beforeRepeat) 'interrupted promotion retry deduplicates an already appended learning'
                $lease = [IO.File]::Open((Join-Path $script:FRONTIER_STATE_DIR 'state/lesson-promotion.lock'),
                    [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
                $busyRejected = $false
                try { $null = Invoke-LessonsPromote } catch { $busyRejected = $_.Exception.Message -match 'Another lesson promotion is active' }
                finally { $lease.Dispose() }
                Assert-True $busyRejected 'concurrent promotion fails promptly instead of waiting or losing memory'
            } finally { Pop-Location }
        }
        Get-ChildItem -LiteralPath $learningDir | Remove-Item
        foreach ($invalid in @(
            'confidence: [', "confidence: 0.95`nconfidence: 0.99", 'confidence: true',
            'confidence: 1.2', 'confidence: .nan', "confidence: 0.95`nobservations: 3.5",
            "confidence: 0.95`nobservations: 7`nstatus: [archived, reviewed]"
        )) {
            [IO.File]::WriteAllText((Join-Path $learningDir 'LEARNING-invalid.md'), "---`n$invalid`n---`n# Invalid learning`n")
            $rejected = $false
            Push-Location $tempRoot
            try { $null = Invoke-LessonsPromote }
            catch { $rejected = $true }
            finally { Pop-Location }
            Assert-True $rejected "invalid promotion metadata fails closed: $($invalid -replace '\r?\n', '; ')"
        }
        $entryRoot = Join-Path $tempRoot 'entry-workspace'
        $entryLearning = Join-Path $entryRoot 'docs/artifacts/learnings/LEARNING-entry.md'
        [void][IO.Directory]::CreateDirectory((Split-Path $entryLearning -Parent))
        [IO.File]::WriteAllText($entryLearning, "---`nconfidence: 0.95`nobservations: 3`nstatus: reviewed`n---`n# Entry-point learning`n")
        foreach ($dry in @($true, $false)) {
            $start = [Diagnostics.ProcessStartInfo]::new('pwsh')
            $start.WorkingDirectory = $script:repoRoot
            foreach ($argument in @('-NoProfile', '-NonInteractive', '-File',
                (Join-Path $script:repoRoot '.frontier/runtime/frontier-cli.ps1'), 'lessons', 'promote', 'entry')) {
                $start.ArgumentList.Add($argument)
            }
            if ($dry) { $start.ArgumentList.Add('--dry-run') }
            foreach ($name in @('FRONTIER_STATE_ROOT', 'FRONTIER_STATE_WORKSPACE', 'FRONTIER_STATE_AUTHORITY')) {
                [void]$start.Environment.Remove($name)
            }
            $start.Environment['FRONTIER_WORKSPACE_ROOT'] = $entryRoot
            $result = Invoke-LoopCheckProcess -StartInfo $start -TimeoutMilliseconds 60000
            Assert-True ($result.exitCode -eq 0) "real promotion entry point succeeds (dry=$dry): $($result.output)"
            if ($dry) {
                Assert-True ($result.output -match 'would promote LEARNING-entry.md') 'real dry-run resolves its dependencies and selected workspace'
                Assert-True (-not [IO.File]::Exists((Join-Path $entryRoot 'memories/conventions.md'))) 'real dry-run leaves memory untouched'
            } else {
                Assert-True ([IO.File]::ReadAllText($entryLearning) -match 'status: promoted') 'real promotion writes the source status'
                Assert-True ([IO.File]::ReadAllText((Join-Path $entryRoot 'memories/conventions.md')) -match 'LEARNING-entry') 'real promotion writes memory in the bound workspace'
            }
        }
    } finally {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
}

function Test-ProviderBoundaryContracts {
    Set-StrictMode -Version Latest
    $tokens = $null; $errors = $null
    $ast = Get-FrontierCliAst ([ref]$tokens) ([ref]$errors)
    foreach ($name in @('ConvertFrom-AdoMcpToolResult', 'Get-ConfigValue', 'Invoke-GitHubCli',
        'Get-GitHubIssue', 'Get-ProviderIssues', 'Convert-GitHubIssueToFrontierIssue', 'ConvertFrom-GitHubCliJson',
        'Convert-GitHubIssueStateToIssueState', 'Get-IssueDeps', 'Get-UnresolvedIssueDependencies')) {
        $definition = $ast.Find({ param($node)
            $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name
        }, $true)
        if (-not $definition) { throw "Missing provider function: $name" }
        . ([scriptblock]::Create($definition.Extent.Text))
    }
    $item = [pscustomobject]@{ id = 501; fields = [pscustomobject]@{ 'System.Title' = 'Text result' } }
    $textResult = [pscustomobject]@{ content = @([pscustomobject]@{ type = 'text'; text = ($item | ConvertTo-Json -Depth 5) }) }
    Assert-True ((ConvertFrom-AdoMcpToolResult $textResult).id -eq 501) 'text-only MCP results work under strict mode'
    Assert-True ((ConvertFrom-AdoMcpToolResult ([pscustomobject]@{ structuredContent = $item })).id -eq 501) 'structured-only MCP results still work'
    foreach ($bad in @($null, [pscustomobject]@{ content = @() },
        [pscustomobject]@{ content = @([pscustomobject]@{ type = 'text'; text = 'not JSON' }) })) {
        $rejected = $false
        try { $null = ConvertFrom-AdoMcpToolResult $bad } catch { $rejected = $true }
        Assert-True $rejected 'missing or malformed MCP payload remains an explicit error'
    }

    function Assert-GitHubCliAvailable {}
    function Get-GitHubRepoSlug { 'configured/target' }
    function Get-FrontierProvider { 'github' }
    function Test-GitHubProjectConfigured { $false }
    $calls = [Collections.Generic.List[string]]::new()
    function gh {
        $calls.Add(($args -join ' '))
        $global:LASTEXITCODE = 0
        $issue = @{ number = 42; title = 'Configured target'; body = ''; state = 'OPEN'; labels = @(); url = 'https://github.com/configured/target/issues/42' }
        if ($args -contains 'list') { ConvertTo-Json -InputObject @($issue) -Depth 5 -Compress }
        else { $issue | ConvertTo-Json -Depth 5 -Compress }
    }
    $null = Get-GitHubIssue 42
    $null = Get-ProviderIssues
    Assert-True ($calls.Count -eq 2 -and @($calls | Where-Object { $_ -notmatch '-R configured/target' }).Count -eq 0) 'GitHub list and readback use the configured repository'
    function gh {
        $global:LASTEXITCODE = 0
        Write-Error 'fixture gh warning on stderr' -ErrorAction Continue
        $issue = @{ number = 7; title = 'Warned'; body = ''; state = 'OPEN'; labels = @(); url = 'https://github.com/configured/target/issues/7' }
        if ($args -contains 'list') { ConvertTo-Json -InputObject @($issue) -Depth 5 -Compress }
        else { $issue | ConvertTo-Json -Depth 5 -Compress }
    }
    Assert-True ((Get-GitHubIssue 7).number -eq 7 -and @(Get-ProviderIssues)[0].number -eq 7) 'GitHub stderr warnings do not corrupt successful JSON reads'
    function gh { $global:LASTEXITCODE = 0; Write-Error 'fixture warning only' -ErrorAction Continue }
    foreach ($read in @({ Get-GitHubIssue 7 }, { Get-ProviderIssues })) {
        $emptyRejected = $false
        try { $null = & $read } catch { $emptyRejected = $_.Exception.Message -match 'no JSON output' }
        Assert-True $emptyRejected 'a successful gh exit with only stderr is an explicit read failure'
    }
    function gh { $global:LASTEXITCODE = 1; 'fixture provider failure' }
    $fetchFailed = $false
    try { $null = Get-ProviderIssues } catch { $fetchFailed = $_.Exception.Message -match 'fixture provider failure' }
    Assert-True $fetchFailed 'provider list failure is not an empty successful backlog'

    $script:dependency = [pscustomobject]@{ number = 1; state = 'open'; title = 'Older blocker' }
    function Get-ProviderIssue { param($num) return $script:dependency }
    $dependent = [pscustomobject]@{ number = 250; dependencies = @(1); body = '' }
    Assert-True (@(Get-UnresolvedIssueDependencies $dependent @()).Count -eq 1) 'an open dependency outside the first page blocks readiness'
    $script:dependency = [pscustomobject]@{ number = 1; state = 'closed'; title = 'Older blocker' }
    Assert-True (@(Get-UnresolvedIssueDependencies $dependent @()).Count -eq 0) 'a separately resolved closed dependency permits readiness'
    $script:dependency = $null
    Assert-True (@(Get-UnresolvedIssueDependencies $dependent @()).Count -eq 1) 'a missing local dependency blocks readiness'
    function Get-ProviderIssue { param($num) throw 'fixture read denied' }
    $dependencyFailed = $false
    try { $null = Get-UnresolvedIssueDependencies $dependent @() } catch { $dependencyFailed = $true }
    Assert-True $dependencyFailed 'unreadable dependencies cannot silently become ready'
    function gh { $global:LASTEXITCODE = 1; 'GraphQL: Could not resolve to an Issue with the number of 1. (repository.issue)' }
    function Get-ProviderIssue { param($num) Get-GitHubIssue $num }
    $remoteMissing = $false
    try { $null = Get-UnresolvedIssueDependencies $dependent @() }
    catch { $remoteMissing = $_.Exception.Message -match 'Could not resolve to an Issue' }
    Assert-True $remoteMissing 'a remote not-found dependency fails readiness explicitly through the real GitHub read wrapper'
}

if (-not $ProjectIdentityOnly -and -not $PromotionOnly) { Test-ProviderBoundaryContracts }
if ($BoundaryOnly) {
    Write-Host "Results: $($script:pass)/$($script:pass + $script:fail) passed"
    exit $script:fail
}
if (-not $PromotionOnly) { Test-ProjectIssueIdentity }
if ($ProjectIdentityOnly) {
    Write-Host "Results: $($script:pass)/$($script:pass + $script:fail) passed"
    exit $script:fail
}
Test-LearningPromotion
if ($PromotionOnly) {
    Write-Host "Results: $($script:pass)/$($script:pass + $script:fail) passed"
    exit $script:fail
}

function New-TestWorkspace([string]$name) {
    $root = Join-Path ([System.IO.Path]::GetTempPath()) ("agentx-provider-test-{0}-{1}" -f $name, [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $root -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $root '.frontier\runtime') -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $root '.frontier') -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $root 'scripts') -Force | Out-Null
    Copy-Item (Join-Path $script:repoRoot '.frontier\runtime\frontier.ps1') (Join-Path $root '.frontier\runtime\frontier.ps1') -Force
    Copy-Item (Join-Path $script:repoRoot '.frontier\runtime\frontier-cli.ps1') (Join-Path $root '.frontier\runtime\frontier-cli.ps1') -Force
    Copy-Item (Join-Path $script:repoRoot '.frontier\runtime\cli') (Join-Path $root '.frontier\runtime\cli') -Recurse -Force
    Copy-Item (Join-Path $script:repoRoot '.frontier\runtime\workspace-state.ps1') (Join-Path $root '.frontier\runtime\workspace-state.ps1') -Force
    Copy-Item (Join-Path $script:repoRoot '.frontier\runtime\loop-engineering.ps1') (Join-Path $root '.frontier\runtime\loop-engineering.ps1') -Force
    Copy-Item (Join-Path $script:repoRoot '.frontier\runtime\loop-static-checks.js') (Join-Path $root '.frontier\runtime\loop-static-checks.js') -Force
    Copy-Item (Join-Path $script:repoRoot '.frontier\runtime\local-issue-manager.ps1') (Join-Path $root '.frontier\runtime\local-issue-manager.ps1') -Force
    Copy-Item (Join-Path $script:repoRoot 'scripts\score-code-quality.ps1') (Join-Path $root 'scripts\score-code-quality.ps1') -Force
    return $root
}

function Remove-TestWorkspace([string]$root) {
    if ($root -and (Test-Path $root)) {
        Remove-Item $root -Recurse -Force
    }
}

function Invoke-Frontier([string]$root, [string[]]$arguments, [hashtable]$environment = @{}) {
    $startInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = 'pwsh'
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $startInfo.UseShellExecute = $false
    $startInfo.ArgumentList.Add('-NoProfile')
    $startInfo.ArgumentList.Add('-File')
    $startInfo.ArgumentList.Add((Join-Path $root '.frontier\runtime\frontier.ps1'))
    foreach ($argument in $arguments) {
        $startInfo.ArgumentList.Add($argument)
    }
    $startInfo.Environment['FRONTIER_WORKSPACE_ROOT'] = $root
    foreach ($entry in $environment.GetEnumerator()) {
        $startInfo.Environment[$entry.Key] = [string]$entry.Value
    }

    $process = [System.Diagnostics.Process]::Start($startInfo)
    $stdout = $process.StandardOutput.ReadToEnd()
    $stderr = $process.StandardError.ReadToEnd()
    $process.WaitForExit()
    return [PSCustomObject]@{
        Output = ($stdout + $stderr)
        ExitCode = $process.ExitCode
    }
}

function Invoke-FrontierWindowsPowerShell([string]$root, [string[]]$arguments, [hashtable]$environment = @{}) {
    $powershellCommand = Get-Command powershell -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -eq $powershellCommand) {
        return [PSCustomObject]@{
            Output = 'SKIP: Windows PowerShell is unavailable on this host.'
            ExitCode = 0
            Skipped = $true
        }
    }

    $startInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = $powershellCommand.Source
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $startInfo.UseShellExecute = $false
    $startInfo.ArgumentList.Add('-NoProfile')
    $startInfo.ArgumentList.Add('-ExecutionPolicy')
    $startInfo.ArgumentList.Add('Bypass')
    $startInfo.ArgumentList.Add('-File')
    $startInfo.ArgumentList.Add((Join-Path $root '.frontier\runtime\frontier.ps1'))
    foreach ($argument in $arguments) {
        $startInfo.ArgumentList.Add($argument)
    }
    $startInfo.Environment['FRONTIER_WORKSPACE_ROOT'] = $root
    foreach ($entry in $environment.GetEnumerator()) {
        $startInfo.Environment[$entry.Key] = [string]$entry.Value
    }

    $process = [System.Diagnostics.Process]::Start($startInfo)
    $stdout = $process.StandardOutput.ReadToEnd()
    $stderr = $process.StandardError.ReadToEnd()
    $process.WaitForExit()
    return [PSCustomObject]@{
        Output = ($stdout + $stderr)
        ExitCode = $process.ExitCode
        Skipped = $false
    }
}

function Invoke-LocalIssueManagerWindowsPowerShell([string]$root, [string[]]$arguments, [hashtable]$environment = @{}) {
    $powershellCommand = Get-Command powershell -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -eq $powershellCommand) {
        return [PSCustomObject]@{
            Output = 'SKIP: Windows PowerShell is unavailable on this host.'
            ExitCode = 0
            Skipped = $true
        }
    }

    $startInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = $powershellCommand.Source
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $startInfo.UseShellExecute = $false
    $startInfo.ArgumentList.Add('-NoProfile')
    $startInfo.ArgumentList.Add('-ExecutionPolicy')
    $startInfo.ArgumentList.Add('Bypass')
    $startInfo.ArgumentList.Add('-File')
    $startInfo.ArgumentList.Add((Join-Path $root '.frontier\runtime\local-issue-manager.ps1'))
    foreach ($argument in $arguments) {
        $startInfo.ArgumentList.Add($argument)
    }
    $startInfo.Environment['FRONTIER_WORKSPACE_ROOT'] = $root
    foreach ($entry in $environment.GetEnumerator()) {
        $startInfo.Environment[$entry.Key] = [string]$entry.Value
    }

    $process = [System.Diagnostics.Process]::Start($startInfo)
    $stdout = $process.StandardOutput.ReadToEnd()
    $stderr = $process.StandardError.ReadToEnd()
    $process.WaitForExit()
    return [PSCustomObject]@{
        Output = ($stdout + $stderr)
        ExitCode = $process.ExitCode
        Skipped = $false
    }
}

function Write-Utf8File([string]$path, [string]$content) {
    [System.IO.File]::WriteAllText($path, $content, [System.Text.Encoding]::UTF8)
}

function Initialize-GitHubMock([string]$root) {
    $toolsDir = Join-Path $root 'mock-tools'
    New-Item -ItemType Directory -Path $toolsDir -Force | Out-Null

    $state = [PSCustomObject]@{
        nextIssueNumber = 300
        failCloseIssueNumbers = @(299)
        issues = @(
            [PSCustomObject]@{ number = 201; title = '[Story] Backlog'; body = 'Backlog item'; state = 'OPEN'; url = 'https://github.com/test-owner/test-repo/issues/201'; labels = @('type:story'); comments = @() },
            [PSCustomObject]@{ number = 202; title = '[Story] Ready'; body = 'Ready item'; state = 'OPEN'; url = 'https://github.com/test-owner/test-repo/issues/202'; labels = @('type:story', 'priority:p1'); comments = @() },
            [PSCustomObject]@{ number = 203; title = '[Story] In Progress'; body = 'In progress item'; state = 'OPEN'; url = 'https://github.com/test-owner/test-repo/issues/203'; labels = @('type:story'); comments = @() },
            [PSCustomObject]@{ number = 299; title = '[Story] Close Failure'; body = 'Close failure item'; state = 'OPEN'; url = 'https://github.com/test-owner/test-repo/issues/299'; labels = @('type:story'); comments = @() }
        )
        project = [PSCustomObject]@{
            number = 4
            id = 'PVT_TEST'
            owner = 'test-owner'
            repo = 'test-owner/test-repo'
            statusField = [PSCustomObject]@{
                id = 'FIELD_STATUS'
                options = @(
                    [PSCustomObject]@{ id = 'OPT_BACKLOG'; name = 'Backlog' },
                    [PSCustomObject]@{ id = 'OPT_READY'; name = 'Ready' },
                    [PSCustomObject]@{ id = 'OPT_IN_PROGRESS'; name = 'In progress' },
                    [PSCustomObject]@{ id = 'OPT_IN_REVIEW'; name = 'In review' },
                    [PSCustomObject]@{ id = 'OPT_DONE'; name = 'Done' }
                )
            }
            items = @(
                [PSCustomObject]@{ id = 'ITEM_201'; title = '[Story] Backlog'; status = 'Backlog'; labels = @('type:story'); repository = 'https://github.com/test-owner/test-repo'; content = [PSCustomObject]@{ number = 201; repository = 'test-owner/test-repo'; title = '[Story] Backlog'; type = 'Issue'; url = 'https://github.com/test-owner/test-repo/issues/201'; body = 'Backlog item' } },
                [PSCustomObject]@{ id = 'ITEM_202'; title = '[Story] Ready'; status = 'Ready'; labels = @('type:story', 'priority:p1'); repository = 'https://github.com/test-owner/test-repo'; content = [PSCustomObject]@{ number = 202; repository = 'test-owner/test-repo'; title = '[Story] Ready'; type = 'Issue'; url = 'https://github.com/test-owner/test-repo/issues/202'; body = 'Ready item' } },
                [PSCustomObject]@{ id = 'ITEM_203'; title = '[Story] In Progress'; status = 'In progress'; labels = @('type:story'); repository = 'https://github.com/test-owner/test-repo'; content = [PSCustomObject]@{ number = 203; repository = 'test-owner/test-repo'; title = '[Story] In Progress'; type = 'Issue'; url = 'https://github.com/test-owner/test-repo/issues/203'; body = 'In progress item' } },
                [PSCustomObject]@{ id = 'ITEM_299'; title = '[Story] Close Failure'; status = 'In review'; labels = @('type:story'); repository = 'https://github.com/test-owner/test-repo'; content = [PSCustomObject]@{ number = 299; repository = 'test-owner/test-repo'; title = '[Story] Close Failure'; type = 'Issue'; url = 'https://github.com/test-owner/test-repo/issues/299'; body = 'Close failure item' } }
            )
        }
    }

    Write-Utf8File (Join-Path $toolsDir 'gh-state.json') ($state | ConvertTo-Json -Depth 20)

    $mockScript = @'
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Args)

$ErrorActionPreference = 'Stop'
$statePath = Join-Path $PSScriptRoot 'gh-state.json'
$state = Get-Content $statePath -Raw | ConvertFrom-Json -Depth 20

    for ($i = 0; $i -lt $Args.Count; $i++) {
        if (($Args[$i] -eq '-R' -or $Args[$i] -eq '--repo') -and ($i + 1) -lt $Args.Count) {
            if ($i -eq 0) {
                $Args = @($Args[2..($Args.Count - 1)])
            } elseif (($i + 2) -le ($Args.Count - 1)) {
                $Args = @($Args[0..($i - 1)] + $Args[($i + 2)..($Args.Count - 1)])
            } else {
                $Args = @($Args[0..($i - 1)])
            }
            break
        }
    }

function Save-State {
    $state | ConvertTo-Json -Depth 20 | Set-Content $statePath -Encoding utf8
}

function Get-ArgValue([string[]]$AllArgs, [string]$Name, [string]$Default = '') {
    for ($i = 0; $i -lt $AllArgs.Count; $i++) {
        if ($AllArgs[$i] -eq $Name -and ($i + 1) -lt $AllArgs.Count) {
            return $AllArgs[$i + 1]
        }
    }
    return $Default
}

function Get-Issue([int]$Number) {
    return ($state.issues | Where-Object { [int]$_.number -eq $Number } | Select-Object -First 1)
}

function Get-ProjectItem([int]$Number) {
    return ($state.project.items | Where-Object { [int]$_.content.number -eq $Number } | Select-Object -First 1)
}

function Get-StatusOption([string]$OptionId) {
    return ($state.project.statusField.options | Where-Object { $_.id -eq $OptionId } | Select-Object -First 1)
}

switch ($Args[0]) {
    'issue' {
        switch ($Args[1]) {
            'create' {
                $title = Get-ArgValue $Args '--title'
                $body = Get-ArgValue $Args '--body'
                $labels = @()
                for ($i = 0; $i -lt $Args.Count; $i++) {
                    if ($Args[$i] -eq '--label' -and ($i + 1) -lt $Args.Count) {
                        $labels += $Args[$i + 1]
                    }
                }
                $number = [int]$state.nextIssueNumber
                $state.nextIssueNumber = $number + 1
                $issue = [PSCustomObject]@{
                    number = $number
                    title = $title
                    body = $body
                    state = 'OPEN'
                    url = "https://github.com/$($state.project.repo)/issues/$number"
                    labels = @($labels)
                    comments = @()
                }
                $state.issues = @($state.issues) + @($issue)
                Save-State
                Write-Output $issue.url
            }
            'view' {
                $number = [int]$Args[2]
                $issue = Get-Issue $number
                if (-not $issue) { Write-Error 'Issue not found'; exit 1 }
                $issue | ConvertTo-Json -Depth 10
            }
            'edit' {
                $number = [int]$Args[2]
                $issue = Get-Issue $number
                if (-not $issue) { Write-Error 'Issue not found'; exit 1 }
                $title = Get-ArgValue $Args '--title'
                $body = Get-ArgValue $Args '--body'
                if ($title) { $issue.title = $title }
                if ($body) { $issue.body = $body }
                for ($i = 0; $i -lt $Args.Count; $i++) {
                    if ($Args[$i] -eq '--add-label' -and ($i + 1) -lt $Args.Count) {
                        $label = $Args[$i + 1]
                        if ($label -notin @($issue.labels)) { $issue.labels = @($issue.labels) + @($label) }
                    }
                    if ($Args[$i] -eq '--remove-label' -and ($i + 1) -lt $Args.Count) {
                        $label = $Args[$i + 1]
                        $issue.labels = @($issue.labels | Where-Object { $_ -ne $label })
                    }
                }
                Save-State
            }
            'close' {
                $number = [int]$Args[2]
                if ($number -in @($state.failCloseIssueNumbers)) {
                    Write-Error 'Simulated close failure'
                    exit 1
                }
                $issue = Get-Issue $number
                if (-not $issue) { Write-Error 'Issue not found'; exit 1 }
                $issue.state = 'CLOSED'
                Save-State
            }
            'reopen' {
                $number = [int]$Args[2]
                $issue = Get-Issue $number
                if (-not $issue) { Write-Error 'Issue not found'; exit 1 }
                $issue.state = 'OPEN'
                Save-State
            }
            'comment' {
                $number = [int]$Args[2]
                $body = Get-ArgValue $Args '--body'
                $issue = Get-Issue $number
                if (-not $issue) { Write-Error 'Issue not found'; exit 1 }
                $issue.comments = @($issue.comments) + @([PSCustomObject]@{ body = $body; createdAt = '2026-03-08T00:00:00Z' })
                Save-State
            }
            'list' {
                $state.issues | ConvertTo-Json -Depth 10
            }
            default { Write-Error 'Unsupported issue command'; exit 1 }
        }
    }
    'project' {
        switch ($Args[1]) {
            'view' {
                [PSCustomObject]@{ id = $state.project.id; number = $state.project.number; owner = [PSCustomObject]@{ login = $state.project.owner }; title = 'Test Project' } | ConvertTo-Json -Depth 10
            }
            'field-list' {
                [PSCustomObject]@{ fields = @([PSCustomObject]@{ id = $state.project.statusField.id; name = 'Status'; type = 'ProjectV2SingleSelectField'; options = @($state.project.statusField.options) }) } | ConvertTo-Json -Depth 10
            }
            'item-list' {
                [PSCustomObject]@{ items = @($state.project.items) } | ConvertTo-Json -Depth 10
            }
            'item-add' {
                $url = Get-ArgValue $Args '--url'
                $issue = @($state.issues | Where-Object { $_.url -eq $url } | Select-Object -First 1)[0]
                if (-not $issue) { Write-Error 'Issue not found for project add'; exit 1 }
                $existing = Get-ProjectItem ([int]$issue.number)
                if (-not $existing) {
                    $item = [PSCustomObject]@{
                        id = "ITEM_$($issue.number)"
                        title = $issue.title
                        status = ''
                        labels = @($issue.labels)
                        repository = "https://github.com/$($state.project.repo)"
                        content = [PSCustomObject]@{ number = $issue.number; repository = $state.project.repo; title = $issue.title; type = 'Issue'; url = $issue.url; body = $issue.body }
                    }
                    $state.project.items = @($state.project.items) + @($item)
                    Save-State
                }
            }
            'item-edit' {
                $itemId = Get-ArgValue $Args '--id'
                $optionId = Get-ArgValue $Args '--single-select-option-id'
                $item = @($state.project.items | Where-Object { $_.id -eq $itemId } | Select-Object -First 1)[0]
                if (-not $item) { Write-Error 'Project item not found'; exit 1 }
                $option = Get-StatusOption $optionId
                if (-not $option) { Write-Error 'Status option not found'; exit 1 }
                $item.status = $option.name
                Save-State
            }
            default { Write-Error 'Unsupported project command'; exit 1 }
        }
    }
    'auth' {
        if ($Args[1] -eq 'status') {
            Write-Output 'github.com'
        } else {
            Write-Output 'fake-token'
        }
    }
    default { Write-Error 'Unsupported gh command'; exit 1 }
}
'@

    $cmdScript = "@echo off`r`npwsh -NoProfile -File `"%~dp0gh.ps1`" %*`r`n"
    Write-Utf8File (Join-Path $toolsDir 'gh.ps1') $mockScript
    Write-Utf8File (Join-Path $toolsDir 'gh.cmd') $cmdScript
    return $toolsDir
}

function Initialize-AdoMock([string]$root) {
    $toolsDir = Join-Path $root 'mock-tools'
    New-Item -ItemType Directory -Path $toolsDir -Force | Out-Null

    $state = [PSCustomObject]@{
        commandLog = @()
        workItems = @(
            [PSCustomObject]@{
                id = 501
                fields = [PSCustomObject]@{
                    'System.Title' = '[Story] ADO Ready'
                    'System.Description' = 'ADO body'
                    'System.State' = 'New'
                    'System.Tags' = 'type:story; priority:p1'
                }
                comments = @()
            },
            [PSCustomObject]@{
                id = 502
                fields = [PSCustomObject]@{
                    'System.Title' = '[Bug] ADO Active'
                    'System.Description' = 'Active body'
                    'System.State' = 'Active'
                    'System.Tags' = 'type:bug'
                }
                comments = @()
            }
        )
    }

    Write-Utf8File (Join-Path $toolsDir 'ado-mcp-state.json') ($state | ConvertTo-Json -Depth 20)

    $mockScript = @'
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Args)

$ErrorActionPreference = 'Stop'
$statePath = Join-Path $PSScriptRoot 'ado-mcp-state.json'
$state = Get-Content $statePath -Raw | ConvertFrom-Json -Depth 20

function Save-State {
    $state | ConvertTo-Json -Depth 20 | Set-Content $statePath -Encoding utf8
}

function Add-Log([string]$Entry) {
    $state.commandLog = @($state.commandLog) + @($Entry)
}

function Set-FieldValue($fields, [string]$name, $value) {
    $property = $fields.PSObject.Properties[$name]
    if ($property) {
        $property.Value = $value
    } else {
        $fields | Add-Member -NotePropertyName $name -NotePropertyValue $value -Force
    }
}

function Get-WorkItem([int]$Id) {
    return @($state.workItems | Where-Object { [int]$_.id -eq $Id } | Select-Object -First 1)[0]
}

function New-ToolResult($payload) {
    return @{ structuredContent = $payload; content = @(@{ type = 'text'; text = ($payload | ConvertTo-Json -Depth 20 -Compress) }); isError = $false }
}

while ($true) {
    $line = [Console]::In.ReadLine()
    if ($null -eq $line) { break }
    if ([string]::IsNullOrWhiteSpace($line)) { continue }

    $message = $line | ConvertFrom-Json -Depth 30

    if ($message.method -eq 'notifications/initialized') {
        continue
    }

    if ($message.method -eq 'initialize') {
        @{ jsonrpc = '2.0'; id = $message.id; result = @{ protocolVersion = '2024-11-05'; capabilities = @{}; serverInfo = @{ name = 'ado-mock'; version = '1.0.0' } } } | ConvertTo-Json -Depth 20 -Compress | Write-Output
        continue
    }

    if ($message.method -ne 'tools/call') {
        @{ jsonrpc = '2.0'; id = $message.id; error = @{ code = -32601; message = 'Unsupported method' } } | ConvertTo-Json -Depth 20 -Compress | Write-Output
        continue
    }

    $toolName = [string]$message.params.name
    $arguments = $message.params.arguments
    Add-Log $toolName

    switch ($toolName) {
        'wit_query_by_wiql' {
            $payload = @{ workItems = @($state.workItems | ForEach-Object { @{ id = $_.id } }) }
            Save-State
            @{ jsonrpc = '2.0'; id = $message.id; result = (New-ToolResult $payload) } | ConvertTo-Json -Depth 30 -Compress | Write-Output
            continue
        }
        'wit_list_backlog_work_items' {
            $payload = @{ value = @($state.workItems | ForEach-Object { @{ id = $_.id } }) }
            Save-State
            @{ jsonrpc = '2.0'; id = $message.id; result = (New-ToolResult $payload) } | ConvertTo-Json -Depth 30 -Compress | Write-Output
            continue
        }
        'wit_get_work_item' {
            $itemId = [int]$arguments.id
            $item = Get-WorkItem $itemId
            if (-not $item) {
                @{ jsonrpc = '2.0'; id = $message.id; error = @{ code = -32000; message = 'Work item not found' } } | ConvertTo-Json -Depth 20 -Compress | Write-Output
                continue
            }
            Save-State
            @{ jsonrpc = '2.0'; id = $message.id; result = (New-ToolResult $item) } | ConvertTo-Json -Depth 30 -Compress | Write-Output
            continue
        }
        'wit_update_work_item' {
            $itemId = [int]$arguments.id
            $item = Get-WorkItem $itemId
            if (-not $item) {
                @{ jsonrpc = '2.0'; id = $message.id; error = @{ code = -32000; message = 'Work item not found' } } | ConvertTo-Json -Depth 20 -Compress | Write-Output
                continue
            }

            foreach ($property in $arguments.fields.PSObject.Properties) {
                Set-FieldValue $item.fields $property.Name $property.Value
            }
            Save-State
            @{ jsonrpc = '2.0'; id = $message.id; result = (New-ToolResult $item) } | ConvertTo-Json -Depth 30 -Compress | Write-Output
            continue
        }
        'wit_add_work_item_comment' {
            $itemId = [int]$arguments.workItemId
            $item = Get-WorkItem $itemId
            if (-not $item) {
                @{ jsonrpc = '2.0'; id = $message.id; error = @{ code = -32000; message = 'Work item not found' } } | ConvertTo-Json -Depth 20 -Compress | Write-Output
                continue
            }

            $item.comments = @($item.comments) + @([PSCustomObject]@{ body = [string]$arguments.comment })
            Save-State
            @{ jsonrpc = '2.0'; id = $message.id; result = (New-ToolResult @{ ok = $true }) } | ConvertTo-Json -Depth 30 -Compress | Write-Output
            continue
        }
        'wit_create_work_item' {
            $nextId = ((@($state.workItems | ForEach-Object { [int]$_.id } | Measure-Object -Maximum).Maximum) + 1)
            $newItem = [PSCustomObject]@{
                id = $nextId
                fields = [PSCustomObject]@{}
                comments = @()
            }
            foreach ($property in $arguments.fields.PSObject.Properties) {
                Set-FieldValue $newItem.fields $property.Name $property.Value
            }
            if (-not $newItem.fields.PSObject.Properties['System.State']) {
                Set-FieldValue $newItem.fields 'System.State' 'New'
            }
            $state.workItems = @($state.workItems) + @($newItem)
            Save-State
            @{ jsonrpc = '2.0'; id = $message.id; result = (New-ToolResult $newItem) } | ConvertTo-Json -Depth 30 -Compress | Write-Output
            continue
        }
        default {
            @{ jsonrpc = '2.0'; id = $message.id; error = @{ code = -32601; message = "Unsupported tool: $toolName" } } | ConvertTo-Json -Depth 20 -Compress | Write-Output
            continue
        }
    }
}
'@

    Write-Utf8File (Join-Path $toolsDir 'ado-mcp.ps1') $mockScript
    return $toolsDir
}

function Get-GitHubMockState([string]$toolsDir) {
    return Get-Content (Join-Path $toolsDir 'gh-state.json') -Raw | ConvertFrom-Json -Depth 20
}

function Get-AdoMockState([string]$toolsDir) {
    return Get-Content (Join-Path $toolsDir 'ado-mcp-state.json') -Raw | ConvertFrom-Json -Depth 20
}

Write-Host ''
Write-Host ' Provider Behavior Tests' -ForegroundColor Cyan
Write-Host ' ================================================' -ForegroundColor DarkGray

$localRoot = $null
$localBacklogRoot = $null
$adoRoot = $null
$githubRoot = $null
$inferredRoot = $null
$remoteDetectedRoot = $null
$workflowRoot = $null
$workspaceOverrideRoot = $null
$localIssueManagerOverrideRoot = $null

try {
    $localRoot = New-TestWorkspace 'local'
    New-Item -ItemType Directory -Path (Join-Path $localRoot '.frontier\issues') -Force | Out-Null
    Write-Utf8File (Join-Path $localRoot '.frontier\config.json') (@{
        provider = 'local'
        mode = 'local'
        created = '2026-03-08T00:00:00Z'
        enforceIssues = $false
        nextIssueNumber = 1
    } | ConvertTo-Json -Depth 5)

    $create = Invoke-Frontier $localRoot @('issue', 'create', '--title', '[Story] Local', '--body', 'Local body', '--labels', 'type:story,priority:p1')
    $issueFile = Join-Path $localRoot '.frontier\issues\1.json'
    $localIssue = Get-Content $issueFile -Raw | ConvertFrom-Json -Depth 10
    Assert-True ($create.ExitCode -eq 0) 'Local issue create exits successfully'
    Assert-True ($localIssue.title -eq '[Story] Local') 'Local issue create writes issue file'

    $update = Invoke-Frontier $localRoot @('issue', 'update', '-n', '1', '-s', 'In Progress', '-b', 'Updated body', '-l', 'type:story,priority:p0')
    $localIssue = Get-Content $issueFile -Raw | ConvertFrom-Json -Depth 10
    Assert-True ($update.ExitCode -eq 0) 'Local issue update exits successfully'
    Assert-True ($localIssue.status -eq 'In Progress' -and $localIssue.body -eq 'Updated body') 'Local issue update changes status and body'

    $comment = Invoke-Frontier $localRoot @('issue', 'comment', '-n', '1', '-c', 'Started work')
    $localIssue = Get-Content $issueFile -Raw | ConvertFrom-Json -Depth 10
    Assert-True ($comment.ExitCode -eq 0) 'Local issue comment exits successfully'
    Assert-True (@($localIssue.comments).Count -eq 1 -and $localIssue.comments[0].body -eq 'Started work') 'Local issue comment appends comment'

    $close = Invoke-Frontier $localRoot @('issue', 'close', '-n', '1')
    $localIssue = Get-Content $issueFile -Raw | ConvertFrom-Json -Depth 10
    Assert-True ($close.ExitCode -eq 0) 'Local issue close exits successfully'
    Assert-True ($localIssue.state -eq 'closed' -and $localIssue.status -eq 'Done') 'Local issue close updates state and status'

    $localIssueManagerOverrideRoot = New-TestWorkspace 'local-issue-manager-override'
    New-Item -ItemType Directory -Path (Join-Path $localIssueManagerOverrideRoot '.frontier\issues') -Force | Out-Null
    Write-Utf8File (Join-Path $localIssueManagerOverrideRoot '.frontier\config.json') (@{
        provider = 'local'
        mode = 'local'
        created = '2026-03-08T00:00:00Z'
        enforceIssues = $false
        nextIssueNumber = 9
    } | ConvertTo-Json -Depth 5)

    $localIssueManagerCreate = Invoke-LocalIssueManagerWindowsPowerShell $localRoot @('-Action', 'create', '-Title', '[Story] Local Wrapper', '-Body', 'Wrapper body', '-Labels', 'type:story') @{ FRONTIER_WORKSPACE_ROOT = $localIssueManagerOverrideRoot }
    if ($localIssueManagerCreate.Skipped) {
        Assert-True $true 'Windows PowerShell local-issue-manager handoff test skipped because powershell.exe is unavailable'
    } else {
        $localWrapperIssue = Get-Content (Join-Path $localRoot '.frontier\issues\2.json') -Raw | ConvertFrom-Json -Depth 10
        $overrideIssueFiles = @(Get-ChildItem (Join-Path $localIssueManagerOverrideRoot '.frontier\issues') -Filter '*.json' -ErrorAction SilentlyContinue)
        Assert-True ($localIssueManagerCreate.ExitCode -eq 0) 'Local issue manager exits successfully when invoked from Windows PowerShell'
        Assert-True ($localWrapperIssue.title -eq '[Story] Local Wrapper') 'Local issue manager writes issues to its own workspace root even when FRONTIER_WORKSPACE_ROOT is overridden'
        Assert-True (@($overrideIssueFiles).Count -eq 0) 'Local issue manager does not mutate foreign issue storage from leaked environment overrides'
        Assert-True ($localIssueManagerCreate.Output -notmatch 'requires PowerShell 7') 'Local issue manager does not surface the CLI PowerShell 7 requires error under Windows PowerShell'
    }

    $localBacklogRoot = New-TestWorkspace 'local-backlog'
    New-Item -ItemType Directory -Path (Join-Path $localBacklogRoot 'backlog\tasks') -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $localBacklogRoot 'backlog\completed') -Force | Out-Null
    Write-Utf8File (Join-Path $localBacklogRoot 'backlog\config.yml') @"
project_name: 'Frontier Provider Test'
default_status: 'Backlog'
statuses: ['Backlog', 'Ready', 'In Progress', 'In Review', 'Done']
task_prefix: 'task'
"@
    Write-Utf8File (Join-Path $localBacklogRoot '.frontier\config.json') (@{
        provider = 'local'
        mode = 'local'
        created = '2026-03-08T00:00:00Z'
        enforceIssues = $false
        nextIssueNumber = 1
    } | ConvertTo-Json -Depth 5)

    $backlogCreate = Invoke-Frontier $localBacklogRoot @('issue', 'create', '--title', '[Story] Backlog Local', '--body', 'Backlog body', '--labels', 'type:story,priority:p1')
    $backlogTaskFile = @(Get-ChildItem (Join-Path $localBacklogRoot 'backlog\tasks') -Filter '*.md' | Select-Object -First 1)[0]
    $backlogTaskContent = Get-Content $backlogTaskFile.FullName -Raw
    Assert-True ($backlogCreate.ExitCode -eq 0) 'Backlog-backed local issue create exits successfully'
    Assert-True ($backlogTaskContent -match "id: 'TASK-1'" -and $backlogTaskContent -match "status: 'Backlog'") 'Backlog-backed local issue create writes markdown task metadata'

    $backlogUpdate = Invoke-Frontier $localBacklogRoot @('issue', 'update', '-n', '1', '-s', 'Ready', '-b', 'Updated backlog body')
    $backlogReady = Invoke-Frontier $localBacklogRoot @('ready', '--json')
    $backlogReadyIssues = $backlogReady.Output | ConvertFrom-Json -Depth 10
    Assert-True ($backlogUpdate.ExitCode -eq 0) 'Backlog-backed local issue update exits successfully'
    Assert-True ($backlogReady.ExitCode -eq 0 -and @($backlogReadyIssues).Count -eq 1 -and [int]$backlogReadyIssues[0].number -eq 1) 'Backlog-backed local ready returns Ready tasks from markdown storage'

    $backlogComment = Invoke-Frontier $localBacklogRoot @('issue', 'comment', '-n', '1', '-c', 'Backlog comment')
    $backlogGet = Invoke-Frontier $localBacklogRoot @('issue', 'get', '-n', '1', '--json')
    $backlogIssue = $backlogGet.Output | ConvertFrom-Json -Depth 10
    Assert-True ($backlogComment.ExitCode -eq 0) 'Backlog-backed local issue comment exits successfully'
    Assert-True (@($backlogIssue.comments).Count -eq 1 -and $backlogIssue.comments[0].body -eq 'Backlog comment') 'Backlog-backed local issue comment round-trips through markdown metadata'

    $backlogClose = Invoke-Frontier $localBacklogRoot @('issue', 'close', '-n', '1')
    $completedTaskFile = @(Get-ChildItem (Join-Path $localBacklogRoot 'backlog\completed') -Filter '*.md' | Select-Object -First 1)[0]
    $completedTaskContent = Get-Content $completedTaskFile.FullName -Raw
    Assert-True ($backlogClose.ExitCode -eq 0) 'Backlog-backed local issue close exits successfully'
    Assert-True ($completedTaskContent -match "status: 'Done'" -and $completedTaskContent -match 'Backlog comment') 'Backlog-backed local issue close moves markdown task to completed storage and preserves metadata'

    # priority:p0 round-trip regression guard (FINDING-1 fix)
    $p0Create = Invoke-Frontier $localBacklogRoot @('issue', 'create', '--title', '[Story] P0 Priority', '--body', 'P0 body', '--labels', 'type:story,priority:p0')
    $p0Get = Invoke-Frontier $localBacklogRoot @('issue', 'get', '-n', '2', '--json')
    $p0Issue = $p0Get.Output | ConvertFrom-Json -Depth 10
    Assert-True ($p0Create.ExitCode -eq 0) 'Backlog-backed local issue create with priority:p0 exits successfully'
    Assert-True (@($p0Issue.labels) -contains 'priority:p0') 'Backlog-backed priority:p0 round-trips through markdown storage without degrading to priority:p1'

    $version = Invoke-Frontier $localRoot @('version')
    Assert-True ($version.ExitCode -eq 0) 'Version exits cleanly on success'
    Assert-True ($version.Output -match 'Frontier version') 'Version prints version details'

    $config = Invoke-Frontier $localRoot @('config', 'show')
    $configOutput = [string]::Join("`n", @($config.Output))
    $localConfigAfterShow = Get-Content (Join-Path $localRoot '.frontier\config.json') -Raw | ConvertFrom-Json -Depth 10
    Assert-True ($config.ExitCode -eq 0) 'Config show exits cleanly on success'
    Assert-True ($configOutput.Trim().Length -gt 0 -and $localConfigAfterShow.provider -eq 'local' -and $localConfigAfterShow.mode -eq 'local') 'Config show reports local mode'

    $workflowRoot = New-TestWorkspace 'workflow-type'
    Write-Utf8File (Join-Path $workflowRoot '.frontier\config.json') (@{
        provider = 'local'
        mode = 'local'
        created = '2026-03-08T00:00:00Z'
        enforceIssues = $false
        nextIssueNumber = 1
    } | ConvertTo-Json -Depth 5)
    Copy-Item (Join-Path $script:repoRoot '.github') (Join-Path $workflowRoot '.github') -Recurse -Force

    $featureWorkflow = Invoke-Frontier $workflowRoot @('workflow', 'feature')
    Assert-True ($featureWorkflow.ExitCode -eq 0) 'workflow feature exits successfully'
    Assert-True ($featureWorkflow.Output -match 'Handoff Chain: architect') 'workflow feature maps to architect'

    $bugWorkflow = Invoke-Frontier $workflowRoot @('workflow', 'bug')
    Assert-True ($bugWorkflow.ExitCode -eq 0) 'workflow bug exits successfully'
    Assert-True ($bugWorkflow.Output -match 'Handoff Chain: engineer') 'workflow bug maps to engineer'

    $workspaceOverrideRoot = New-TestWorkspace 'workspace-root-override'
    New-Item -ItemType Directory -Path (Join-Path $workflowRoot '.frontier\state') -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $workspaceOverrideRoot '.frontier\state') -Force | Out-Null
    Write-Utf8File (Join-Path $workspaceOverrideRoot '.frontier\state\loop-state.json') (@{
        active = $true
        status = 'active'
        prompt = 'Foreign active loop'
        taskClass = 'standard'
        iteration = 2
        minIterations = 3
        maxIterations = 20
        completionCriteria = 'TASK_COMPLETE'
        startedAt = '2026-04-04T10:00:00.000Z'
        lastIterationAt = '2026-04-04T10:05:00.000Z'
        history = @(
            @{ iteration = 1; timestamp = '2026-04-04T10:00:00.000Z'; summary = 'Loop started'; status = 'in-progress'; outcome = 'partial' },
            @{ iteration = 2; timestamp = '2026-04-04T10:05:00.000Z'; summary = 'Foreign active loop'; status = 'in-progress'; outcome = 'partial' }
        )
    } | ConvertTo-Json -Depth 10)

    $loopStart = Invoke-Frontier $workflowRoot @('loop', 'start', '--prompt', 'Local launcher loop', '--max', '5') @{ FRONTIER_WORKSPACE_ROOT = $workspaceOverrideRoot }
    $workflowLoopState = Get-Content (Join-Path $workflowRoot '.frontier\state\loop-state.json') -Raw | ConvertFrom-Json -Depth 10
    $overrideLoopState = Get-Content (Join-Path $workspaceOverrideRoot '.frontier\state\loop-state.json') -Raw | ConvertFrom-Json -Depth 10
    Assert-True ($loopStart.ExitCode -eq 0) 'Workspace launcher loop start exits successfully even when FRONTIER_WORKSPACE_ROOT points elsewhere'
    Assert-True ($workflowLoopState.active -and $workflowLoopState.prompt -eq 'Local launcher loop') 'Workspace launcher writes loop state to its own workspace root'
    Assert-True ($overrideLoopState.active -and $overrideLoopState.prompt -eq 'Foreign active loop') 'Workspace launcher does not mutate foreign loop state from leaked environment overrides'

    $windowsLoopStatus = Invoke-FrontierWindowsPowerShell $workflowRoot @('loop', 'status')
    if ($windowsLoopStatus.Skipped) {
        Assert-True $true 'Windows PowerShell launcher handoff test skipped because powershell.exe is unavailable'
    } else {
        Assert-True ($windowsLoopStatus.ExitCode -eq 0) 'Workspace launcher loop status exits successfully when invoked from Windows PowerShell'
        Assert-True ($windowsLoopStatus.Output -match 'Iterative Loop Status') 'Windows PowerShell launcher handoff reaches the CLI status output'
        Assert-True ($windowsLoopStatus.Output -notmatch 'requires PowerShell 7') 'Windows PowerShell launcher handoff does not surface the CLI PowerShell 7 requires error'
    }

    $loopBaseline = Invoke-Frontier $workflowRoot @('loop', 'baseline', '--count', '5')
    $baselineState = Get-Content (Join-Path $workflowRoot '.frontier\state\tests-baseline.json') -Raw | ConvertFrom-Json -Depth 10
    Assert-True ($loopBaseline.ExitCode -eq 0) 'loop baseline exits successfully'
    Assert-True ([int]$baselineState.passing -eq 5) 'loop baseline records the passing-test baseline count'

    $failingEvidence = Join-Path $workflowRoot '.frontier\state\iter-2-failing.txt'
    Write-Utf8File $failingEvidence 'iteration 2 evidence that should fail baseline gate'
    $loopBeforeRegression = Get-Content (Join-Path $workflowRoot '.frontier\state\loop-state.json') -Raw | ConvertFrom-Json -Depth 10
    $loopIterateBelowBaseline = Invoke-Frontier $workflowRoot @('loop', 'iterate', '--summary', 'Below baseline', '--evidence', $failingEvidence, '--passing', '4')
    $workflowLoopState = Get-Content (Join-Path $workflowRoot '.frontier\state\loop-state.json') -Raw | ConvertFrom-Json -Depth 10
    Assert-True ($loopIterateBelowBaseline.Output -match 'would regress passing tests') 'loop iterate reports baseline regression when passing count drops'
    Assert-True ([int]$workflowLoopState.iteration -eq [int]$loopBeforeRegression.iteration) 'loop iterate does not advance the loop on a baseline regression'
    Assert-True (Test-Path $failingEvidence) 'loop iterate leaves evidence file in place when baseline validation fails before acceptance'

    $iter2Evidence = Join-Path $workflowRoot '.frontier\state\iter-2-pass.txt'
    Write-Utf8File $iter2Evidence 'iteration 2 fresh artifact'
    $loopIterate = Invoke-Frontier $workflowRoot @('loop', 'iterate', '--summary', 'Fresh iteration evidence', '--evidence', $iter2Evidence, '--passing', '5')
    $workflowLoopState = Get-Content (Join-Path $workflowRoot '.frontier\state\loop-state.json') -Raw | ConvertFrom-Json -Depth 10
    $iter2Archive = Get-ChildItem (Join-Path $workflowRoot ('.frontier\state\loop-evidence\iter-{0}' -f [int]$workflowLoopState.iteration)) -File | Select-Object -First 1
    Assert-True ($loopIterate.ExitCode -eq 0) 'loop iterate exits successfully with fresh evidence and passing count'
    Assert-True ([int]$workflowLoopState.iteration -eq ([int]$loopBeforeRegression.iteration + 1)) 'loop iterate advances the loop when baseline and evidence gates pass'
    Assert-True (Test-Path $iter2Evidence) 'loop iterate preserves the accepted source evidence after archiving a copy'
    Assert-True ($null -ne $iter2Archive -and (Test-Path $iter2Archive.FullName)) 'loop iterate archives accepted evidence into the per-iteration folder'

    $iter3Evidence = Join-Path $workflowRoot '.frontier\state\iter-3-pass.txt'
    $iter4Evidence = Join-Path $workflowRoot '.frontier\state\iter-4-pass.txt'
    $iter5Evidence = Join-Path $workflowRoot '.frontier\state\iter-5-pass.txt'
    $iter6Evidence = Join-Path $workflowRoot '.frontier\state\subagent-review.json'
    Write-Utf8File $iter3Evidence 'iteration 3 fresh artifact'
    [void](Invoke-Frontier $workflowRoot @('loop', 'iterate', '--summary', 'Secure pass', '--evidence', $iter3Evidence, '--passing', '5'))
    Write-Utf8File $iter4Evidence 'iteration 4 fresh artifact'
    [void](Invoke-Frontier $workflowRoot @('loop', 'iterate', '--summary', 'Adversarial pass', '--evidence', $iter4Evidence, '--passing', '5'))
    Write-Utf8File $iter5Evidence 'iteration 5 fresh artifact'
    [void](Invoke-Frontier $workflowRoot @('loop', 'iterate', '--summary', 'Evidence pass', '--evidence', $iter5Evidence, '--passing', '5'))
    Write-Utf8File $iter6Evidence '{"findings":[]}'
    [void](Invoke-Frontier $workflowRoot @('loop', 'iterate', '--summary', 'Subagent review pass', '--evidence', $iter6Evidence, '--passing', '5', '--verdict', 'approved', '--reviewer', 'provider-suite', '--high', '0', '--medium', '0'))
    $finalEvidence = Join-Path $workflowRoot '.frontier\state\final-gate.json'
    Write-Utf8File $finalEvidence '{"status":"pass","source":"final gate"}'
    $loopComplete = Invoke-Frontier $workflowRoot @('loop', 'complete', '--summary', 'All gates passed', '--evidence', $finalEvidence, '--passing', '5')
    $workflowLoopState = Get-Content (Join-Path $workflowRoot '.frontier\state\loop-state.json') -Raw | ConvertFrom-Json -Depth 10
    $completeArchive = Get-ChildItem (Join-Path $workflowRoot '.frontier\state\loop-evidence\complete') -File | Select-Object -First 1
    Assert-True ($loopComplete.ExitCode -eq 0) 'loop complete exits successfully with a fresh final artifact distinct from iteration 5 input'
    Assert-True ($workflowLoopState.status -eq 'complete' -and -not $workflowLoopState.active) 'loop complete marks the loop complete after passing the final gate'
    Assert-True (Test-Path $finalEvidence) 'loop complete preserves the accepted final artifact after archiving a copy'
    Assert-True ($null -ne $completeArchive -and (Test-Path $completeArchive.FullName)) 'loop complete archives the final artifact'

    $restartLoop = Invoke-Frontier $workflowRoot @('loop', 'start', '--prompt', 'Second loop after cleanup', '--max', '5')
    Assert-True ($restartLoop.ExitCode -eq 0) 'starting a new loop after completion exits successfully'
    Assert-True (-not (Test-Path (Join-Path $workflowRoot '.frontier\state\loop-evidence'))) 'loop start cleans the prior loop evidence workspace before the new task begins'

    # Loop baseline read path: no --count flag reports current baseline value
    [void](Invoke-Frontier $workflowRoot @('loop', 'baseline', '--count', '7'))
    $loopBaselineRead = Invoke-Frontier $workflowRoot @('loop', 'baseline')
    Assert-True ($loopBaselineRead.ExitCode -eq 0) 'loop baseline read (no flags) exits successfully'
    Assert-True ($loopBaselineRead.Output -match 'Loop baseline passing tests:\s*7') 'loop baseline read prints the recorded baseline value'

    # Invalid --passing values are rejected and do not advance the loop
    $loopBeforeInvalid = Get-Content (Join-Path $workflowRoot '.frontier\state\loop-state.json') -Raw | ConvertFrom-Json -Depth 10
    $invalidEvidenceA = Join-Path $workflowRoot '.frontier\state\invalid-passing-a.txt'
    $invalidEvidenceB = Join-Path $workflowRoot '.frontier\state\invalid-passing-b.txt'
    Write-Utf8File $invalidEvidenceA 'placeholder'
    Write-Utf8File $invalidEvidenceB 'placeholder'
    $loopIterateNegPassing = Invoke-Frontier $workflowRoot @('loop', 'iterate', '--summary', 'Negative', '--evidence', $invalidEvidenceA, '--passing', '-1')
    $loopIterateBadPassing = Invoke-Frontier $workflowRoot @('loop', 'iterate', '--summary', 'NaN', '--evidence', $invalidEvidenceB, '--passing', 'abc')
    $loopAfterInvalid = Get-Content (Join-Path $workflowRoot '.frontier\state\loop-state.json') -Raw | ConvertFrom-Json -Depth 10
    Assert-True ($loopIterateNegPassing.Output -match 'requires --passing <non-negative-integer>') 'loop iterate rejects negative --passing values'
    Assert-True ($loopIterateBadPassing.Output -match 'requires --passing <non-negative-integer>') 'loop iterate rejects non-integer --passing values'
    Assert-True ([int]$loopAfterInvalid.iteration -eq [int]$loopBeforeInvalid.iteration) 'loop iterate does not advance when --passing is invalid'
    Assert-True ((Test-Path $invalidEvidenceA) -and (Test-Path $invalidEvidenceB)) 'loop iterate leaves source evidence in place when --passing validation fails'

    # FRONTIER_SKIP_EVIDENCE_GATE=1 bypass: iterate skips evidence requirement but still enforces baseline passing count.
    $loopAfterValid = Get-Content (Join-Path $workflowRoot '.frontier\state\loop-state.json') -Raw | ConvertFrom-Json -Depth 10
    $loopIterateBypass = Invoke-Frontier $workflowRoot @('loop', 'iterate', '--summary', 'Bypass', '--passing', '7') @{ FRONTIER_SKIP_EVIDENCE_GATE = '1' }
    $loopAfterBypass = Get-Content (Join-Path $workflowRoot '.frontier\state\loop-state.json') -Raw | ConvertFrom-Json -Depth 10
    Assert-True ($loopIterateBypass.Output -notmatch '\[FAIL\]') 'loop iterate emits no [FAIL] when FRONTIER_SKIP_EVIDENCE_GATE=1 and baseline passing count is provided'
    Assert-True ([int]$loopAfterBypass.iteration -eq ([int]$loopAfterValid.iteration + 1)) 'loop iterate advances under FRONTIER_SKIP_EVIDENCE_GATE bypass when baseline passing count is satisfied'

    # Tests are deferred to post-loop consent, so an omitted --passing is accepted even with an integer baseline.
    $loopIterateBypassMissingPassing = Invoke-Frontier $workflowRoot @('loop', 'iterate', '--summary', 'Bypass missing passing') @{ FRONTIER_SKIP_EVIDENCE_GATE = '1' }
    $loopAfterBypassMissingPassing = Get-Content (Join-Path $workflowRoot '.frontier\state\loop-state.json') -Raw | ConvertFrom-Json -Depth 10
    Assert-True ($loopIterateBypassMissingPassing.Output -notmatch 'requires --passing') 'loop iterate treats an omitted --passing as deferred tests even when a baseline exists'
    Assert-True ([int]$loopAfterBypassMissingPassing.iteration -eq ([int]$loopAfterBypass.iteration + 1)) 'loop iterate advances under evidence bypass when tests are deferred'

    $adoRoot = New-TestWorkspace 'ado'
    $adoToolsDir = Initialize-AdoMock $adoRoot
    Write-Utf8File (Join-Path $adoRoot '.frontier\config.json') (@{
        provider = 'ado'
        integration = 'ado'
        mode = 'ado'
        organization = 'PJCloud'
        project = 'Contract Lifecycle Management'
        adapters = @{ ado = @{ mcpCommand = ("pwsh -NoProfile -File {0}" -f (Join-Path $adoToolsDir 'ado-mcp.ps1')) } }
        created = '2026-03-08T00:00:00Z'
    } | ConvertTo-Json -Depth 5)

    $adoList = Invoke-Frontier $adoRoot @('issue', 'list', '--json')
    $adoIssues = $adoList.Output | ConvertFrom-Json -Depth 10
    Assert-True ($adoList.ExitCode -eq 0) 'ADO issue list exits successfully with mocked MCP'
    Assert-True (@($adoIssues).Count -eq 2 -and @(@($adoIssues).number) -contains 501 -and @(@($adoIssues).number) -contains 502) 'ADO issue list resolves work items through MCP query plus work-item get'

    $adoUpdate = Invoke-Frontier $adoRoot @('issue', 'update', '-n', '501', '-s', 'In Progress', '-b', 'Updated ADO body', '-l', 'type:story,priority:p0')
    Assert-True ($adoUpdate.ExitCode -eq 0) 'ADO issue update exits successfully with mocked MCP'
    $adoUpdatedGet = Invoke-Frontier $adoRoot @('issue', 'get', '-n', '501', '--json')
    $adoUpdatedIssue = $adoUpdatedGet.Output | ConvertFrom-Json -Depth 10
    Assert-True ($adoUpdatedIssue.status -eq 'Active' -and $adoUpdatedIssue.body -eq 'Updated ADO body' -and (@($adoUpdatedIssue.labels) -contains 'priority:p0')) 'ADO issue update maps Frontier edits onto Azure DevOps work-item fields'

    $adoComment = Invoke-Frontier $adoRoot @('issue', 'comment', '-n', '501', '-c', 'ADO comment')
    Assert-True ($adoComment.ExitCode -eq 0) 'ADO issue comment exits successfully with mocked MCP'
    $adoCommentGet = Invoke-Frontier $adoRoot @('issue', 'get', '-n', '501', '--json')
    $adoCommentIssue = $adoCommentGet.Output | ConvertFrom-Json -Depth 10
    Assert-True ($adoCommentIssue.number -eq 501) 'ADO issue comment keeps the work item readable after discussion updates'

    $adoClose = Invoke-Frontier $adoRoot @('issue', 'close', '-n', '501')
    Assert-True ($adoClose.ExitCode -eq 0) 'ADO issue close exits successfully with mocked MCP'
    $adoClosedGet = Invoke-Frontier $adoRoot @('issue', 'get', '-n', '501', '--json')
    $adoClosedIssue = $adoClosedGet.Output | ConvertFrom-Json -Depth 10
    Assert-True ($adoClosedIssue.status -eq 'Closed' -and $adoClosedIssue.state -eq 'closed') 'ADO issue close maps to Closed state and returns a closed issue'

    $adoState = Get-AdoMockState $adoToolsDir
    $adoWorkItem = @($adoState.workItems | Where-Object { [int]$_.id -eq 501 } | Select-Object -First 1)[0]
    Assert-True (@($adoWorkItem.comments).Count -eq 1 -and $adoWorkItem.comments[0].body -eq 'ADO comment') 'ADO mock captures discussion updates on the work item'
    Assert-True ((@($adoState.commandLog | Where-Object { $_ -eq 'wit_query_by_wiql' }).Count -ge 1) -and (@($adoState.commandLog | Where-Object { $_ -eq 'wit_get_work_item' }).Count -ge 3)) 'ADO list/get flows use MCP query and get tools'
    Assert-True ((@($adoState.commandLog | Where-Object { $_ -eq 'wit_update_work_item' }).Count -ge 2) -and (@($adoState.commandLog | Where-Object { $_ -eq 'wit_add_work_item_comment' }).Count -eq 1)) 'ADO mutate flows use MCP update and comment tools'

    $githubRoot = New-TestWorkspace 'github'
    $toolsDir = Initialize-GitHubMock $githubRoot
    Write-Utf8File (Join-Path $githubRoot '.frontier\config.json') (@{
        provider = 'github'
        repo = 'test-owner/test-repo'
        project = 4
        created = '2026-03-08T00:00:00Z'
    } | ConvertTo-Json -Depth 5)

    $originalPath = $env:PATH
    $env:PATH = "$toolsDir;$originalPath"
    try {
        $ready = Invoke-Frontier $githubRoot @('ready', '--json')
        $readyIssues = $ready.Output | ConvertFrom-Json -Depth 10
        Assert-True ($ready.ExitCode -eq 0) 'GitHub ready exits successfully with mocked gh'
        Assert-True (@($readyIssues).Count -eq 1 -and [int]$readyIssues[0].number -eq 202) 'GitHub ready returns only issues with project status Ready'

        $ghCreate = Invoke-Frontier $githubRoot @('issue', 'create', '--title', '[Story] GitHub Create', '--body', 'GitHub body', '--labels', 'type:story,priority:p2')
        $state = Get-GitHubMockState $toolsDir
        $createdIssue = @($state.issues | Where-Object { $_.title -eq '[Story] GitHub Create' } | Select-Object -First 1)[0]
        $createdItem = @($state.project.items | Where-Object { [int]$_.content.number -eq [int]$createdIssue.number } | Select-Object -First 1)[0]
        Assert-True ($ghCreate.ExitCode -eq 0) 'GitHub issue create exits successfully'
        if (-not ($createdItem.status -eq 'Backlog')) {
            Write-Host $ghCreate.Output
            $createdItem | ConvertTo-Json -Depth 10 | Write-Host
        }
        Assert-True ($createdItem.status -eq 'Backlog') 'GitHub issue create adds new issue to project with Backlog status'

        $ghUpdate = Invoke-Frontier $githubRoot @('issue', 'update', '-n', "$($createdIssue.number)", '-s', 'In Progress')
        $state = Get-GitHubMockState $toolsDir
        $createdItem = @($state.project.items | Where-Object { [int]$_.content.number -eq [int]$createdIssue.number } | Select-Object -First 1)[0]
        if (-not ($ghUpdate.ExitCode -eq 0)) { Write-Host $ghUpdate.Output }
        Assert-True ($ghUpdate.ExitCode -eq 0) 'GitHub issue update exits successfully'
        if (-not ($createdItem.status -eq 'In progress')) {
            Write-Host $ghUpdate.Output
            $createdItem | ConvertTo-Json -Depth 10 | Write-Host
        }
        Assert-True ($createdItem.status -eq 'In progress') 'GitHub issue update syncs Project V2 status'

        $ghClose = Invoke-Frontier $githubRoot @('issue', 'close', '-n', "$($createdIssue.number)")
        $state = Get-GitHubMockState $toolsDir
        $closedIssue = @($state.issues | Where-Object { [int]$_.number -eq [int]$createdIssue.number } | Select-Object -First 1)[0]
        $closedItem = @($state.project.items | Where-Object { [int]$_.content.number -eq [int]$createdIssue.number } | Select-Object -First 1)[0]
        Assert-True ($ghClose.ExitCode -eq 0) 'GitHub issue close exits successfully'
        if (-not ($closedIssue.state -eq 'CLOSED' -and $closedItem.status -eq 'Done')) {
            Write-Host $ghClose.Output
            $closedItem | ConvertTo-Json -Depth 10 | Write-Host
        }
        Assert-True ($closedIssue.state -eq 'CLOSED' -and $closedItem.status -eq 'Done') 'GitHub issue close updates issue state and project status in order'

        $ghCloseFailure = Invoke-Frontier $githubRoot @('issue', 'close', '-n', '299')
        $state = Get-GitHubMockState $toolsDir
        $failedIssue = @($state.issues | Where-Object { [int]$_.number -eq 299 } | Select-Object -First 1)[0]
        $failedItem = @($state.project.items | Where-Object { [int]$_.content.number -eq 299 } | Select-Object -First 1)[0]
        if (-not ($ghCloseFailure.ExitCode -ne 0)) { Write-Host $ghCloseFailure.Output }
        Assert-True ($ghCloseFailure.ExitCode -ne 0) 'GitHub issue close returns non-zero when gh close fails'
        Assert-True ($failedIssue.state -eq 'OPEN' -and $failedItem.status -eq 'In review') 'GitHub project status is unchanged when gh close fails'

        $inferredRoot = New-TestWorkspace 'inferred-github'
        New-Item -ItemType Directory -Path (Join-Path $inferredRoot '.frontier\issues') -Force | Out-Null
        Write-Utf8File (Join-Path $inferredRoot '.frontier\config.json') (@{
            mode = 'local'
            repo = 'test-owner/test-repo'
            project = 4
            created = '2026-03-08T00:00:00Z'
        } | ConvertTo-Json -Depth 5)
        Write-Utf8File (Join-Path $inferredRoot '.frontier\issues\1.json') (@{
            number = 1
            title = '[Story] Local Ready'
            body = 'Ready local item'
            labels = @('type:story', 'priority:p1')
            status = 'Ready'
            state = 'open'
            created = '2026-03-08T00:00:00Z'
            updated = '2026-03-08T00:05:00Z'
            comments = @()
        } | ConvertTo-Json -Depth 10)

        $inferredReady = Invoke-Frontier $inferredRoot @('ready', '--json')
        $inferredReadyIssues = $inferredReady.Output | ConvertFrom-Json -Depth 10
        Assert-True ($inferredReady.ExitCode -eq 0) 'Repo-configured workspace keeps ready command available'
        Assert-True (@($inferredReadyIssues).Count -eq 1 -and [int]$inferredReadyIssues[0].number -eq 1) 'Repo-configured workspace keeps local issue source active by default'

        $configShow = Invoke-Frontier $inferredRoot @('config', 'show', '--json')
        $configShowJson = $configShow.Output | ConvertFrom-Json -Depth 10
        Assert-True ($configShow.ExitCode -eq 0) 'Config show succeeds for repo-inferred provider'
        Assert-True ($configShowJson.activeProvider -eq 'local') 'Config show keeps the local provider active when only a GitHub adapter is configured'
        Assert-True (@($configShowJson.configuredAdapters) -contains 'github') 'Config show reports GitHub as a configured adapter'
        $persistedConfig = Get-Content (Join-Path $inferredRoot '.frontier\config.json') -Raw | ConvertFrom-Json -Depth 10
        Assert-True ((-not $persistedConfig.provider -or $persistedConfig.provider -eq 'local') -and $persistedConfig.repo -eq 'test-owner/test-repo') 'Repo-configured workspace does not auto-promote GitHub into the active provider'

        $remoteDetectedRoot = New-TestWorkspace 'remote-detected-transition'
        New-Item -ItemType Directory -Path (Join-Path $remoteDetectedRoot '.frontier\issues') -Force | Out-Null
        Write-Utf8File (Join-Path $remoteDetectedRoot '.frontier\config.json') (@{
            mode = 'local'
            project = 4
            created = '2026-03-08T00:00:00Z'
            enforceIssues = $false
            nextIssueNumber = 3
        } | ConvertTo-Json -Depth 5)
        Write-Utf8File (Join-Path $remoteDetectedRoot '.frontier\issues\1.json') (@{
            number = 1
            title = '[Story] Migrated Open'
            body = 'Open local backlog item'
            labels = @('type:story', 'priority:p1')
            status = 'In Progress'
            state = 'open'
            created = '2026-03-08T00:00:00Z'
            updated = '2026-03-08T00:10:00Z'
            comments = @(
                @{ body = 'Investigating locally'; created = '2026-03-08T00:11:00Z' }
            )
        } | ConvertTo-Json -Depth 10)
        Write-Utf8File (Join-Path $remoteDetectedRoot '.frontier\issues\2.json') (@{
            number = 2
            title = '[Bug] Migrated Closed'
            body = 'Closed local backlog item'
            labels = @('type:bug')
            status = 'Done'
            state = 'closed'
            created = '2026-03-08T00:20:00Z'
            updated = '2026-03-08T00:30:00Z'
            comments = @(
                @{ body = 'Fixed locally'; created = '2026-03-08T00:25:00Z' }
            )
        } | ConvertTo-Json -Depth 10)

        $null = & git -C $remoteDetectedRoot init 2>$null
        $null = & git -C $remoteDetectedRoot remote add origin 'https://github.com/test-owner/test-repo.git' 2>$null

        $transitionRun = Invoke-Frontier $remoteDetectedRoot @('config', 'show', '--json')
        $transitionJson = $transitionRun.Output | ConvertFrom-Json -Depth 10
        $transitionConfig = Get-Content (Join-Path $remoteDetectedRoot '.frontier\config.json') -Raw | ConvertFrom-Json -Depth 20
        Assert-True ($transitionRun.ExitCode -eq 0) 'GitHub remote detection transition command succeeds'
        Assert-True ($transitionJson.activeProvider -eq 'local') 'GitHub remote detection leaves the local provider active'
        Assert-True ((-not $transitionConfig.provider -or $transitionConfig.provider -eq 'local') -and (-not $transitionConfig.githubBacklogSync)) 'GitHub remote detection no longer auto-syncs or persists a provider transition'

        Write-Utf8File (Join-Path $remoteDetectedRoot '.frontier\issues\1.json') (@{
            number = 1
            title = '[Story] Migrated Open Updated'
            body = 'Open local backlog item updated'
            labels = @('type:story', 'priority:p0')
            status = 'Ready'
            state = 'open'
            created = '2026-03-08T00:00:00Z'
            updated = '2026-03-08T01:00:00Z'
            comments = @(
                @{ body = 'Investigating locally'; created = '2026-03-08T00:11:00Z' },
                @{ body = 'Ready for pickup'; created = '2026-03-08T01:05:00Z' }
            )
        } | ConvertTo-Json -Depth 10)
        Write-Utf8File (Join-Path $remoteDetectedRoot '.frontier\issues\2.json') (@{
            number = 2
            title = '[Bug] Migrated Closed Reopened'
            body = 'Closed local backlog item reopened'
            labels = @('type:bug', 'priority:p2')
            status = 'In Review'
            state = 'open'
            created = '2026-03-08T00:20:00Z'
            updated = '2026-03-08T01:10:00Z'
            comments = @(
                @{ body = 'Fixed locally'; created = '2026-03-08T00:25:00Z' },
                @{ body = 'Reopened after regression'; created = '2026-03-08T01:15:00Z' }
            )
        } | ConvertTo-Json -Depth 10)

        $forceSync = Invoke-Frontier $remoteDetectedRoot @('backlog-sync', 'github', '--force')
        $state = Get-GitHubMockState $toolsDir
        $transitionConfig = Get-Content (Join-Path $remoteDetectedRoot '.frontier\config.json') -Raw | ConvertFrom-Json -Depth 20
        $forceSyncedOpen = @($state.issues | Where-Object { [int]$_.number -eq [int]$transitionConfig.githubBacklogSync.issueMap.'1' } | Select-Object -First 1)[0]
        $forceSyncedReopened = @($state.issues | Where-Object { [int]$_.number -eq [int]$transitionConfig.githubBacklogSync.issueMap.'2' } | Select-Object -First 1)[0]
        $forceOpenItem = @($state.project.items | Where-Object { [int]$_.content.number -eq [int]$forceSyncedOpen.number } | Select-Object -First 1)[0]
        $forceReopenedItem = @($state.project.items | Where-Object { [int]$_.content.number -eq [int]$forceSyncedReopened.number } | Select-Object -First 1)[0]
        Assert-True ($forceSync.ExitCode -eq 0) 'backlog-sync github --force exits successfully'
        Assert-True ((-not $transitionConfig.provider -or $transitionConfig.provider -eq 'local') -and $transitionConfig.adapters.github.repo -eq 'test-owner/test-repo') 'Forced backlog sync stores GitHub adapter metadata without changing the active provider'
        Assert-True ($transitionConfig.githubBacklogSync.completed -and $transitionConfig.githubBacklogSync.issueMap.'1' -and $transitionConfig.githubBacklogSync.issueMap.'2') 'Forced backlog sync records completed backlog sync with issue mappings'
        Assert-True ($forceSyncedOpen.title -eq '[Story] Migrated Open Updated' -and $forceOpenItem.status -eq 'Ready') 'Forced backlog sync refreshes mapped open issues with latest title and status'
        Assert-True ($forceSyncedReopened.state -eq 'OPEN' -and $forceReopenedItem.status -eq 'In review') 'Forced backlog sync can reopen mapped issues and apply latest status'
        Assert-True (@($forceSyncedReopened.comments).Count -ge 3) 'Forced backlog sync adds newly introduced local comments without dropping existing migration history'
    } finally {
        $env:PATH = $originalPath
    }
}
finally {
    Remove-TestWorkspace $localRoot
    Remove-TestWorkspace $localBacklogRoot
    Remove-TestWorkspace $adoRoot
    Remove-TestWorkspace $githubRoot
    Remove-TestWorkspace $inferredRoot
    Remove-TestWorkspace $remoteDetectedRoot
    Remove-TestWorkspace $workflowRoot
    Remove-TestWorkspace $workspaceOverrideRoot
    Remove-TestWorkspace $localIssueManagerOverrideRoot
}

Write-Host ''
Write-Host ' ================================================' -ForegroundColor DarkGray
$total = $script:pass + $script:fail
Write-Host " Results: $($script:pass)/$total passed" -ForegroundColor $(if ($script:fail -eq 0) { 'Green' } else { 'Yellow' })
if ($script:fail -gt 0) {
    Write-Host " Failures: $($script:fail)" -ForegroundColor Red
}
Write-Host ''

exit $script:fail