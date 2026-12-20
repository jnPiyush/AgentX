# Model maps, auth and model resolution: part of agentic-runner.ps1, dot-sourced in order by it.

# All models mapped: agent frontmatter name -> Copilot API model ID
# Copilot API has the full catalog; GitHub Models has limited GPT-only.
$Script:MODEL_MAP_COPILOT = @{
    'gpt-6-astra'       = 'gpt-6-astra'
    'claude opus 5.5'   = 'claude-opus-5.5'
    'opus 5.5'          = 'claude-opus-5.5'
    'claude opus 5'     = 'claude-opus-5'
    'opus 5'            = 'claude-opus-5'
    'claude sonnet 5'   = 'claude-sonnet-5'
    'sonnet 5'          = 'claude-sonnet-5'
    'claude sonnet 4.5' = 'claude-sonnet-4.5'
    'sonnet 4.5'        = 'claude-sonnet-4.5'
    'opus 4.8'          = 'claude-opus-4.8'
    'opus 4'            = 'claude-opus-4.8'
    'claude opus 4.8'   = 'claude-opus-4.8'
    'claude opus 4'     = 'claude-opus-4.8'
    'claude haiku'      = 'claude-haiku-4.5'
    'gpt-5.6-sol'      = 'gpt-5.6-sol'
    'gpt-5.5'          = 'gpt-5.5'
    'gpt-5.3-codex'    = 'gpt-5.3-codex'
    'gpt-5.2-codex'    = 'gpt-5.2-codex'
    'gpt-5.1'          = 'gpt-5.1'
    'gpt-5'            = 'gpt-5.5'
    'gpt-5-mini'       = 'gpt-5-mini'
    'gpt-4o'           = 'gpt-4o'
    'gpt-4.1'          = 'gpt-4.1'
    'gpt-4o-mini'      = 'gpt-4o-mini'
    'gemini 2.5 pro'   = 'gemini-2.5-pro'
    'gemini 3.1 pro (preview)' = 'gemini-2.5-pro'
    'gemini 3 pro'     = 'gemini-2.5-pro'
    'gemini 3.1 pro'   = 'gemini-2.5-pro'
    'o4-mini'          = 'gpt-5-mini'
    'o3-mini'          = 'gpt-5-mini'
}

$Script:MODEL_MAP_GHMODELS = @{
    'claude opus 5.5'   = 'gpt-4.1'
    'opus 5.5'          = 'gpt-4.1'
    'claude opus 5'     = 'gpt-4.1'
    'opus 5'            = 'gpt-4.1'
    'claude sonnet 5'   = 'gpt-4.1'
    'sonnet 5'          = 'gpt-4.1'
    'claude sonnet 4.5' = 'gpt-4.1'
    'sonnet 4.5'        = 'gpt-4.1'
    'opus 4.8'          = 'gpt-4.1'
    'opus 4'            = 'gpt-4.1'
    'claude opus 4'     = 'gpt-4.1'
    'claude opus 4.8'   = 'gpt-4.1'
    'claude haiku'      = 'gpt-4.1-mini'
    'gpt-5.6-sol'      = 'gpt-4.1'
    'gpt-5.5'          = 'gpt-4.1'
    'gpt-5.3-codex'    = 'gpt-4.1'
    'gpt-5'            = 'gpt-4.1'
    'gpt-4o'           = 'gpt-4o'
    'gpt-4.1'          = 'gpt-4.1'
    'gpt-4.1-mini'     = 'gpt-4.1-mini'
    'gpt-4.1-nano'     = 'gpt-4.1-nano'
    'gpt-4o-mini'      = 'gpt-4o-mini'
    'gemini 3.1 pro (preview)' = 'gpt-4.1'
    'gemini 3 pro'     = 'gpt-4.1'
    'gemini 3.1 pro'   = 'gpt-4.1'
    'gemini 2.5 pro'   = 'gpt-4.1'
    'o4-mini'          = 'gpt-4.1-mini'
    'o3-mini'          = 'gpt-4.1-mini'
}

