# Core setup and configuration: part of agentic-runner.ps1, dot-sourced in order by it.
Set-StrictMode -Version Latest

. (Join-Path $PSScriptRoot 'guided-interaction.ps1')

$repositoryContextModule = Join-Path $PSScriptRoot 'repository-context.ps1'
if (Test-Path -LiteralPath $repositoryContextModule -PathType Leaf) {
    . $repositoryContextModule
}
$hydraFusionModule = Join-Path $PSScriptRoot 'hydrafusion.ps1'
if (Test-Path -LiteralPath $hydraFusionModule -PathType Leaf) {
    . $hydraFusionModule
}

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

$Script:GITHUB_MODELS_URL = 'https://models.inference.ai.azure.com/chat/completions'
$Script:COPILOT_API_URL = 'https://api.githubcopilot.com/chat/completions'
$Script:OPENAI_API_URL = 'https://api.openai.com/v1/chat/completions'
$Script:ANTHROPIC_API_URL = 'https://api.anthropic.com/v1/messages'
$Script:ANTHROPIC_API_VERSION = '2023-06-01'
$Script:DEFAULT_MODEL = 'gpt-4o'
$Script:COMPACTION_THRESHOLD_PERCENT = 0.70
$Script:COMPACTION_SUMMARY_MAX_CHARS = 2200
$Script:COMPACTION_SUMMARY_MAX_SOURCE_CHARS = 24000
$Script:COMPACTION_SUMMARY_RESERVED_TOKENS = 800
$Script:COMPACTION_DETERMINISTIC_MAX_ITEMS = 6
$Script:MAX_ITERATIONS = 30
$Script:MAX_TOOL_RESULT_CHARS = 8000
$Script:CLAUDE_CODE_MAX_TURNS = 12
# Long adaptive-thinking outputs can exceed two minutes; keep these calls finite but not premature.
$Script:MODEL_CALL_TIMEOUT_SECONDS = 600
$Script:SESSION_DIR = $null
$Script:ApiMode = $null  # 'copilot', 'models', or provider-specific transport ids
$Script:ActiveProvider = $null
$Script:ProviderRegistry = @{}
$Script:SEARCH_EXCLUDED_DIRECTORIES = @('.git', 'node_modules', 'out', 'dist')
$Script:SEARCH_MAX_FILE_BYTES = 2MB
$Script:RunnerConfig = @{}
$Script:CurrentUsageLedger = $null  # provider-reported usage for the active run; see Register-LlmUsage
$Script:UsageCallSequence = 0
$Script:UsageJournalFailed = $false
$Script:DEFAULT_SESSION_SUMMARY_MAX_CHARS = 1600
$Script:RESEARCH_FIRST_MIN_STEPS = 2
$Script:DEFAULT_STANDARD_LOOP_MIN_ITERATIONS = 1
$Script:DEFAULT_AUTO_FIX_LOOP_MIN_ITERATIONS = 2
$Script:DEFAULT_COMPLEX_LOOP_MIN_ITERATIONS = 3
$Script:DEFAULT_AGENT_X_LOOP_MIN_ITERATIONS = 3
$Script:DEFAULT_HIGH_RISK_LOOP_MIN_ITERATIONS = 5
$Script:DEFAULT_SELF_REVIEW_MIN_ITERATIONS = 1

# Self-review & clarification defaults (configurable per invocation)
$Script:SELF_REVIEW_MAX_ITERATIONS = 3
$Script:SELF_REVIEW_MIN_ITERATIONS = 1
$Script:SELF_REVIEW_REVIEWER_MAX_ITERATIONS = 8
$Script:CLARIFICATION_MAX_ITERATIONS = 6
$Script:CLARIFICATION_RESPONDER_MAX_ITERATIONS = 5

function Write-RunnerConsole([string]$Message) {
    Write-Information $Message -InformationAction Continue
}

function Get-FrontierEnvironmentValue([string]$Name) {
    return [string][Environment]::GetEnvironmentVariable("FRONTIER_$Name")
}

function Get-FrontierStateDirectory([string]$WorkspaceRoot) {
    return Get-FrontierStateRoot $WorkspaceRoot
}

