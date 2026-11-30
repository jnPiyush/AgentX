# Provider registry: part of agentic-runner.ps1, dot-sourced in order by it.

function Get-RunnerProviderPreference($Config) {
    $envValue = Get-FrontierEnvironmentValue 'LLM_PROVIDER'
    if (-not [string]::IsNullOrWhiteSpace($envValue)) {
        return [PSCustomObject]@{
            providerId = ConvertTo-RunnerProviderId -Value $envValue
            source = 'env'
            rawValue = $envValue
        }
    }

    $configValue = Get-RunnerConfigValue $Config 'llmProvider'
    if (-not [string]::IsNullOrWhiteSpace([string]$configValue)) {
        return [PSCustomObject]@{
            providerId = ConvertTo-RunnerProviderId -Value ([string]$configValue)
            source = 'config'
            rawValue = [string]$configValue
        }
    }

    return [PSCustomObject]@{
        providerId = 'auto'
        source = 'default'
        rawValue = 'auto'
    }
}

function Get-RunnerReadinessMode($Config, [string]$PreferredProviderId = 'auto') {
    $envValue = Get-FrontierEnvironmentValue 'LLM_READINESS_MODE'
    $configValue = [string](Get-RunnerConfigValue $Config 'llmReadinessMode' '')
    $rawValue = if (-not [string]::IsNullOrWhiteSpace($envValue)) { $envValue } elseif (-not [string]::IsNullOrWhiteSpace($configValue)) { $configValue } elseif ($PreferredProviderId -and $PreferredProviderId -ne 'auto') { 'strict' } else { 'advisory' }

    switch ($rawValue.Trim().ToLowerInvariant()) {
        'strict' { return 'strict' }
        'enforced' { return 'strict' }
        'advisory' { return 'advisory' }
        'warn' { return 'advisory' }
        default { return 'advisory' }
    }
}

function Get-RunnerProviderConfigRecord($Config, [string]$ProviderId) {
    $providers = Get-RunnerConfigValue $Config 'llmProviders'
    if ($null -eq $providers) { return $null }
    return Get-RunnerConfigValue $providers $ProviderId
}

function Test-RunnerProviderEnabled($Config, [string]$ProviderId) {
    $record = Get-RunnerProviderConfigRecord -Config $Config -ProviderId $ProviderId
    if ($null -eq $record) { return $true }

    $enabled = Get-RunnerConfigValue $record 'enabled' $null
    if ($null -eq $enabled) { return $true }

    if ($enabled -is [bool]) { return $enabled }
    return ([string]$enabled).Trim().ToLowerInvariant() -notin @('false', '0', 'off', 'disabled', 'no')
}

function Get-RunnerProviderDisplayName([string]$ProviderId) {
    switch ($ProviderId) {
        'copilot' { return 'Copilot API' }
        'github-models' { return 'GitHub Models' }
        'claude-code' { return 'Claude Code' }
        'anthropic-api' { return 'Anthropic API' }
        'openai-api' { return 'OpenAI API' }
        default { return $ProviderId }
    }
}

function Get-RunnerProviderTransport([string]$ProviderId) {
    switch ($ProviderId) {
        'copilot' { return 'copilot' }
        'github-models' { return 'models' }
        'claude-code' { return 'claude-code' }
        'anthropic-api' { return 'anthropic-api' }
        'openai-api' { return 'openai-api' }
        default { return 'models' }
    }
}

function Get-RunnerDefaultModel([string]$ProviderId) {
    $configuredModel = ''
    switch ($ProviderId) {
        'claude-code' { $configuredModel = Get-FrontierEnvironmentValue 'CLAUDE_CODE_MODEL' }
        'anthropic-api' { $configuredModel = Get-FrontierEnvironmentValue 'ANTHROPIC_MODEL' }
        'openai-api' { $configuredModel = Get-FrontierEnvironmentValue 'OPENAI_MODEL' }
    }

    if ([string]::IsNullOrWhiteSpace($configuredModel) -and $Script:RunnerConfig) {
        $configuredModel = Get-RunnerProviderConfigString -Config $Script:RunnerConfig -ProviderId $ProviderId -SettingName 'defaultModel' -DefaultValue ''
    }

    if (-not [string]::IsNullOrWhiteSpace($configuredModel)) {
        return $configuredModel.Trim()
    }

    switch ($ProviderId) {
        'claude-code' { return 'claude-opus-4.8' }
        'anthropic-api' { return 'claude-opus-4.8' }
        'openai-api' { return 'gpt-5.5' }
        'copilot' { return $Script:DEFAULT_MODEL }
        'github-models' { return $Script:DEFAULT_MODEL }
        default { return $Script:DEFAULT_MODEL }
    }
}