$Script:MODEL_MAP_CLAUDE_CODE = @{
    'claude opus 5.5'   = 'claude-opus-5-5'
    'opus 5.5'          = 'claude-opus-5-5'
    'claude opus 5'     = 'claude-opus-5'
    'opus 5'            = 'claude-opus-5'
    'claude sonnet 5'   = 'claude-sonnet-5'
    'sonnet 5'          = 'claude-sonnet-5'
    'claude sonnet 4.5' = 'claude-sonnet-4.5'
    'sonnet 4.5'        = 'claude-sonnet-4.5'
    'opus 4.8'          = 'claude-opus-4.8'
    'opus 4'            = 'claude-opus-4.8'
    'claude opus 4.8'   = 'claude-opus-4.8'
    'claude opus 4'     = 'claude-opus-4.8'
    'claude haiku'      = 'claude-haiku-4.5'
    'opus'              = 'claude-opus-4.8'
    'haiku'             = 'claude-haiku-4.5'
}

$Script:MODEL_MAP_ANTHROPIC_API = @{
    'claude opus 5.5'   = 'claude-opus-5-5'
    'opus 5.5'          = 'claude-opus-5-5'
    'claude opus 5'     = 'claude-opus-5'
    'opus 5'            = 'claude-opus-5'
    'claude sonnet 5'   = 'claude-sonnet-5'
    'sonnet 5'          = 'claude-sonnet-5'
    'claude sonnet 4.5' = 'claude-sonnet-4.5'
    'sonnet 4.5'        = 'claude-sonnet-4.5'
    'opus 4.8'          = 'claude-opus-4.8'
    'opus 4'            = 'claude-opus-4.8'
    'claude opus 4.8'   = 'claude-opus-4.8'
    'claude opus 4'     = 'claude-opus-4.8'
    'claude haiku'      = 'claude-haiku-4.5'
    'opus'              = 'claude-opus-4.8'
    'haiku'             = 'claude-haiku-4.5'
}

$Script:MODEL_MAP_OPENAI_API = @{
    # Claude-routed agents downgrade to a GPT model on the OpenAI API, as on GitHub Models.
    'claude opus 5.5' = 'gpt-5.6-sol'
    'opus 5.5'      = 'gpt-5.6-sol'
    'gpt-5.6-sol'   = 'gpt-5.6-sol'
    'gpt-5.5'       = 'gpt-5.5'
    'gpt-5.3-codex' = 'gpt-5.3-codex'
    'gpt-5.2-codex' = 'gpt-5.2-codex'
    'gpt-5.1'       = 'gpt-5.1'
    'gpt-5'         = 'gpt-5.5'
    'gpt-5-mini'    = 'gpt-5-mini'
    'gpt-4o'        = 'gpt-4o'
    'gpt-4.1'       = 'gpt-4.1'
    'gpt-4.1-mini'  = 'gpt-4.1-mini'
    'gpt-4.1-nano'  = 'gpt-4.1-nano'
    'gpt-4o-mini'   = 'gpt-4o-mini'
    'o4-mini'       = 'gpt-5-mini'
    'o3-mini'       = 'gpt-5-mini'
}

# ---------------------------------------------------------------------------
# Auth -- Dual mode: Copilot API (all models) or GitHub Models (limited)
#
# With the 'copilot' scope, the gh auth token works directly as a bearer
# token on api.githubcopilot.com -- no separate token exchange needed.
# ---------------------------------------------------------------------------

function Get-GitHubToken {
    try {
        $token = (gh auth token 2>$null)
        if ($token) { return $token.Trim() }
    } catch {
        Write-Verbose "Unable to read GitHub token from gh auth token. $_"
    }
    return $null
}

<#
.SYNOPSIS
  Detect the best API mode by probing the Copilot /models endpoint.
  Requires the 'copilot' scope on the gh auth token.
#>
function Initialize-ApiMode([string]$ghToken) {
    if ($Script:ApiMode) { return }  # Already initialized
    Initialize-ProviderRegistry -GitHubToken $ghToken
}

# ---------------------------------------------------------------------------
# Model resolution
# ---------------------------------------------------------------------------