$Script:MODEL_CAPABILITIES = @{
    # Opus 5.5: thinking is always adaptive and non-default sampling values are rejected.
    # Copilot exposes 'claude-opus-5.5'; the Anthropic API and Claude Code use 'claude-opus-5-5'.
    'claude-opus-5.5' = @{ contextWindow = 1000000; providers = @('copilot'); reasoningMode = 'claude-thinking'; adaptiveThinkingOnly = $true; fixedSampling = $true }
    'claude-opus-5-5' = @{ contextWindow = 1000000; providers = @('claude-code', 'anthropic-api'); reasoningMode = 'claude-thinking'; adaptiveThinkingOnly = $true; fixedSampling = $true }
    'claude-opus-5' = @{ contextWindow = 200000; providers = @('copilot', 'claude-code', 'anthropic-api'); reasoningMode = 'claude-thinking' }
    'claude-sonnet-5' = @{ contextWindow = 1000000; providers = @('copilot', 'claude-code', 'anthropic-api'); reasoningMode = 'claude-thinking' }
    'claude-opus-4.8' = @{ contextWindow = 200000; providers = @('copilot', 'claude-code', 'anthropic-api'); reasoningMode = 'claude-thinking' }
    'claude-sonnet-4.5' = @{ contextWindow = 200000; providers = @('copilot', 'claude-code', 'anthropic-api'); reasoningMode = 'claude-thinking' }
    'claude-haiku-4.5' = @{ contextWindow = 200000; providers = @('copilot', 'claude-code', 'anthropic-api'); reasoningMode = 'none' }
    'gpt-6-astra' = @{ contextWindow = 1050000; providers = @('copilot'); reasoningMode = 'openai-effort'; transport = 'responses' }
    'gpt-5.6-sol' = @{ contextWindow = 922000; providers = @('copilot', 'openai-api'); reasoningMode = 'openai-effort'; transport = 'responses' }
    'gpt-5.3-codex' = @{ contextWindow = 272000; providers = @('copilot', 'openai-api'); reasoningMode = 'openai-effort'; transport = 'responses' }
    'gpt-5.5' = @{ contextWindow = 200000; providers = @('copilot', 'openai-api'); reasoningMode = 'openai-effort' }
    'gpt-5.2-codex' = @{ contextWindow = 272000; providers = @('copilot', 'openai-api'); reasoningMode = 'openai-effort' }
    'gpt-5.1' = @{ contextWindow = 200000; providers = @('copilot', 'openai-api'); reasoningMode = 'openai-effort' }
    'gpt-5-mini' = @{ contextWindow = 200000; providers = @('copilot', 'openai-api'); reasoningMode = 'openai-effort' }
    'gpt-4o' = @{ contextWindow = 128000; providers = @('copilot', 'github-models', 'openai-api'); reasoningMode = 'none' }
    'gpt-4.1' = @{ contextWindow = 128000; providers = @('copilot', 'github-models', 'openai-api'); reasoningMode = 'none' }
    'gpt-4.1-mini' = @{ contextWindow = 128000; providers = @('copilot', 'github-models', 'openai-api'); reasoningMode = 'none' }
    'gpt-4.1-nano' = @{ contextWindow = 128000; providers = @('copilot', 'github-models', 'openai-api'); reasoningMode = 'none' }
    'gpt-4o-mini' = @{ contextWindow = 128000; providers = @('copilot', 'github-models', 'openai-api'); reasoningMode = 'none' }
    'gemini-2.5-pro' = @{ contextWindow = 1000000; providers = @('copilot'); reasoningMode = 'none' }
}

function Get-RunnerConfig([string]$WorkspaceRoot) {
    if (-not $WorkspaceRoot) { return @{} }

    $configPath = Join-Path (Get-FrontierStateDirectory $WorkspaceRoot) 'config.json'
    if (-not (Test-Path $configPath)) { return @{} }

    try {
        return Get-Content $configPath -Raw -Encoding utf8 | ConvertFrom-Json -Depth 20
    } catch {
        return @{}
    }
}

function Get-RunnerConfigValue($Config, [string]$Name, $Default = $null) {
    if ($Config -is [hashtable]) {
        if ($Config.ContainsKey($Name)) { return $Config[$Name] }
        return $Default
    }

    if ($null -eq $Config) { return $Default }
    $prop = $Config.PSObject.Properties[$Name]
    if ($prop) { return $prop.Value }
    return $Default
}

function Get-RunnerNestedConfigValue($Config, [string]$ParentName, [string]$ChildName, $Default = $null) {
    $parent = Get-RunnerConfigValue $Config $ParentName
    if ($null -eq $parent) { return $Default }
    return Get-RunnerConfigValue $parent $ChildName $Default
}