function Get-RunnerProviderModelRouting([string]$ProviderId) {
    if ($ProviderId -eq 'claude-code') {
        $routing = Get-FrontierEnvironmentValue 'CLAUDE_CODE_MODEL_ROUTING'
        if (-not [string]::IsNullOrWhiteSpace($routing)) {
            return $routing.Trim().ToLowerInvariant()
        }
    }

    if ($Script:RunnerConfig) {
        $configuredRouting = Get-RunnerProviderConfigString -Config $Script:RunnerConfig -ProviderId $ProviderId -SettingName 'modelRouting' -DefaultValue ''
        if (-not [string]::IsNullOrWhiteSpace($configuredRouting)) {
            return $configuredRouting.Trim().ToLowerInvariant()
        }
    }

    return 'mapped'
}

function Get-RunnerProviderEnvVarName(
    $Config,
    [string]$ProviderId,
    [string]$SettingName,
    [string]$DefaultName
) {
    $record = Get-RunnerProviderConfigRecord -Config $Config -ProviderId $ProviderId
    $configuredName = [string](Get-RunnerConfigValue $record $SettingName '')
    if (-not [string]::IsNullOrWhiteSpace($configuredName)) {
        return $configuredName.Trim()
    }

    return $DefaultName
}

function Get-RunnerProviderEnvValue(
    $Config,
    [string]$ProviderId,
    [string]$SettingName,
    [string]$DefaultName
) {
    $envVarName = Get-RunnerProviderEnvVarName -Config $Config -ProviderId $ProviderId -SettingName $SettingName -DefaultName $DefaultName
    if (-not $envVarName) {
        return ''
    }

    return [string][Environment]::GetEnvironmentVariable($envVarName)
}

function Get-RunnerProviderConfigString(
    $Config,
    [string]$ProviderId,
    [string]$SettingName,
    [string]$DefaultValue = ''
) {
    $record = Get-RunnerProviderConfigRecord -Config $Config -ProviderId $ProviderId
    $configuredValue = [string](Get-RunnerConfigValue $record $SettingName $DefaultValue)
    if ([string]::IsNullOrWhiteSpace($configuredValue)) {
        return $DefaultValue
    }

    return $configuredValue.Trim()
}

function Get-RunnerModelCapability([string]$ModelId) {
    if ([string]::IsNullOrWhiteSpace($ModelId)) { return $null }

    $normalizedModelId = $ModelId.Trim().ToLowerInvariant()
    if ($Script:MODEL_CAPABILITIES.ContainsKey($normalizedModelId)) {
        return $Script:MODEL_CAPABILITIES[$normalizedModelId]
    }

    return $null
}

function Get-RunnerProviderRecord {
    param(
        [string]$ProviderId,
        [bool]$Enabled,
        [bool]$Ready,
        [string]$Reason,
        [string]$AuthSource = '',
        [string]$SelectionSource = '',
        [string]$RequestedProviderId = 'auto'
    )

    return [PSCustomObject]@{
        id = $ProviderId
        displayName = Get-RunnerProviderDisplayName -ProviderId $ProviderId
        transport = Get-RunnerProviderTransport -ProviderId $ProviderId
        enabled = $Enabled
        ready = $Ready
        reason = $Reason
        authSource = $AuthSource
        selectionSource = $SelectionSource
        requestedProviderId = $RequestedProviderId
    }
}

function Test-CopilotProviderReady([string]$GitHubToken) {
    if ([string]::IsNullOrWhiteSpace($GitHubToken)) {
        return [PSCustomObject]@{
            ready = $false
            reason = 'GitHub CLI not authenticated. Run: gh auth login'
        }
    }

    try {
        $null = Invoke-RestMethod -Uri 'https://api.githubcopilot.com/models' -Headers @{
            'Authorization' = "Bearer $GitHubToken"
            'Copilot-Integration-Id' = 'vscode-chat'
            'Editor-Version' = 'vscode/1.96.0'
            'Editor-Plugin-Version' = 'copilot-chat/0.24.0'
            'Openai-Organization' = 'github-copilot'
        } -ErrorAction Stop

        return [PSCustomObject]@{
            ready = $true
            reason = 'Copilot scope available via gh auth token.'
        }
    } catch {
        return [PSCustomObject]@{
            ready = $false
            reason = 'Copilot API unavailable for the current gh auth token. Run gh auth refresh -s copilot to unlock the full catalog.'
        }
    }
}