function Resolve-ModelId([string]$agentModel) {
    $providerId = Get-ActiveProviderId
    if (-not $agentModel) { return Get-RunnerDefaultModel -ProviderId $providerId }
    if ($providerId -eq 'claude-code' -and (Get-RunnerProviderModelRouting -ProviderId $providerId) -eq 'default-only') {
        return Get-RunnerDefaultModel -ProviderId $providerId
    }
    $lower = $agentModel.ToLower() -replace '\(copilot\)', '' -replace '\s+', ' ' | ForEach-Object { $_.Trim() }
    $normalized = $lower -replace '[-\s]+', ' '
    $map = Get-RunnerModelMap -ProviderId $providerId
    foreach ($key in @($map.Keys | Sort-Object Length -Descending)) {
        if ($normalized -eq ($key -replace '[-\s]+', ' ')) {
            return $map[$key]
        }
    }
    foreach ($modelId in $map.Values) {
        if ($normalized -eq ($modelId -replace '[-\s]+', ' ')) {
            return $modelId
        }
    }

    if ($providerId -eq 'claude-code') {
        return $lower
    }

    throw "Unrecognized model '$agentModel' for provider '$providerId'. Select an explicit supported model label or ID."
}

function ConvertFrom-ModelFallbackList([string]$modelFallback) {
    if (-not $modelFallback) { return @() }

    $trimmed = $modelFallback.Trim()
    if (-not $trimmed) { return @() }

    if ($trimmed.StartsWith('[') -and $trimmed.EndsWith(']')) {
        $trimmed = $trimmed.Substring(1, $trimmed.Length - 2)
    }

    return @(
        $trimmed -split ',' |
            ForEach-Object { $_.Trim().Trim(@([char]39, [char]34)) } |
            Where-Object { $_ }
    )
}

function Get-ModelCandidateList([string]$preferredModel, [string]$modelFallback) {
    $labels = @()
    if ($preferredModel) {
        $labels += $preferredModel
    }
    $labels += @(ConvertFrom-ModelFallbackList -modelFallback $modelFallback)
    $labels += Get-RunnerDefaultModel -ProviderId (Get-ActiveProviderId)

    $candidates = New-Object System.Collections.Generic.List[string]
    foreach ($label in $labels) {
        try { $resolved = Resolve-ModelId $label }
        catch {
            if ($label -eq $preferredModel) { throw }
            Write-RunnerConsole "[WARN] Ignoring unrecognized fallback model '$label'."
            continue
        }
        if (-not [string]::IsNullOrWhiteSpace($resolved) -and -not $candidates.Contains($resolved)) {
            $candidates.Add($resolved)
        }
    }

    return @($candidates)
}

function Test-IsModelAvailabilityError([string]$errorText) {
    if (-not $errorText) { return $false }

    return $errorText -match 'HTTP\s+(400|404|422)|model.+(not found|unsupported|unavailable|does not exist|not available)|deployment.+not found|unknown model|invalid model'
}

function Convert-ReasoningLevelToEffort([string]$level) {
    if (-not $level) { return '' }

    switch ($level.Trim().ToLower()) {
        'low' { return 'low' }
        'medium' { return 'medium' }
        'high' { return 'high' }
        default { return '' }
    }
}

function Get-ReasoningRequestConfig([hashtable]$agentDef, [string]$modelId) {
    if (-not $agentDef) { return @{} }

    $reasoningLevel = if ($agentDef.ContainsKey('reasoningLevel')) { [string]$agentDef.reasoningLevel } else { '' }
    $reasoningMode = if ($agentDef.ContainsKey('reasoningMode')) { [string]$agentDef.reasoningMode } else { '' }
    if (-not $reasoningLevel) { return @{} }

    $effort = Convert-ReasoningLevelToEffort -level $reasoningLevel
    if (-not $effort) { return @{} }

    $activeProviderId = Get-ActiveProviderId
    $normalizedModelId = if ($modelId) { $modelId.Trim().ToLower() } else { '' }
    $normalizedMode = if ($reasoningMode) { $reasoningMode.Trim().ToLower() } else { '' }
    $capability = Get-RunnerModelCapability -ModelId $normalizedModelId
    $adaptiveOnly = [bool]($capability -and $capability['adaptiveThinkingOnly'])

    # Direct Anthropic requests carry reasoning options only for adaptive-only models;
    # older Claude models keep their existing request shape on that provider.
    $supportedProviders = @('copilot', 'openai-api', 'claude-code')
    if ($adaptiveOnly) { $supportedProviders += 'anthropic-api' }
    if ($activeProviderId -notin $supportedProviders) {
        return @{}
    }

    $providerReasoningMode = if ($capability) { [string]$capability.reasoningMode } else { 'none' }

    if ($providerReasoningMode -eq 'openai-effort') {
        return @{ reasoning = @{ effort = $effort } }
    }

    # Adaptive-only models cannot disable thinking, so a disabled mode keeps adaptive thinking and effort.
    $thinkingDisabled = (-not $adaptiveOnly) -and $normalizedMode -in @('disabled', 'off', 'none')

    if ($activeProviderId -eq 'claude-code' -and $providerReasoningMode -eq 'claude-thinking') {
        if ($thinkingDisabled) {
            return @{}
        }

        return @{ effort = $effort }
    }

    if ($providerReasoningMode -eq 'claude-thinking') {
        if ($thinkingDisabled) {
            return @{}
        }

        $thinkingType = if ($adaptiveOnly) { 'adaptive' } elseif ($normalizedMode -in @('enabled', 'adaptive')) { $normalizedMode } else { 'adaptive' }
        return @{
            thinking = @{ type = $thinkingType }
            output_config = @{ effort = $effort }
        }
    }

    return @{}
}