function ConvertTo-RunnerProviderId([string]$Value, [string]$Default = 'auto') {
    if ([string]::IsNullOrWhiteSpace($Value)) { return $Default }

    switch ($Value.Trim().ToLowerInvariant()) {
        'auto' { return 'auto' }
        'copilot' { return 'copilot' }
        'github-models' { return 'github-models' }
        'github_models' { return 'github-models' }
        'githubmodels' { return 'github-models' }
        'models' { return 'github-models' }
        'claude' { return 'claude-code' }
        'claude-code' { return 'claude-code' }
        'claude_code' { return 'claude-code' }
        'claudecode' { return 'claude-code' }
        'anthropic' { return 'anthropic-api' }
        'anthropic-api' { return 'anthropic-api' }
        'anthropic_api' { return 'anthropic-api' }
        'claude-api' { return 'anthropic-api' }
        'claude_api' { return 'anthropic-api' }
        'openai' { return 'openai-api' }
        'openai-api' { return 'openai-api' }
        'openai_api' { return 'openai-api' }
        default { return $null }
    }
}

function Test-RunnerCommandAvailable([string]$CommandName) {
    try {
        $null = Get-Command $CommandName -CommandType Application, ExternalScript -ErrorAction Stop
        return $true
    } catch {
        return $false
    }
}

function Invoke-RunnerCommand {
    param(
        [Parameter(Mandatory)][string]$FileName,
        [string[]]$Arguments = @(),
        [ValidateRange(1, 86400)][int]$TimeoutSeconds = 30
    )

    return Invoke-RunnerCommandWithInput -FileName $FileName -Arguments $Arguments -TimeoutSeconds $TimeoutSeconds
}

function Invoke-RunnerCommandWithInput {
    param(
        [Parameter(Mandatory)][string]$FileName,
        [string[]]$Arguments = @(),
        [string]$InputText = '',
        [ValidateRange(1, 86400)][int]$TimeoutSeconds = 120,
        [ValidateRange(1024, 67108864)][int]$MaxOutputBytes = 8388608,
        [Threading.CancellationToken]$CancellationToken = [Threading.CancellationToken]::None
    )

    $command = Get-Command $FileName -CommandType Application, ExternalScript -ErrorAction Stop | Select-Object -First 1
    $executable = $command.Source
    if ([IO.Path]::GetExtension($executable) -in @('.ps1', '.cmd', '.bat')) {
        # Serialize arguments as data; shim paths and arguments never become program text.
        $payload = ConvertTo-Json -InputObject (@($executable) + $Arguments) -Compress
        $encodedArguments = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($payload))
        $scriptText = '$ErrorActionPreference = ''Stop''; $OutputEncoding = [Text.UTF8Encoding]::new($false); ' +
            '[Console]::InputEncoding = [Text.UTF8Encoding]::new($false); [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false); ' +
            '$reader = [IO.StreamReader]::new([Console]::OpenStandardInput(), [Text.UTF8Encoding]::new($false, $true)); ' +
            'try { $text = $reader.ReadToEnd() } finally { $reader.Dispose() }; ' +
            '$json = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String(''' + $encodedArguments + ''')); ' +
            '$values = [Text.Json.JsonSerializer]::Deserialize($json, [string[]], [Text.Json.JsonSerializerOptions]::new()); ' +
            '$command = $values[0]; $arguments = @($values | Select-Object -Skip 1); ' +
            '$text | & $command @arguments; if (Test-Path variable:LASTEXITCODE) { exit $LASTEXITCODE }'
        $executable = Join-Path $PSHOME $(if ($IsWindows) { 'pwsh.exe' } else { 'pwsh' })
        $Arguments = @('-NoProfile', '-NonInteractive', '-EncodedCommand',
            [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($scriptText)))
    }
    $result = Invoke-HydraFusionProcess -FileName $executable -Arguments $Arguments `
        -WorkingDirectory (Get-Location).ProviderPath -InputText $InputText -TimeoutSeconds $TimeoutSeconds `
        -MaxOutputBytes $MaxOutputBytes -CancellationToken $CancellationToken
    if ($result.exitReason -or -not $result.terminationConfirmed) {
        $failure = [InvalidOperationException]::new("Native command '$FileName' failed ($($result.exitReason)): $($result.error)")
        $failure.Data['runnerCommandFailure'] = $true
        throw $failure
    }
    return [PSCustomObject]@{
        output = if ($result.exitCode -eq 0) { $result.stdout } else { "$($result.stdout)`n$($result.stderr)".Trim() }
        exitCode = $result.exitCode
    }
}