function Test-ClaudeCodeProviderReady {
    if (-not (Test-RunnerCommandAvailable 'claude')) {
        return [PSCustomObject]@{
            ready = $false
            reason = 'Claude Code CLI not installed. Install it with: irm https://claude.ai/install.ps1 | iex'
        }
    }

    try { $status = Invoke-RunnerCommand -FileName 'claude' -Arguments @('auth', 'status') }
    catch {
        if (-not $_.Exception.Data.Contains('runnerCommandFailure')) { throw }
        return [PSCustomObject]@{ ready = $false; reason = $_.Exception.Message }
    }
    if ($status.exitCode -eq 0) {
        return [PSCustomObject]@{
            ready = $true
            reason = 'Claude Code CLI authenticated via claude auth status.'
        }
    }

    return [PSCustomObject]@{
        ready = $false
        reason = 'Claude Code CLI is not authenticated. Run: claude auth login'
    }
}

function Test-AnthropicApiProviderReady($Config) {
    $apiKey = Get-RunnerProviderEnvValue -Config $Config -ProviderId 'anthropic-api' -SettingName 'apiKeyEnvVar' -DefaultName 'ANTHROPIC_API_KEY'
    if (-not [string]::IsNullOrWhiteSpace($apiKey)) {
        return [PSCustomObject]@{
            ready = $true
            reason = 'Anthropic API key detected from environment.'
        }
    }

    return [PSCustomObject]@{
        ready = $false
        reason = 'Anthropic API key missing. Set ANTHROPIC_API_KEY or configure the workspace LLM adapter.'
    }
}

function Test-OpenAIApiProviderReady($Config) {
    $apiKey = Get-RunnerProviderEnvValue -Config $Config -ProviderId 'openai-api' -SettingName 'apiKeyEnvVar' -DefaultName 'OPENAI_API_KEY'
    if (-not [string]::IsNullOrWhiteSpace($apiKey)) {
        return [PSCustomObject]@{
            ready = $true
            reason = 'OpenAI API key detected from environment.'
        }
    }

    return [PSCustomObject]@{
        ready = $false
        reason = 'OpenAI API key missing. Set OPENAI_API_KEY or configure the workspace LLM adapter.'
    }
}

function Select-RunnerProviderFromRegistry($Registry, [string]$RequestedProviderId = 'auto', [string]$ReadinessMode = 'advisory') {
    if (-not $Registry) {
        throw 'No provider registry is available.'
    }

    $requested = if ([string]::IsNullOrWhiteSpace($RequestedProviderId)) { 'auto' } else { $RequestedProviderId }
    $copilot = $Registry['copilot']
    $githubModels = $Registry['github-models']

    if ($requested -eq 'auto') {
        if ($copilot -and $copilot.enabled -and $copilot.ready) { return $copilot }
        if ($githubModels -and $githubModels.enabled -and $githubModels.ready) { return $githubModels }
        throw 'No ready provider is available. GitHub CLI authentication is required.'
    }

    $selected = $Registry[$requested]
    if (-not $selected) {
        throw "Unsupported llmProvider '$requested'. Supported values are auto, copilot, github-models, claude-code, anthropic-api, and openai-api."
    }

    if (-not $selected.enabled) {
        throw "$($selected.displayName) is disabled by llmProviders.$requested.enabled."
    }

    if ($selected.ready) {
        return $selected
    }

    if ($ReadinessMode -eq 'advisory' -and $githubModels -and $githubModels.enabled -and $githubModels.ready -and $requested -ne 'github-models') {
        $githubModels.reason = "$($selected.displayName) is not ready. Falling back to GitHub Models because readiness mode is advisory."
        return $githubModels
    }

    throw "$($selected.displayName) is not ready. $($selected.reason)"
}

function Get-ActiveProviderId {
    if ($Script:ActiveProvider -and $Script:ActiveProvider.id) { return [string]$Script:ActiveProvider.id }
    if ($Script:ApiMode -eq 'copilot') { return 'copilot' }
    if ($Script:ApiMode -eq 'claude-code') { return 'claude-code' }
    if ($Script:ApiMode -eq 'anthropic-api') { return 'anthropic-api' }
    if ($Script:ApiMode -eq 'openai-api') { return 'openai-api' }
    return 'github-models'
}