function Get-ModelContextWindow([string]$modelId) {
    if (-not $modelId) { return 128000 }

    $normalized = $modelId.Trim().ToLower()
    $capability = Get-RunnerModelCapability -ModelId $normalized
    if ($capability -and $capability.contextWindow) {
        return [int]$capability.contextWindow
    }

    foreach ($key in $Script:MODEL_CAPABILITIES.Keys) {
        if ($normalized -like "*$key*") {
            return [int]$Script:MODEL_CAPABILITIES[$key].contextWindow
        }
    }

    return 128000
}

function Get-MessageFieldValue([object]$Message, [string]$Name) {
    if ($null -eq $Message) { return $null }

    if ($Message -is [hashtable]) {
        if ($Message.ContainsKey($Name)) { return $Message[$Name] }
        return $null
    }

    $property = $Message.PSObject.Properties[$Name]
    if ($null -ne $property) {
        return $property.Value
    }

    return $null
}

function Get-MessageReplayTransport([object]$Message) {
    $transport = [string](Get-MessageFieldValue $Message 'response_items_transport')
    if ($transport) { return $transport }

    # Legacy Anthropic replay was stored only when it contained a thinking block.
    foreach ($item in @(Get-MessageFieldValue $Message 'response_items')) {
        if ((Get-MessageFieldValue $item 'type') -in @('thinking', 'redacted_thinking')) {
            return 'anthropic'
        }
    }
    return 'responses'
}

function Get-ApproxTokenCount([AllowNull()][object]$Value) {
    if ($null -eq $Value) { return 0 }

    $text = ''
    if ($Value -is [string]) {
        $text = $Value
    } else {
        try {
            $text = $Value | ConvertTo-Json -Depth 20 -Compress
        } catch {
            $text = [string]$Value
        }
    }

    if (-not $text) { return 0 }
    return [int][Math]::Ceiling($text.Length / 4.0)
}

function Get-ApproxMessageTokenCount([object]$Message) {
    if ($null -eq $Message) { return 0 }

    $tokens = 4
    foreach ($field in @('role', 'name', 'tool_call_id')) {
        $tokens += Get-ApproxTokenCount (Get-MessageFieldValue -Message $Message -Name $field)
    }

    $plainTokens = (Get-ApproxTokenCount (Get-MessageFieldValue -Message $Message -Name 'content')) +
        (Get-ApproxTokenCount (Get-MessageFieldValue -Message $Message -Name 'tool_calls'))
    $replayTokens = Get-ApproxTokenCount (Get-MessageFieldValue -Message $Message -Name 'response_items')
    # Matching transports send replay items instead of content/tool_calls; the larger bound covers either wire form.
    $tokens += [Math]::Max($plainTokens, $replayTokens)
    return $tokens
}

function Get-ConversationTokenUsage {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][array]$Messages,
        [string]$ModelId = '',
        [double]$ThresholdPercent = $Script:COMPACTION_THRESHOLD_PERCENT
    )

    $window = Get-ModelContextWindow -modelId $ModelId
    $thresholdTokens = [int][Math]::Floor($window * $ThresholdPercent)
    $totalTokens = 0
    foreach ($message in $Messages) {
        $totalTokens += Get-ApproxMessageTokenCount -Message $message
    }

    return @{
        totalTokens = $totalTokens
        thresholdTokens = $thresholdTokens
        contextWindow = $window
        thresholdPercent = $ThresholdPercent
    }
}