function Assert-RunnerInteractionBinding($Interaction, [string]$ModelId, [string]$RolePolicy) {
    if ($Interaction.provider -and ($Interaction.provider -cne (Get-ActiveProviderId) -or
        $Interaction.model -cne $ModelId -or $Interaction.rolePolicy -cne $RolePolicy)) {
        throw 'Provider, model or role permissions changed since this task was approved; cancel it and start a newly scoped task.'
    }
}

function Get-RunnerModelMap([string]$ProviderId) {
    switch ($ProviderId) {
        'copilot' { return $Script:MODEL_MAP_COPILOT }
        'github-models' { return $Script:MODEL_MAP_GHMODELS }
        'claude-code' { return $Script:MODEL_MAP_CLAUDE_CODE }
        'anthropic-api' { return $Script:MODEL_MAP_ANTHROPIC_API }
        'openai-api' { return $Script:MODEL_MAP_OPENAI_API }
        default { return $Script:MODEL_MAP_GHMODELS }
    }
}

function Test-RunnerModelSupportedByProvider([string]$ProviderId, [string]$ModelId) {
    $normalizedProviderId = if ($ProviderId) { $ProviderId.Trim().ToLowerInvariant() } else { '' }
    $normalizedModelId = if ($ModelId) { $ModelId.Trim().ToLowerInvariant() } else { '' }
    if (-not $normalizedModelId) { return $false }

    $configuredDefaultModel = Get-RunnerDefaultModel -ProviderId $normalizedProviderId
    if (-not [string]::IsNullOrWhiteSpace($configuredDefaultModel) -and $normalizedModelId -eq $configuredDefaultModel.Trim().ToLowerInvariant()) {
        return $true
    }

    $capability = Get-RunnerModelCapability -ModelId $normalizedModelId
    if ($capability) {
        return @($capability.providers) -contains $normalizedProviderId
    }

    switch ($normalizedProviderId) {
        'claude-code' {
            return $normalizedModelId -match '^claude-(opus|haiku)-'
        }
        'anthropic-api' {
            return $normalizedModelId -match '^claude-(opus|haiku)-'
        }
        'openai-api' {
            return $normalizedModelId -match '^gpt-'
        }
        'github-models' {
            return $normalizedModelId -match '^(gpt|gemini)-'
        }
        default {
            return $true
        }
    }
}

function Write-RunnerProviderDiagnostic($Provider, [array]$ModelCandidates = @()) {
    if (-not $Provider) { return }

    $detail = @("Provider: $($Provider.displayName)")
    if ($Provider.selectionSource) { $detail += "source: $($Provider.selectionSource)" }
    if ($Provider.authSource) { $detail += "auth: $($Provider.authSource)" }
    $detail += "transport: $($Provider.transport)"
    Write-RunnerConsole "`e[36m  $($detail -join ' | ')`e[0m"

    if (-not [string]::IsNullOrWhiteSpace([string]$Provider.reason)) {
        $tone = if ($Provider.ready) { 90 } else { 33 }
        Write-RunnerConsole ("`e[{0}m  {1}`e[0m" -f $tone, $Provider.reason)
    }

    if ($ModelCandidates -and $ModelCandidates.Count -gt 0) {
        Write-RunnerConsole "`e[90m  Model fallback chain: $($ModelCandidates -join ' -> ')`e[0m"
    }
}

function Get-RunnerProviderProbeCandidates([string]$RequestedProviderId, [string]$ReadinessMode) {
    if ($RequestedProviderId -eq 'auto') { return @('copilot', 'github-models') }
    if ($ReadinessMode -eq 'advisory' -and $RequestedProviderId -ne 'github-models') { return @($RequestedProviderId, 'github-models') }
    return @($RequestedProviderId)
}

function Initialize-ProviderRegistry([string]$GitHubToken) {
    $preference = Get-RunnerProviderPreference -Config $Script:RunnerConfig
    $requestedProviderId = $preference.providerId
    if (-not $requestedProviderId) {
        throw "Unsupported llmProvider '$($preference.rawValue)'. Supported values are auto, copilot, github-models, claude-code, anthropic-api, and openai-api."
    }

    $readinessMode = Get-RunnerReadinessMode -Config $Script:RunnerConfig -PreferredProviderId $requestedProviderId
    $copilotEnabled = Test-RunnerProviderEnabled -Config $Script:RunnerConfig -ProviderId 'copilot'
    $githubModelsEnabled = Test-RunnerProviderEnabled -Config $Script:RunnerConfig -ProviderId 'github-models'
    $claudeCodeEnabled = Test-RunnerProviderEnabled -Config $Script:RunnerConfig -ProviderId 'claude-code'
    $anthropicApiEnabled = Test-RunnerProviderEnabled -Config $Script:RunnerConfig -ProviderId 'anthropic-api'
    $openAiApiEnabled = Test-RunnerProviderEnabled -Config $Script:RunnerConfig -ProviderId 'openai-api'
    # Only the requested provider and the providers selection can fall back to are probed.
    $candidates = Get-RunnerProviderProbeCandidates -RequestedProviderId $requestedProviderId -ReadinessMode $readinessMode
    $notProbed = [PSCustomObject]@{ ready = $false; reason = 'Not probed: provider is not a selection candidate for this run.' }
    $copilotProbe = if (-not $copilotEnabled) { [PSCustomObject]@{ ready = $false; reason = 'Copilot API is disabled in configuration.' } } elseif ('copilot' -in $candidates) { Test-CopilotProviderReady -GitHubToken $GitHubToken } else { $notProbed }
    $githubModelsReady = $githubModelsEnabled -and -not [string]::IsNullOrWhiteSpace($GitHubToken)
    $githubModelsReason = if ($githubModelsReady) { 'GitHub Models available via gh auth token.' } elseif ($githubModelsEnabled) { 'GitHub CLI not authenticated. Run: gh auth login' } else { 'GitHub Models is disabled in configuration.' }
    $claudeCodeProbe = if (-not $claudeCodeEnabled) { [PSCustomObject]@{ ready = $false; reason = 'Claude Code is disabled in configuration.' } } elseif ('claude-code' -in $candidates) { Test-ClaudeCodeProviderReady } else { $notProbed }
    $anthropicApiProbe = if (-not $anthropicApiEnabled) { [PSCustomObject]@{ ready = $false; reason = 'Anthropic API is disabled in configuration.' } } elseif ('anthropic-api' -in $candidates) { Test-AnthropicApiProviderReady -Config $Script:RunnerConfig } else { $notProbed }
    $openAiApiProbe = if (-not $openAiApiEnabled) { [PSCustomObject]@{ ready = $false; reason = 'OpenAI API is disabled in configuration.' } } elseif ('openai-api' -in $candidates) { Test-OpenAIApiProviderReady -Config $Script:RunnerConfig } else { $notProbed }

    $Script:ProviderRegistry = @{
        'copilot' = Get-RunnerProviderRecord -ProviderId 'copilot' -Enabled $copilotEnabled -Ready ([bool]$copilotProbe.ready) -Reason ([string]$copilotProbe.reason) -AuthSource 'gh' -SelectionSource $preference.source -RequestedProviderId $requestedProviderId
        'github-models' = Get-RunnerProviderRecord -ProviderId 'github-models' -Enabled $githubModelsEnabled -Ready $githubModelsReady -Reason $githubModelsReason -AuthSource 'gh' -SelectionSource $preference.source -RequestedProviderId $requestedProviderId
        'claude-code' = Get-RunnerProviderRecord -ProviderId 'claude-code' -Enabled $claudeCodeEnabled -Ready ([bool]$claudeCodeProbe.ready) -Reason ([string]$claudeCodeProbe.reason) -AuthSource 'claude' -SelectionSource $preference.source -RequestedProviderId $requestedProviderId
        'anthropic-api' = Get-RunnerProviderRecord -ProviderId 'anthropic-api' -Enabled $anthropicApiEnabled -Ready ([bool]$anthropicApiProbe.ready) -Reason ([string]$anthropicApiProbe.reason) -AuthSource 'env' -SelectionSource $preference.source -RequestedProviderId $requestedProviderId
        'openai-api' = Get-RunnerProviderRecord -ProviderId 'openai-api' -Enabled $openAiApiEnabled -Ready ([bool]$openAiApiProbe.ready) -Reason ([string]$openAiApiProbe.reason) -AuthSource 'env' -SelectionSource $preference.source -RequestedProviderId $requestedProviderId
    }

    $Script:ActiveProvider = Select-RunnerProviderFromRegistry -Registry $Script:ProviderRegistry -RequestedProviderId $requestedProviderId -ReadinessMode $readinessMode
    $Script:ApiMode = $Script:ActiveProvider.transport
}
