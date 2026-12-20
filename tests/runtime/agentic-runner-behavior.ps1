#!/usr/bin/env pwsh

param([switch]$AstraOnly)

$ErrorActionPreference = 'Stop'
$script:pass = 0
$script:fail = 0
$script:repoRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent

function Assert-True($condition, $message) {
    if ($condition) {
        Write-Host " [PASS] $message" -ForegroundColor Green
        $script:pass++
    } else {
        Write-Host " [FAIL] $message" -ForegroundColor Red
        $script:fail++
    }
}

function Assert-Equal($actual, $expected, $message) {
    Assert-True ($actual -eq $expected) "$message (expected: $expected, actual: $actual)"
}

. (Join-Path $script:repoRoot '.frontier\runtime\agentic-runner.ps1')

if ($AstraOnly) {
    $Script:ApiMode = 'copilot'
    $Script:ActiveProviderId = 'copilot'
    foreach ($label in @('GPT-6 Astra (copilot)', 'gpt-6-astra', 'GPT 6 Astra')) {
        Assert-Equal (Resolve-ModelId $label) 'gpt-6-astra' "Astra resolves exactly: $label"
    }
    $capability = Get-RunnerModelCapability 'gpt-6-astra'
    Assert-Equal $capability.transport 'responses' 'Astra uses catalog-supported Responses transport'
    Assert-Equal $capability.contextWindow 1050000 'Astra uses catalog prompt limit, not combined context limit'
    Assert-True (Test-RunnerModelSupportedByProvider 'copilot' 'gpt-6-astra') 'Copilot supports the observed Astra catalog entry'
    Assert-True (-not (Test-RunnerModelSupportedByProvider 'anthropic-api' 'gpt-6-astra')) 'Astra is not substituted into Anthropic'
    $reasoning = Get-ReasoningRequestConfig @{ reasoningLevel = 'high' } 'gpt-6-astra'
    Assert-Equal $reasoning.reasoning.effort 'high' 'Astra preserves architecture/UX reasoning preference'
    Write-Host "Results: $script:pass passed, $script:fail failed"
    if ($script:fail) { exit 1 }
    exit 0
}

Write-Host ''
Write-Host ' Agentic Runner Behavior Tests' -ForegroundColor Cyan
Write-Host ' ================================================' -ForegroundColor DarkGray

$Script:ApiMode = 'models'

function Invoke-RunnerAvailabilityFixture {}
try {
    Assert-True (-not (Test-RunnerCommandAvailable 'Invoke-RunnerAvailabilityFixture')) 'provider readiness does not mistake profile functions for supported executable commands'
} finally { Remove-Item Function:Invoke-RunnerAvailabilityFixture }

Assert-True (Test-AgenticLoopResultSucceeded ([PSCustomObject]@{ exitReason = 'text_response' })) 'agentic result helper accepts completed text responses'
foreach ($failedExitReason in @('self_review_failed', 'error', 'empty_response', 'human_required', 'circuit_breaker', 'max_iterations')) {
    Assert-True (-not (Test-AgenticLoopResultSucceeded ([PSCustomObject]@{ exitReason = $failedExitReason }))) "agentic result helper rejects $failedExitReason"
}
Assert-True (-not (Test-AgenticLoopResultSucceeded $null)) 'agentic result helper rejects missing results'

$originalLlmProviderEnv = $env:FRONTIER_LLM_PROVIDER
$originalReadinessModeEnv = $env:FRONTIER_LLM_READINESS_MODE

try {
    Assert-Equal (ConvertTo-RunnerProviderId 'models') 'github-models' 'ConvertTo-RunnerProviderId normalizes models alias'
    Assert-Equal (ConvertTo-RunnerProviderId 'github_models') 'github-models' 'ConvertTo-RunnerProviderId normalizes underscore alias'
    Assert-Equal (ConvertTo-RunnerProviderId 'copilot') 'copilot' 'ConvertTo-RunnerProviderId preserves copilot provider id'
    Assert-Equal (ConvertTo-RunnerProviderId 'claude') 'claude-code' 'ConvertTo-RunnerProviderId normalizes claude alias'
    Assert-Equal (ConvertTo-RunnerProviderId 'claude_code') 'claude-code' 'ConvertTo-RunnerProviderId normalizes claude_code alias'
    Assert-Equal (ConvertTo-RunnerProviderId 'anthropic') 'anthropic-api' 'ConvertTo-RunnerProviderId normalizes anthropic alias'
    Assert-Equal (ConvertTo-RunnerProviderId 'openai') 'openai-api' 'ConvertTo-RunnerProviderId normalizes openai alias'

    $env:FRONTIER_LLM_PROVIDER = ''
    $env:FRONTIER_LLM_READINESS_MODE = ''
    $defaultPreference = Get-RunnerProviderPreference @{ }
    Assert-Equal $defaultPreference.providerId 'auto' 'Get-RunnerProviderPreference defaults to auto when unset'
    Assert-Equal $defaultPreference.source 'default' 'Get-RunnerProviderPreference reports default source when unset'

    $configPreference = Get-RunnerProviderPreference ([PSCustomObject]@{ llmProvider = 'copilot' })
    Assert-Equal $configPreference.providerId 'copilot' 'Get-RunnerProviderPreference reads llmProvider from config'
    Assert-Equal $configPreference.source 'config' 'Get-RunnerProviderPreference reports config source'

    $env:FRONTIER_LLM_PROVIDER = 'github-models'
    $envPreference = Get-RunnerProviderPreference ([PSCustomObject]@{ llmProvider = 'copilot' })
    Assert-Equal $envPreference.providerId 'github-models' 'Get-RunnerProviderPreference lets env override config'
    Assert-Equal $envPreference.source 'env' 'Get-RunnerProviderPreference reports env source'
    $env:FRONTIER_LLM_PROVIDER = ''

    Assert-Equal (Get-RunnerReadinessMode -Config ([PSCustomObject]@{ }) -PreferredProviderId 'copilot') 'strict' 'Get-RunnerReadinessMode defaults explicit providers to strict mode'
    Assert-Equal (Get-RunnerReadinessMode -Config ([PSCustomObject]@{ }) -PreferredProviderId 'auto') 'advisory' 'Get-RunnerReadinessMode keeps auto selection advisory by default'
    Assert-Equal (Get-RunnerDefaultModel 'claude-code') 'claude-opus-4.8' 'Get-RunnerDefaultModel returns Claude default for claude-code provider'
    Assert-Equal (Get-RunnerDefaultModel 'anthropic-api') 'claude-opus-4.8' 'Get-RunnerDefaultModel returns Claude default for anthropic-api provider'
    Assert-Equal (Get-RunnerDefaultModel 'openai-api') 'gpt-5.5' 'Get-RunnerDefaultModel returns GPT default for openai-api provider'
    $claudeCapability = Get-RunnerModelCapability 'claude-opus-4.8'
    Assert-Equal $claudeCapability.contextWindow 200000 'Get-RunnerModelCapability returns Claude context window metadata'
    Assert-Equal $claudeCapability.reasoningMode 'claude-thinking' 'Get-RunnerModelCapability returns Claude reasoning metadata'
    Assert-True (Test-RunnerModelSupportedByProvider -ProviderId 'claude-code' -ModelId 'claude-opus-4.8') 'Test-RunnerModelSupportedByProvider accepts Claude model ids for claude-code'
    Assert-True (-not (Test-RunnerModelSupportedByProvider -ProviderId 'claude-code' -ModelId 'gpt-4o')) 'Test-RunnerModelSupportedByProvider rejects GPT models for claude-code'
    Assert-True (Test-RunnerModelSupportedByProvider -ProviderId 'anthropic-api' -ModelId 'claude-opus-4.8') 'Test-RunnerModelSupportedByProvider accepts Claude model ids for anthropic-api'
    Assert-True (Test-RunnerModelSupportedByProvider -ProviderId 'openai-api' -ModelId 'gpt-5.5') 'Test-RunnerModelSupportedByProvider accepts GPT model ids for openai-api'

    $providerRegistry = @{
        'copilot' = [PSCustomObject]@{ id = 'copilot'; displayName = 'Copilot API'; enabled = $true; ready = $true; reason = 'ready'; transport = 'copilot'; selectionSource = 'default'; authSource = 'gh' }
        'github-models' = [PSCustomObject]@{ id = 'github-models'; displayName = 'GitHub Models'; enabled = $true; ready = $true; reason = 'ready'; transport = 'models'; selectionSource = 'default'; authSource = 'gh' }
        'claude-code' = [PSCustomObject]@{ id = 'claude-code'; displayName = 'Claude Code'; enabled = $true; ready = $true; reason = 'ready'; transport = 'claude-code'; selectionSource = 'default'; authSource = 'claude' }
    }
    $selectedAuto = Select-RunnerProviderFromRegistry -Registry $providerRegistry -RequestedProviderId 'auto' -ReadinessMode 'advisory'
    Assert-Equal $selectedAuto.id 'copilot' 'Select-RunnerProviderFromRegistry prefers copilot in auto mode when ready'

    $providerRegistry['copilot'].ready = $false
    $selectedFallback = Select-RunnerProviderFromRegistry -Registry $providerRegistry -RequestedProviderId 'copilot' -ReadinessMode 'advisory'
    Assert-Equal $selectedFallback.id 'github-models' 'Select-RunnerProviderFromRegistry falls back in advisory mode when copilot is unavailable'

    $strictFailed = $false
    try {
        $null = Select-RunnerProviderFromRegistry -Registry $providerRegistry -RequestedProviderId 'copilot' -ReadinessMode 'strict'
    } catch {
        $strictFailed = $_.Exception.Message -match 'Copilot API is not ready'
    }
    Assert-True $strictFailed 'Select-RunnerProviderFromRegistry fails closed for explicit providers in strict mode'

    $selectedClaude = Select-RunnerProviderFromRegistry -Registry $providerRegistry -RequestedProviderId 'claude-code' -ReadinessMode 'strict'
    Assert-Equal $selectedClaude.id 'claude-code' 'Select-RunnerProviderFromRegistry selects claude-code when explicitly requested and ready'

    $providerRegistry['copilot'].ready = $true
    Assert-Equal ((Get-RunnerProviderProbeCandidates -RequestedProviderId 'auto' -ReadinessMode 'advisory') -join ',') 'copilot,github-models' 'auto selection probes only its selection candidates'
    Assert-Equal ((Get-RunnerProviderProbeCandidates -RequestedProviderId 'claude-code' -ReadinessMode 'advisory') -join ',') 'claude-code,github-models' 'advisory explicit selection probes the provider and its fallback'
    Assert-Equal ((Get-RunnerProviderProbeCandidates -RequestedProviderId 'openai-api' -ReadinessMode 'strict') -join ',') 'openai-api' 'strict explicit selection probes only the requested provider'
} finally {
    $env:FRONTIER_LLM_PROVIDER = $originalLlmProviderEnv
    $env:FRONTIER_LLM_READINESS_MODE = $originalReadinessModeEnv
}

$originalTestRunnerCommandAvailable = ${function:Test-RunnerCommandAvailable}
$originalInvokeRunnerCommand = ${function:Invoke-RunnerCommand}
$originalReadAgentDef = ${function:Read-AgentDef}
$originalGetToolSchemaList = ${function:Get-ToolSchemaList}
$originalGetLoopDetector = ${function:Get-LoopDetector}
$originalGetReasoningRequestConfig = ${function:Get-ReasoningRequestConfig}
$originalInvokeLlmChat = ${function:Invoke-LlmChat}
${function:Read-AgentDef} = {
    param($agentName, $root)
    return @{ name = $agentName; description = ''; model = ''; body = '' }
}
${function:Get-ToolSchemaList} = {
    @(
        [PSCustomObject]@{ function = [PSCustomObject]@{ name = 'file_read' } }
        [PSCustomObject]@{ function = [PSCustomObject]@{ name = 'grep_search' } }
        [PSCustomObject]@{ function = [PSCustomObject]@{ name = 'list_dir' } }
    )
}
${function:Get-LoopDetector} = {
    @{
        history = [System.Collections.ArrayList]::new()
        windowSize = 30
        warningThreshold = 10
        circuitBreakerThreshold = 20
    }
}
${function:Get-ReasoningRequestConfig} = { param($agentDef, $modelId) return @{} }
try {
    function Test-RunnerCommandAvailable {
        param([string]$CommandName)
        return ($CommandName -eq 'claude')
    }

    function Invoke-RunnerCommand {
        param([string]$FileName, [string[]]$Arguments = @())
        return [PSCustomObject]@{
            output = '{"authenticated":true}'
            exitCode = 0
        }
    }

    $claudeReady = Test-ClaudeCodeProviderReady
    Assert-True $claudeReady.ready 'Test-ClaudeCodeProviderReady reports ready when claude auth status succeeds'
    Assert-True ($claudeReady.reason -match 'authenticated') 'Test-ClaudeCodeProviderReady returns an authentication success reason'
    function Invoke-RunnerCommand {
        param([string]$FileName, [string[]]$Arguments = @())
        $failure = [InvalidOperationException]::new('Native command exceeded its deadline')
        $failure.Data['runnerCommandFailure'] = $true
        throw $failure
    }
    $claudeTimeout = Test-ClaudeCodeProviderReady
    Assert-True (-not $claudeTimeout.ready -and $claudeTimeout.reason -match 'deadline') 'a bounded Claude readiness failure becomes not-ready rather than aborting other providers'

    ${function:Invoke-LlmChat} = {
        param($token, $modelId, $messages, $tools, $RequestOptions, $maxTokens)
        throw 'synthetic reviewer failure'
    }
    $reviewFailure = Invoke-SelfReviewLoop -AgentName 'engineer' -WorkOutput 'done' -Token 't' -ModelId 'gpt-4o' -WorkspaceRoot $script:repoRoot
    Assert-Equal ([bool]$reviewFailure.approved) $false 'Invoke-SelfReviewLoop fails closed when reviewer LLM execution fails'
    Assert-True (([string]$reviewFailure.feedback) -match 'Quality gate not satisfied') 'Invoke-SelfReviewLoop returns actionable failure feedback on reviewer errors'

    ${function:Invoke-LlmChat} = {
        param($token, $modelId, $messages, $tools, $RequestOptions, $maxTokens)
        return [PSCustomObject]@{
            choices = @([PSCustomObject]@{
                message = [PSCustomObject]@{
                    content = ''
                    tool_calls = @([PSCustomObject]@{
                        id = 'review-tool-1'
                        function = [PSCustomObject]@{ name = 'list_dir'; arguments = '{"dirPath":"."}' }
                    })
                }
            })
        }
    }
    $reviewExhausted = Invoke-SelfReviewLoop -AgentName 'engineer' -WorkOutput 'done' -Token 't' -ModelId 'gpt-4o' -WorkspaceRoot $script:repoRoot -MaxReviewerIterations 1
    Assert-Equal ([bool]$reviewExhausted.approved) $false 'Invoke-SelfReviewLoop fails closed when reviewer tool turns exhaust without a verdict'
    Assert-True (([string]$reviewExhausted.feedback) -match 'did not approve') 'Reviewer exhaustion returns non-approval feedback'

    ${function:Invoke-LlmChat} = {
        param($token, $modelId, $messages, $tools, $RequestOptions, $maxTokens)
        return [PSCustomObject]@{
            choices = @([PSCustomObject]@{
                message = [PSCustomObject]@{
                    content = (@(
                        '```review'
                        'APPROVED: true'
                        '- Correctness: PASS'
                        '- Security: PASS'
                        '- Testing: PASS'
                        'FINDINGS:'
                        '```'
                    ) -join "`n")
                    tool_calls = @()
                }
            })
        }
    }
    $reviewApproved = Invoke-SelfReviewLoop -AgentName 'engineer' -WorkOutput 'done' -Token 't' -ModelId 'gpt-4o' -WorkspaceRoot $script:repoRoot -MaxReviewerIterations 1
    Assert-Equal ([bool]$reviewApproved.approved) $true 'Invoke-SelfReviewLoop accepts an explicit positive structured verdict'
    Assert-Equal @($reviewApproved.findings).Count 0 'Explicit clean review records zero findings'
} finally {
    ${function:Test-RunnerCommandAvailable} = $originalTestRunnerCommandAvailable
    ${function:Invoke-RunnerCommand} = $originalInvokeRunnerCommand
    if ($null -ne $originalReadAgentDef) { ${function:Read-AgentDef} = $originalReadAgentDef } else { Remove-Item Function:Read-AgentDef -ErrorAction SilentlyContinue }
    if ($null -ne $originalGetToolSchemaList) { ${function:Get-ToolSchemaList} = $originalGetToolSchemaList } else { Remove-Item Function:Get-ToolSchemaList -ErrorAction SilentlyContinue }
    if ($null -ne $originalGetLoopDetector) { ${function:Get-LoopDetector} = $originalGetLoopDetector } else { Remove-Item Function:Get-LoopDetector -ErrorAction SilentlyContinue }
    if ($null -ne $originalGetReasoningRequestConfig) { ${function:Get-ReasoningRequestConfig} = $originalGetReasoningRequestConfig } else { Remove-Item Function:Get-ReasoningRequestConfig -ErrorAction SilentlyContinue }
    if ($null -ne $originalInvokeLlmChat) { ${function:Invoke-LlmChat} = $originalInvokeLlmChat } else { Remove-Item Function:Invoke-LlmChat -ErrorAction SilentlyContinue }
}

$parsedFallbacks = @(ConvertFrom-ModelFallbackList "['gpt-4.1', 'gpt-4o-mini']")
Assert-Equal $parsedFallbacks.Count 2 'ConvertFrom-ModelFallbackList returns two entries'
Assert-Equal $parsedFallbacks[0] 'gpt-4.1' 'ConvertFrom-ModelFallbackList trims quotes from first entry'
Assert-Equal $parsedFallbacks[1] 'gpt-4o-mini' 'ConvertFrom-ModelFallbackList trims quotes from second entry'

$modelCandidates = @(Get-ModelCandidateList -preferredModel 'Claude Opus 4.8 (copilot)' -modelFallback 'gpt-4o-mini, gpt-4.1')
Assert-Equal $modelCandidates.Count 3 'Get-ModelCandidateList deduplicates resolved models'
Assert-Equal $modelCandidates[0] 'gpt-4.1' 'Primary model is resolved first in GitHub Models mode'
Assert-Equal $modelCandidates[1] 'gpt-4o-mini' 'Fallback candidate is preserved after primary model'
Assert-Equal $modelCandidates[2] 'gpt-4o' 'Default model is appended as final fallback'

$Script:ActiveProvider = [PSCustomObject]@{ id = 'claude-code' }
$claudeModelCandidates = @(Get-ModelCandidateList -preferredModel 'Claude Opus 4.8' -modelFallback '')
Assert-Equal $claudeModelCandidates[0] 'claude-opus-4.8' 'Get-ModelCandidateList resolves Claude aliases for claude-code provider'
Assert-Equal $claudeModelCandidates[-1] 'claude-opus-4.8' 'Get-ModelCandidateList appends Claude default model for claude-code provider'
$Script:ActiveProvider = [PSCustomObject]@{ id = 'openai-api' }
$openAiModelCandidates = @(Get-ModelCandidateList -preferredModel 'GPT-5.5' -modelFallback 'gpt-4o')
Assert-Equal $openAiModelCandidates[0] 'gpt-5.5' 'Get-ModelCandidateList resolves GPT aliases for openai-api provider'
Assert-Equal $openAiModelCandidates[-1] 'gpt-4o' 'Get-ModelCandidateList preserves configured fallback for openai-api provider'
$Script:ActiveProvider = $null

foreach ($providerId in @('copilot', 'openai-api')) {
    $Script:ActiveProvider = [PSCustomObject]@{ id = $providerId }
    foreach ($label in @('GPT-5.6 Sol (copilot)', 'gpt-5.6-sol')) {
        Assert-Equal (Resolve-ModelId $label) 'gpt-5.6-sol' "$providerId preserves the requested Sol model"
    }
    Assert-Equal (Resolve-ModelId 'GPT-5.3-Codex (copilot)') 'gpt-5.3-codex' "$providerId preserves the requested Codex version"
    $unknownRejected = $false
    try { $null = Resolve-ModelId 'GPT-5.999 unknown' }
    catch { $unknownRejected = $_.Exception.Message -match 'Unrecognized model' }
    Assert-True $unknownRejected "$providerId rejects unknown labels instead of selecting a broad alias"
}
$Script:ActiveProvider = [PSCustomObject]@{ id = 'copilot' }
Assert-Equal (Resolve-ModelId 'claude-opus-5') 'claude-opus-5' 'Canonical Claude IDs retain model identity'
$validCandidates = @(Get-ModelCandidateList 'GPT-5.6 Sol (copilot)' 'unknown-fallback')
Assert-Equal $validCandidates[0] 'gpt-5.6-sol' 'An invalid fallback does not discard a valid primary model'
$Script:ActiveProvider = $null

# Opus 5 remains a selectable label for custom agents. Without an explicit alias
# key it would fall through to the provider default, so pin the resolution per
# provider and assert the older Opus aliases still win their own longest match.
$opus5Capability = Get-RunnerModelCapability 'claude-opus-5'
Assert-True ($null -ne $opus5Capability) 'Get-RunnerModelCapability exposes claude-opus-5'
Assert-Equal $opus5Capability.reasoningMode 'claude-thinking' 'claude-opus-5 advertises Claude thinking reasoning metadata'

$Script:ActiveProvider = [PSCustomObject]@{ id = 'copilot' }
Assert-Equal (Resolve-ModelId 'Claude Opus 5 (copilot)') 'claude-opus-5' 'Resolve-ModelId maps the Opus 5 frontmatter label for copilot'
Assert-Equal (Resolve-ModelId 'Claude Opus 4.8 (copilot)') 'claude-opus-4.8' 'Opus 5 aliases do not shadow the Opus 4.8 label'
Assert-Equal (Resolve-ModelId 'GPT-5.5 (copilot)') 'gpt-5.5' 'Opus 5 aliases do not shadow GPT labels'
$Script:ActiveProvider = [PSCustomObject]@{ id = 'anthropic-api' }
Assert-Equal (Resolve-ModelId 'Claude Opus 5 (copilot)') 'claude-opus-5' 'Resolve-ModelId maps the Opus 5 label for anthropic-api'
$Script:ActiveProvider = [PSCustomObject]@{ id = 'github-models' }
Assert-Equal (Resolve-ModelId 'Claude Opus 5 (copilot)') 'gpt-4.1' 'GitHub Models downgrades the Opus 5 label to a supported GPT model'
$Script:ActiveProvider = $null

# Opus 5.5 uses different IDs per provider, keeps thinking adaptive, and rejects
# non-default sampling values, so pin resolution and request shaping.
$Script:ActiveProvider = [PSCustomObject]@{ id = 'copilot' }
Assert-Equal (Resolve-ModelId 'Claude Opus 5.5 (copilot)') 'claude-opus-5.5' 'Resolve-ModelId maps the Opus 5.5 label for copilot'
Assert-Equal (Resolve-ModelId 'Claude Opus 5 (copilot)') 'claude-opus-5' 'Opus 5.5 aliases do not shadow the Opus 5 label'
Assert-True (Test-RunnerModelSupportedByProvider 'copilot' 'claude-opus-5.5') 'Copilot supports the Opus 5.5 catalog ID'
$opus55Reasoning = Get-ReasoningRequestConfig @{ reasoningMode = 'enabled'; reasoningLevel = 'medium' } 'claude-opus-5.5'
Assert-Equal $opus55Reasoning.thinking.type 'adaptive' 'Opus 5.5 never receives the rejected enabled thinking type'
Assert-Equal $opus55Reasoning.output_config.effort 'medium' 'Opus 5.5 receives the requested effort level'
$opus55Disabled = Get-ReasoningRequestConfig @{ reasoningMode = 'disabled'; reasoningLevel = 'low' } 'claude-opus-5.5'
Assert-Equal $opus55Disabled.thinking.type 'adaptive' 'Opus 5.5 keeps adaptive thinking when a disabled mode is requested'
Assert-Equal $opus55Disabled.output_config.effort 'low' 'Opus 5.5 keeps the requested effort when a disabled mode is requested'
$opus5Disabled = Get-ReasoningRequestConfig @{ reasoningMode = 'disabled'; reasoningLevel = 'low' } 'claude-opus-5'
Assert-Equal $opus5Disabled.Count 0 'Opus 5 still honors a disabled thinking mode'
Assert-True ((Get-RunnerModelCapability 'claude-opus-5.5')['fixedSampling']) 'Opus 5.5 capability marks sampling parameters as fixed'
Assert-True (-not (Get-RunnerModelCapability 'claude-opus-5')['fixedSampling']) 'Opus 5 keeps configurable sampling'
foreach ($providerId in @('anthropic-api', 'claude-code')) {
    $Script:ActiveProvider = [PSCustomObject]@{ id = $providerId }
    Assert-Equal (Resolve-ModelId 'Claude Opus 5.5 (copilot)') 'claude-opus-5-5' "Resolve-ModelId maps the Opus 5.5 label for $providerId"
    Assert-True (Test-RunnerModelSupportedByProvider $providerId 'claude-opus-5-5') "$providerId supports the Anthropic Opus 5.5 ID"
}
$Script:ActiveProvider = [PSCustomObject]@{ id = 'anthropic-api' }
$anthropicOpus55Reasoning = Get-ReasoningRequestConfig @{ reasoningLevel = 'high' } 'claude-opus-5-5'
Assert-Equal $anthropicOpus55Reasoning.output_config.effort 'high' 'Anthropic API Opus 5.5 receives the requested effort'
Assert-Equal (Get-ReasoningRequestConfig @{ reasoningLevel = 'high' } 'claude-opus-4.8').Count 0 'Anthropic API keeps the existing request shape for older Claude models'
$Script:ActiveProvider = [PSCustomObject]@{ id = 'github-models' }
Assert-Equal (Resolve-ModelId 'Claude Opus 5.5 (copilot)') 'gpt-4.1' 'GitHub Models downgrades the Opus 5.5 label to a supported GPT model'
$Script:ActiveProvider = [PSCustomObject]@{ id = 'openai-api' }
Assert-Equal (Resolve-ModelId 'Claude Opus 5.5 (copilot)') 'gpt-5.6-sol' 'OpenAI API downgrades the Opus 5.5 label to a supported GPT model'

$script:capturedRequestBodies = @{}
$script:capturedRequestTimeouts = @{}
function Invoke-RestMethod {
    param($Uri, $Method, $Headers, $Body, $TimeoutSec, $ErrorAction)
    $parsed = $Body | ConvertFrom-Json -AsHashtable
    $script:capturedRequestBodies["$($Script:ActiveProvider.id)/$($parsed.model)"] = $parsed
    $script:capturedRequestTimeouts[$Script:ActiveProvider.id] = $TimeoutSec
    return [PSCustomObject]@{
        content = @([PSCustomObject]@{ type = 'text'; text = 'Fixture response' })
        stop_reason = 'end_turn'
        choices = @([PSCustomObject]@{ message = [PSCustomObject]@{ role = 'assistant'; content = 'Fixture response'; tool_calls = @() } })
    }
}
$opusRequestCases = @(@('anthropic-api', 'claude-opus-5-5'), @('anthropic-api', 'claude-opus-5'), @('copilot', 'claude-opus-5.5'))
try {
    foreach ($request in $opusRequestCases) {
        $Script:ActiveProvider = [PSCustomObject]@{ id = $request[0] }
        $requestOptions = Get-ReasoningRequestConfig @{ reasoningLevel = 'medium' } $request[1]
        $null = Invoke-LlmChat -token 'test' -modelId $request[1] -messages @(@{ role = 'user'; content = 'hi' }) -tools @() -RequestOptions $requestOptions
    }
    $anthropicOpus55Body = $script:capturedRequestBodies['anthropic-api/claude-opus-5-5']
    $anthropicOpus5Body = $script:capturedRequestBodies['anthropic-api/claude-opus-5']
    $copilotOpus55Body = $script:capturedRequestBodies['copilot/claude-opus-5.5']
    Assert-True ($anthropicOpus55Body -and -not $anthropicOpus55Body.ContainsKey('temperature')) 'Anthropic Opus 5.5 requests omit the rejected temperature value'
    Assert-True ($anthropicOpus55Body -and $anthropicOpus55Body['thinking'] -and $anthropicOpus55Body['thinking']['type'] -eq 'adaptive' -and $anthropicOpus55Body['output_config'] -and $anthropicOpus55Body['output_config']['effort'] -eq 'medium') 'Anthropic Opus 5.5 requests carry adaptive thinking and effort'
    Assert-True ($anthropicOpus5Body -and $anthropicOpus5Body.temperature -eq 0.1 -and -not $anthropicOpus5Body.ContainsKey('thinking')) 'Anthropic Opus 5 requests keep their existing shape'
    Assert-Equal $anthropicOpus55Body['max_tokens'] 16384 'Anthropic Opus 5.5 uses a larger default when maxTokens is omitted'
    Assert-Equal $copilotOpus55Body['max_tokens'] 16384 'Copilot Opus 5.5 uses a larger default when maxTokens is omitted'
    Assert-Equal $anthropicOpus5Body['max_tokens'] 4096 'Opus 5 retains its previous default output limit'
    Assert-Equal $script:capturedRequestTimeouts['anthropic-api'] 600 'Direct Anthropic requests have a finite model-call deadline'
    Assert-True ($copilotOpus55Body -and -not $copilotOpus55Body.ContainsKey('temperature')) 'Copilot Opus 5.5 requests omit the rejected temperature value'
    foreach ($request in $opusRequestCases) {
        $Script:ActiveProvider = [PSCustomObject]@{ id = $request[0] }
        $requestOptions = Get-ReasoningRequestConfig @{ reasoningLevel = 'medium' } $request[1]
        foreach ($limit in @(512, 700, 4096, 32768)) {
            $null = Invoke-LlmChat -token 'test' -modelId $request[1] -messages @(@{ role = 'user'; content = 'hi' }) -tools @() -RequestOptions $requestOptions -maxTokens $limit
            $body = $script:capturedRequestBodies["$($request[0])/$($request[1])"]
            Assert-Equal $body['max_tokens'] $limit "$($request[0])/$($request[1]) preserves the explicit $limit-token cap"
        }
    }
} finally {
    Remove-Item Function:Invoke-RestMethod -ErrorAction SilentlyContinue
}
$Script:ActiveProvider = $null

$originalProviderRegistry = $Script:ProviderRegistry
$originalRunnerConfig = $Script:RunnerConfig
try {
    foreach ($status in @(401, 403)) {
        foreach ($enabled in @($false, $true)) {
            $Script:ApiMode = 'copilot'
            $Script:ActiveProvider = [PSCustomObject]@{ id = 'copilot' }
            $Script:RunnerConfig = @{ llmProvider = 'copilot' }
            $Script:ProviderRegistry = @{
                'github-models' = [PSCustomObject]@{ id = 'github-models'; enabled = $enabled; ready = $enabled; reason = '' }
            }
            $script:authRequests = 0
            $script:authStatus = $status
            function Invoke-RestMethod {
                param($Uri, $Method, $Headers, $Body, $TimeoutSec, $ErrorAction)
                $script:authRequests++
                if ($script:authRequests -gt 1) { throw 'Unexpected provider retry' }
                $response = [Net.Http.HttpResponseMessage]::new([Net.HttpStatusCode]$script:authStatus)
                throw [Microsoft.PowerShell.Commands.HttpResponseException]::new('Authentication fixture', $response)
            }
            $authError = ''
            try { $null = Invoke-LlmChat -token 'fixture' -modelId 'gpt-4o' -messages @() -tools @() }
            catch { $authError = $_.Exception.Message }
            Assert-True ($authError -match "HTTP $status") "HTTP $status remains an explicit authentication failure"
            Assert-True ($script:authRequests -eq 1 -and (Get-ActiveProviderId) -eq 'copilot') "HTTP $status cannot transfer execution to another provider (enabled=$enabled)"
        }
    }
} finally {
    Remove-Item Function:Invoke-RestMethod -ErrorAction SilentlyContinue
    $Script:ProviderRegistry = $originalProviderRegistry
    $Script:RunnerConfig = $originalRunnerConfig
    $Script:ActiveProvider = $null
    $Script:ApiMode = 'models'
}

$nativeNode = (Get-Command node -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
$echo = Invoke-RunnerCommandWithInput -FileName $nativeNode -Arguments @('-e',
    'let s="";process.stdin.setEncoding("utf8");process.stdin.on("data",c=>s+=c);process.stdin.on("end",()=>process.stdout.write(s));') `
    -InputText "fixture ' `" & `nsecond line" -TimeoutSeconds 10
Assert-Equal $echo.output "fixture ' `" & `nsecond line" 'Bounded runner preserves stdin bytes without shell interpretation'
Assert-Equal $echo.exitCode 0 'Bounded runner reports successful child exit'
$shimRoot = Join-Path ([IO.Path]::GetTempPath()) "frontier-native-shim-$([guid]::NewGuid().ToString('N'))"
[void][IO.Directory]::CreateDirectory($shimRoot)
try {
    $shim = Join-Path $shimRoot 'fixture.ps1'
    [IO.File]::WriteAllText($shim, 'param([string]$Value); @{ text = ($input -join "`n"); argument = $Value } | ConvertTo-Json -Compress')
    $unicode = [string][char]0x00e9 + [char]0x20ac + [char]::ConvertFromUtf32(0x1f642)
    $quoted = "a'b" + [char]0x2019 + '; Write-Output unexpected'
    $shimResult = Invoke-RunnerCommandWithInput -FileName $shim -Arguments @($quoted) -InputText $unicode -TimeoutSeconds 10
    $shimOutput = $shimResult.output | ConvertFrom-Json
    Assert-Equal $shimOutput.text $unicode 'PowerShell shims receive non-ASCII stdin unchanged'
    Assert-Equal $shimOutput.argument $quoted 'Shim arguments are data even when they contain straight or typographic quotes'
    $noArguments = Invoke-RunnerCommandWithInput -FileName $shim -InputText $unicode -TimeoutSeconds 10
    Assert-Equal ($noArguments.output | ConvertFrom-Json).text $unicode 'A shim command without arguments still resolves its entire path'
    $dateArgument = '2026-10-05T00:00:00Z'
    $dated = Invoke-RunnerCommandWithInput -FileName $shim -Arguments @($dateArgument) -TimeoutSeconds 10
    $datedOutput = [Text.Json.JsonDocument]::Parse($dated.output)
    try { Assert-Equal $datedOutput.RootElement.GetProperty('argument').GetString() $dateArgument 'Date-like shim arguments are not reformatted' }
    finally { $datedOutput.Dispose() }
} finally { Remove-Item -LiteralPath $shimRoot -Recurse -Force }
$earlyExit = Invoke-RunnerCommandWithInput -FileName $nativeNode -Arguments @('-e',
    'process.stderr.write("fixture model unavailable");process.exit(17);') -InputText ('x' * 1MB) -TimeoutSeconds 10
Assert-True ($earlyExit.exitCode -eq 17 -and $earlyExit.output -match 'fixture model unavailable') 'early child failure preserves exit status and stderr rather than only a pipe error'
foreach ($mode in @('timeout', 'output', 'cancelled')) {
    $cancel = [Threading.CancellationTokenSource]::new()
    try {
        if ($mode -eq 'cancelled') { $cancel.CancelAfter(100) }
        $child = if ($mode -eq 'output') { 'process.stdout.write("x".repeat(4096));setTimeout(()=>{},20000)' }
            else { 'setTimeout(()=>{},20000)' }
        $failed = ''
        try {
            $null = Invoke-RunnerCommandWithInput -FileName $nativeNode -Arguments @('-e', $child) `
                -TimeoutSeconds 1 -MaxOutputBytes 1024 -CancellationToken $cancel.Token
        } catch { $failed = $_.Exception.Message }
        $pattern = switch ($mode) { 'timeout' { 'deadline' } 'output' { 'output exceeded' } default { 'cancel' } }
        Assert-True ($failed -match $pattern) "Bounded native runner rejects $mode rather than returning success"
    } finally { $cancel.Dispose() }
}

# Sonnet 5 remains a selectable custom-agent label. Pin its provider
# resolution and ensure the generic Sonnet alias cannot shadow it.
$sonnet5Capability = Get-RunnerModelCapability 'claude-sonnet-5'
Assert-True ($null -ne $sonnet5Capability) 'Get-RunnerModelCapability exposes claude-sonnet-5'
Assert-Equal $sonnet5Capability.contextWindow 1000000 'claude-sonnet-5 advertises its 1M token context window'
Assert-Equal $sonnet5Capability.reasoningMode 'claude-thinking' 'claude-sonnet-5 advertises Claude thinking reasoning metadata'

$Script:ActiveProvider = [PSCustomObject]@{ id = 'copilot' }
Assert-Equal (Resolve-ModelId 'Claude Sonnet 5 (copilot)') 'claude-sonnet-5' 'Resolve-ModelId maps the Sonnet 5 frontmatter label for copilot'
Assert-Equal (Resolve-ModelId 'Claude Sonnet 4.5 (copilot)') 'claude-sonnet-4.5' 'Sonnet 5 aliases do not shadow the Sonnet 4.5 label'
$sonnet45Capability = Get-RunnerModelCapability 'claude-sonnet-4.5'
Assert-True ($sonnet45Capability.providers -contains 'copilot') 'claude-sonnet-4.5 capability supports copilot'
$Script:ActiveProvider = [PSCustomObject]@{ id = 'claude-code' }
Assert-Equal (Resolve-ModelId 'Claude Sonnet 5 (copilot)') 'claude-sonnet-5' 'Resolve-ModelId maps the Sonnet 5 label for claude-code'
Assert-Equal (Resolve-ModelId 'Claude Sonnet 4.5 (copilot)') 'claude-sonnet-4.5' 'Resolve-ModelId maps the Sonnet 4.5 label for claude-code'
Assert-True ($sonnet45Capability.providers -contains 'claude-code') 'claude-sonnet-4.5 capability supports claude-code'
$Script:ActiveProvider = [PSCustomObject]@{ id = 'anthropic-api' }
Assert-Equal (Resolve-ModelId 'Claude Sonnet 5 (copilot)') 'claude-sonnet-5' 'Resolve-ModelId maps the Sonnet 5 label for anthropic-api'
Assert-Equal (Resolve-ModelId 'Claude Sonnet 4.5 (copilot)') 'claude-sonnet-4.5' 'Resolve-ModelId maps the Sonnet 4.5 label for anthropic-api'
Assert-True ($sonnet45Capability.providers -contains 'anthropic-api') 'claude-sonnet-4.5 capability supports anthropic-api'
$Script:ActiveProvider = [PSCustomObject]@{ id = 'github-models' }
Assert-Equal (Resolve-ModelId 'Claude Sonnet 5 (copilot)') 'gpt-4.1' 'GitHub Models downgrades the Sonnet 5 label to a supported GPT model'
$Script:ActiveProvider = $null

$pickerPath = Join-Path $repoRoot 'vscode-extension\src\commands\addAgentInternals.ts'
$pickerContent = Get-Content $pickerPath -Raw
Assert-True ($pickerContent -match 'Claude Sonnet 5 \(copilot\)') 'custom-agent model picker exposes Claude Sonnet 5'

$freshUtcDate = [datetime]::SpecifyKind([datetime]'2026-06-11T12:34:56', [System.DateTimeKind]::Utc)
$parsedUtcDate = Get-LoopStateLastTouchedUtc ([PSCustomObject]@{ lastIterationAt = $freshUtcDate })
Assert-Equal $parsedUtcDate.UtcDateTime $freshUtcDate 'runner loop-state parser preserves the UTC instant of materialized JSON timestamps'

$anthropicResponse = ConvertFrom-AnthropicResponse ([PSCustomObject]@{
    stop_reason = 'tool_use'
    content = @(
        [PSCustomObject]@{ type = 'text'; text = 'Need to inspect the workspace.' },
        [PSCustomObject]@{ type = 'tool_use'; id = 'toolu_123'; name = 'list_dir'; input = @{ dirPath = 'docs' } }
    )
})
Assert-Equal $anthropicResponse.choices[0].message.content 'Need to inspect the workspace.' 'ConvertFrom-AnthropicResponse preserves text content'
Assert-Equal $anthropicResponse.choices[0].message.tool_calls[0].function.name 'list_dir' 'ConvertFrom-AnthropicResponse normalizes Anthropic tool use blocks'
Assert-True ($null -eq (Get-MessageFieldValue $anthropicResponse.choices[0].message 'response_items')) 'Responses without thinking keep the existing normalized message shape'

# Opus 5.5 always thinks; signed thinking blocks must be replayed unmodified before tool results.
$thinkingResponse = ConvertFrom-AnthropicResponse ([PSCustomObject]@{
    stop_reason = 'tool_use'
    content = @(
        [PSCustomObject]@{ type = 'thinking'; thinking = ''; signature = 'sig-abc' },
        [PSCustomObject]@{ type = 'tool_use'; id = 'toolu_456'; name = 'list_dir'; input = @{ dirPath = 'src' } }
    )
})
$thinkingMessage = $thinkingResponse.choices[0].message
Assert-Equal $thinkingMessage.response_items_transport 'anthropic' 'Anthropic replay is explicitly tagged with its transport'
$replayHistory = ConvertTo-AnthropicMessage -Messages @(
    @{ role = 'user'; content = 'inspect src' },
    @{ role = 'assistant'; content = ''; tool_calls = @($thinkingMessage.tool_calls); response_items = @(Get-MessageFieldValue $thinkingMessage 'response_items') },
    @{ role = 'tool'; tool_call_id = 'toolu_456'; content = 'README.md' }
)
$replayedBlocks = @($replayHistory.messages[1].content)
Assert-Equal ((@($replayedBlocks | ForEach-Object { $_.type })) -join ',') 'thinking,tool_use' 'ConvertTo-AnthropicMessage replays thinking and tool_use blocks in order'
Assert-Equal $replayedBlocks[0].signature 'sig-abc' 'ConvertTo-AnthropicMessage preserves the thinking signature'
Assert-Equal $replayHistory.messages[2].content[0].tool_use_id 'toolu_456' 'Tool results still follow the replayed assistant turn'

Assert-Equal (ConvertTo-ClaudeCodeModelId 'claude-opus-4.8') 'claude-opus-4-8' 'ConvertTo-ClaudeCodeModelId normalizes dot-version Claude model ids for CLI usage'

$claudeToolList = Get-ClaudeCodeAllowedTool @(
    @{ function = @{ name = 'file_read' } },
    @{ function = @{ name = 'file_edit' } },
    @{ function = @{ name = 'terminal_exec' } },
    @{ function = @{ name = 'list_dir' } }
)
Assert-Equal $claudeToolList '""' 'Claude Code native tools stay disabled until they route through Frontier guards'

$providerTools = Get-AgentProviderToolSchema -AgentName 'engineer' -Tools @(
    @{ function = @{ name = 'file_read' } },
    @{ function = @{ name = 'terminal_exec' } }
)
Assert-Equal @($providerTools).Count 1 'autonomous provider schema removes terminal_exec for normal agents'
Assert-Equal ([string]$providerTools.function.name) 'file_read' 'autonomous provider schema preserves guarded file tools'

$claudeNormalized = ConvertFrom-ClaudeCodeResponse '{"result":"Updated the auth flow and added tests.","session_id":"abc"}'
Assert-Equal $claudeNormalized.choices[0].message.content 'Updated the auth flow and added tests.' 'ConvertFrom-ClaudeCodeResponse normalizes json result payloads'

$claudeRawText = ConvertFrom-ClaudeCodeResponse 'Plain text response from Claude Code'
Assert-Equal $claudeRawText.choices[0].message.content 'Plain text response from Claude Code' 'ConvertFrom-ClaudeCodeResponse falls back to raw text when output is not json'

$originalInvokeRunnerCommandWithInput = ${function:Invoke-RunnerCommandWithInput}
try {
    $script:capturedClaudeArguments = @()
    function Invoke-RunnerCommandWithInput {
        param([string]$FileName, [string[]]$Arguments = @(), [string]$InputText = '', [int]$TimeoutSeconds = 0)
        $script:capturedClaudeArguments = @($Arguments)
        $script:capturedClaudeTimeout = $TimeoutSeconds
        return [PSCustomObject]@{
            output = '{"result":"Claude bridge executed successfully."}'
            exitCode = 0
        }
    }

    $claudeResponse = Invoke-ClaudeCodePrintMode -ModelId 'claude-opus-4.8' -Messages @(
        @{ role = 'system'; content = 'Follow repo rules.' },
        @{ role = 'user'; content = 'Inspect the workspace and summarize the next step.' }
    ) -Tools @(
        @{ function = @{ name = 'file_read' } },
        @{ function = @{ name = 'grep_search' } }
    ) -RequestOptions @{ effort = 'medium' }
    Assert-Equal $claudeResponse.choices[0].message.content 'Claude bridge executed successfully.' 'Invoke-ClaudeCodePrintMode returns normalized Claude Code output'
    $permissionIndex = [Array]::IndexOf($script:capturedClaudeArguments, '--permission-mode')
    $toolsIndex = [Array]::IndexOf($script:capturedClaudeArguments, '--tools')
    Assert-Equal $script:capturedClaudeArguments[$permissionIndex + 1] 'dontAsk' 'Claude bridge does not bypass native permissions'
    Assert-Equal $script:capturedClaudeArguments[$toolsIndex + 1] '""' 'Claude bridge passes an empty native-tool list'
    Assert-Equal $script:capturedClaudeTimeout 600 'Claude Code calls use the finite model-call deadline'
} finally {
    ${function:Invoke-RunnerCommandWithInput} = $originalInvokeRunnerCommandWithInput
}

Assert-True (Test-IsModelAvailabilityError 'Copilot API error (HTTP 404): model not found') 'Model availability detector matches model-not-found errors'
Assert-True (-not (Test-IsModelAvailabilityError 'Copilot API error (HTTP 429): rate limit exceeded')) 'Model availability detector ignores rate-limit errors'

Assert-Equal (Get-ModelContextWindow 'gpt-4o') 128000 'Get-ModelContextWindow returns GPT-4o context size'
Assert-Equal (Get-ModelContextWindow 'claude-opus-4.8') 200000 'Get-ModelContextWindow returns Claude context size'

$Script:ActiveProvider = [PSCustomObject]@{ id = 'copilot' }
$gptReasoning = Get-ReasoningRequestConfig -agentDef @{ reasoningLevel = 'high' } -modelId 'gpt-5.5'
Assert-Equal $gptReasoning.reasoning.effort 'high' 'Get-ReasoningRequestConfig uses metadata-driven GPT reasoning support'

$Script:ActiveProvider = [PSCustomObject]@{ id = 'claude-code' }
$claudeCliReasoning = Get-ReasoningRequestConfig -agentDef @{ reasoningLevel = 'medium' } -modelId 'claude-opus-4.8'
Assert-Equal $claudeCliReasoning.effort 'medium' 'Get-ReasoningRequestConfig emits Claude Code effort settings for Claude models'

$originalClaudeBridge = ${function:Invoke-ClaudeCodePrintMode}
try {
    function Invoke-ClaudeCodePrintMode {
        param(
            [string]$ModelId,
            [array]$Messages,
            [array]$Tools,
            [hashtable]$RequestOptions = @{}
        )

        return @{
            choices = @(
                @{
                    message = @{
                        content = 'Claude Code handled the request.'
                        tool_calls = @()
                    }
                    finish_reason = 'stop'
                }
            )
        }
    }

    $claudeBridgeResponse = Invoke-LlmChat -token '' -modelId 'claude-opus-4.8' -messages @(@{ role = 'user'; content = 'hello' }) -tools @() -RequestOptions @{ effort = 'medium' }
    Assert-Equal $claudeBridgeResponse.choices[0].message.content 'Claude Code handled the request.' 'Invoke-LlmChat routes claude-code provider requests through the Claude bridge'
} finally {
    ${function:Invoke-ClaudeCodePrintMode} = $originalClaudeBridge
}

    $Script:ActiveProvider = [PSCustomObject]@{ id = 'copilot' }
$claudeReasoning = Get-ReasoningRequestConfig -agentDef @{ reasoningLevel = 'medium' } -modelId 'claude-opus-4.8'
Assert-Equal $claudeReasoning.thinking.type 'adaptive' 'Get-ReasoningRequestConfig uses metadata-driven Claude reasoning support'
$Script:ActiveProvider = $null

$learningRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("agentx-learning-$([System.IO.Path]::GetRandomFileName())")
try {
    New-Item -ItemType Directory -Path (Join-Path $learningRoot 'memories') -Force | Out-Null
    Set-Content -Path (Join-Path $learningRoot 'memories\conventions.md') -Encoding ascii -Value @(
        '- 2026-06-20: Use model version sweeps to update live defaults and bundled extension assets.'
        '- 2026-05-17: Sync bundled extension assets after root docs change.'
        'This prose is not a bullet and should not be loaded.'
    )
    Set-Content -Path (Join-Path $learningRoot 'memories\pitfalls.md') -Encoding ascii -Value @(
        '- 2026-04-30: Loop gate mistakes happen when agents edit before starting the quality loop.'
        '- Ranking unrelated note should not match deployment terms.'
    )
    Set-Content -Path (Join-Path $learningRoot 'memories\decisions.md') -Encoding ascii -Value @(
        '- 2026-01-01: Prefer billing schema evidence before rollout.'
    )

    $curatedLearnings = @(Get-RunnerCuratedLearnings -WorkspaceRoot $learningRoot)
    Assert-Equal $curatedLearnings.Count 5 'Get-RunnerCuratedLearnings loads only bullet memories from curated files'
    Assert-Equal $curatedLearnings[0].category 'conventions' 'Get-RunnerCuratedLearnings preserves memory category'
    Assert-Equal $curatedLearnings[0].date '2026-06-20' 'Get-RunnerCuratedLearnings extracts leading dates'
    Assert-True (-not ($curatedLearnings.text -contains 'This prose is not a bullet and should not be loaded.')) 'Get-RunnerCuratedLearnings skips non-bullet prose'

    $modelMatches = @(Get-RunnerRelevantLearnings -WorkspaceRoot $learningRoot -Query 'model version bundled assets' -Limit 2)
    Assert-Equal $modelMatches.Count 2 'Get-RunnerRelevantLearnings respects the requested result limit'
    Assert-True ($modelMatches[0].text -match 'model version sweeps') 'Get-RunnerRelevantLearnings ranks strongest keyword overlap first'
    Assert-True ($modelMatches[1].text -match 'bundled extension assets') 'Get-RunnerRelevantLearnings includes lower-scoring relevant memories'

    $billingMatches = @(Get-RunnerRelevantLearnings -WorkspaceRoot $learningRoot -Query 'billing schema evidence' -Limit 5)
    Assert-Equal $billingMatches.Count 1 'Get-RunnerRelevantLearnings filters out non-matching memories'
    Assert-Equal $billingMatches[0].category 'decisions' 'Get-RunnerRelevantLearnings returns category metadata with matches'

    $noMatches = @(Get-RunnerRelevantLearnings -WorkspaceRoot $learningRoot -Query 'nonexistent orchid topic' -Limit 5)
    Assert-Equal $noMatches.Count 0 'Get-RunnerRelevantLearnings returns no results for unrelated queries'
} finally {
    Remove-Item -Path $learningRoot -Recurse -Force -ErrorAction SilentlyContinue
}

$largeMessages = @(
    @{ role = 'system'; content = 'system prompt' }
)
for ($i = 0; $i -lt 25; $i++) {
    $largeMessages += @{ role = 'user'; content = ('x' * 1000) }
}

$compacted = @(Invoke-ContextCompaction -Messages $largeMessages -ModelId 'gpt-4o' -KeepRecent 12 -MinRecent 4 -ThresholdPercent 0.01)
$compactionUsage = Get-ConversationTokenUsage -Messages $compacted -ModelId 'gpt-4o' -ThresholdPercent 0.01
Assert-True ($compacted.Count -lt $largeMessages.Count) 'Invoke-ContextCompaction prunes messages when token threshold is exceeded'
Assert-True ($compacted[1].content -match '^\[Context Compaction(?: Summary)?\]') 'Invoke-ContextCompaction inserts a compaction summary message'
Assert-True ($compactionUsage.totalTokens -le $compactionUsage.thresholdTokens) 'Invoke-ContextCompaction compacts to within the configured token threshold'

$replayText = 'r' * 400
$replayedAssistant = @{ role = 'assistant'; content = $replayText; response_items = @(@{ type = 'message'; content = $replayText }); response_items_transport = 'responses' }
$plainAssistant = @{ role = 'assistant'; content = $replayText }
Assert-True ((Get-ApproxMessageTokenCount $replayedAssistant) -lt (2 * (Get-ApproxMessageTokenCount $plainAssistant))) 'replayed assistant content is not counted twice'
Assert-True ((Get-ApproxMessageTokenCount $replayedAssistant) -ge (Get-ApproxMessageTokenCount $plainAssistant)) 'replay estimate still covers the larger serialized form'

$compactionSummaryContent = @"
[Context Compaction Summary]
Decisions
- Use PostgreSQL.
Preferences
- None
Constraints
- Stay within budget.
Open Questions
- None
Current State
- Migration pending.
Important References
- src/app.ts
"@
$summaryHeavyMessages = @(
    @{ role = 'system'; content = 'You are a test agent.' },
    @{ role = 'user'; content = $compactionSummaryContent }
)
for ($i = 0; $i -lt 15; $i++) {
    $summaryHeavyMessages += @{ role = 'assistant'; content = ('history ' + $i + ' ' + ('y' * 800)) }
}

$summaryCompacted = @(Invoke-ContextCompaction -Messages $summaryHeavyMessages -ModelId 'gpt-4o' -KeepRecent 6 -MinRecent 3 -ThresholdPercent 0.01)
$summaryMessages = @($summaryCompacted | Where-Object { $_.content -is [string] -and $_.content.StartsWith('[Context Compaction Summary]') })
Assert-Equal $summaryMessages.Count 1 'Invoke-ContextCompaction keeps a single merged compaction summary message'
Assert-True ($summaryMessages[0].content -match 'Decisions') 'Merged compaction summary preserves structured sections'
Assert-True ($summaryMessages[0].content -match 'Deterministic facts') 'Merged compaction summary now carries deterministic fact extraction'

$script:compactionSummaryRequest = $null
$originalInvokeLlmChat = ${function:Invoke-LlmChat}
function Invoke-LlmChat {
    param(
        [string]$token,
        [string]$modelId,
        [array]$messages,
        [array]$tools,
        [hashtable]$RequestOptions = @{},
        [int]$maxTokens = 4096
    )

    $script:compactionSummaryRequest = @($messages)
    return @{
        choices = @(
            @{
                message = @{
                    content = @"
Decisions
- Use PostgreSQL.
- Capture the billing schema change.
Preferences
- None
Constraints
- Stay within budget.
Open Questions
- None
Current State
- Migration pending.
- Billing schema updated.
Important References
- src/app.ts
- docs/billing.md
"@
                }
            }
        )
    }
}

try {
    $llmSummaryMessages = @(
        @{ role = 'system'; content = 'You are a test agent.' },
        @{ role = 'user'; content = $compactionSummaryContent }
    )
    for ($i = 0; $i -lt 10; $i++) {
        $content = if ($i -eq 2) {
            'billing schema updated for invoice export and reconciliation'
        } else {
            'history ' + $i + ' ' + ('z' * 850)
        }
        $llmSummaryMessages += @{ role = 'assistant'; content = $content }
    }

    $llmSummaryCompacted = @(Invoke-ContextCompaction -Messages $llmSummaryMessages -Token 'fake-token' -ModelId 'gpt-4o' -KeepRecent 4 -MinRecent 3 -ThresholdPercent 0.01)
    $llmSummaryMessage = @($llmSummaryCompacted | Where-Object { $_.content -is [string] -and $_.content.StartsWith('[Context Compaction Summary]') })[0]
    Assert-True ($null -ne $script:compactionSummaryRequest) 'Invoke-ContextCompaction calls Invoke-LlmChat when a token is available for summary generation'
    Assert-True ($script:compactionSummaryRequest[1].content -match 'Previous Compaction Summary') 'Compaction summary request includes the prior summary context'
    Assert-True ($script:compactionSummaryRequest[1].content -match 'billing schema updated') 'Compaction summary request includes newly pruned turns'
    Assert-True ($llmSummaryMessage.content -match 'Capture the billing schema change') 'Compaction summary stores the merged LLM summary output'
    Assert-True ($llmSummaryMessage.content -match 'docs/billing\.md') 'Compaction summary preserves new important references from the merged summary'
} finally {
    ${function:Invoke-LlmChat} = $originalInvokeLlmChat
}

$fallbackSummary = Invoke-CompactionSummary -Token '' -ModelId 'gpt-4o' -ExistingSummary 'Decisions: keep billing changes documented.' -Messages @(
    @{ role = 'assistant'; content = 'Updated docs/billing.md for issue #42.'; tool_calls = @(@{ function = @{ name = 'file_edit' } }) }
    @{ role = 'user'; content = 'Need follow-up in src/app.ts before rollout.' }
)
Assert-True ($fallbackSummary -match 'Deterministic facts') 'Invoke-CompactionSummary falls back to deterministic facts when no token is available'
Assert-True ($fallbackSummary -match 'docs/billing\.md') 'Deterministic compaction fallback preserves file references'
Assert-True ($fallbackSummary -match '#42') 'Deterministic compaction fallback preserves issue references'

Push-ExecutionSummaryScope
Add-ExecutionSummaryEvent -Type 'COMPACTION' -Message 'Initial compaction event.'
Add-ExecutionSummaryEvent -Type 'COMPACTION' -Message 'Latest compaction event.' -ReplaceExisting
Add-ExecutionSummaryEvent -Type 'HUMAN RESPONSE' -Message 'Use the existing auth flow.' -ReplaceExisting
$executionSummaryEvents = @(Pop-ExecutionSummaryScope)
$executionSummary = Format-ExecutionSummary -Events $executionSummaryEvents
Assert-True ($executionSummary -match '\[EXECUTION SUMMARY\] COMPACTION: Latest compaction event\.') 'Format-ExecutionSummary keeps the latest replaceable event per type'
Assert-True (-not ($executionSummary -match 'Initial compaction event')) 'Format-ExecutionSummary replaces superseded singleton events'
Assert-True ($executionSummary -match '\[EXECUTION SUMMARY\] HUMAN RESPONSE: Use the existing auth flow\.') 'Format-ExecutionSummary includes other captured runtime events'

$boundedSessionSummary = Build-BoundedSessionSummary -Messages @(
    @{ role = 'system'; content = 'system prompt' },
    @{ role = 'user'; content = 'Implement the login flow with bounded session state.' },
    @{ role = 'assistant'; content = "[Context Compaction Summary]`nDecisions`n- Keep login simple.`nCurrent State`n- Need regression coverage." }
) -FinalText ('Resolved the flow and added regression coverage. ' + ('x' * 240)) -ExecutionSummaryEvents @(
    @{ type = 'WARN'; message = 'A fallback path was used.' }
) -MaxChars 180
Assert-True ($boundedSessionSummary.Length -le 180) 'Build-BoundedSessionSummary enforces the configured character budget'
Assert-True ($boundedSessionSummary -match 'Prompt:') 'Build-BoundedSessionSummary includes the initial user prompt preview'
Assert-True ($boundedSessionSummary -match 'Execution:') 'Build-BoundedSessionSummary includes execution summary context when present'

$researchWriteBlock = Test-ResearchFirstToolUse -Mode 'enforced' -ExplorationCount 0 -ToolName 'file_edit'
Assert-True $researchWriteBlock.blocked 'Test-ResearchFirstToolUse blocks writes before enough exploration in enforced mode'
Assert-True ($researchWriteBlock.reason -match 'requires at least 2 read-only exploration steps') 'Test-ResearchFirstToolUse explains the research-first block reason'

$researchReadOnly = Test-ResearchFirstToolUse -Mode 'enforced' -ExplorationCount 0 -ToolName 'grep_search'
Assert-Equal $researchReadOnly.explorationDelta 1 'Test-ResearchFirstToolUse counts read-only exploration steps'
Assert-True (-not $researchReadOnly.blocked) 'Test-ResearchFirstToolUse allows read-only exploration in enforced mode'

$clarificationSummary = Build-ClarificationSummary -FromAgent 'engineer' -TargetAgent 'architect' -Topic 'database indexing' -Exchanges @(
    @{ question = 'What index should we use?'; response = 'Use a composite index on tenant_id and created_at.'; iteration = 1; respondedBy = 'sub-agent' },
    @{ question = 'Any caveats?'; response = 'Keep write amplification in mind for high-ingest tables.'; iteration = 2; respondedBy = 'sub-agent' }
) -FinalAnswer 'Use the composite index and review ingest pressure before rollout.' -Resolved $true -EscalatedToHuman $false
Assert-True ($clarificationSummary -match 'Clarification Handoff') 'Build-ClarificationSummary emits a handoff heading'
Assert-True ($clarificationSummary -match 'From: engineer') 'Build-ClarificationSummary includes the source agent'
Assert-True ($clarificationSummary -match 'To: architect') 'Build-ClarificationSummary includes the target agent'
Assert-True ($clarificationSummary -match 'database indexing') 'Build-ClarificationSummary includes the clarification topic'
Assert-True ($clarificationSummary -match 'resolved') 'Build-ClarificationSummary includes the resolution status'
$longGuidance = 'Keep every constraint. ' * 60 + 'FINAL-MARKER'
$longClarification = Build-ClarificationSummary -FromAgent 'engineer' -TargetAgent 'architect' -Topic 'long answer' -Exchanges @(
    @{ question = 'Which constraints apply?'; response = 'See final guidance.'; iteration = 1; respondedBy = 'sub-agent' }
) -FinalAnswer $longGuidance -Resolved $true -EscalatedToHuman $false
Assert-True ($longClarification.Contains($longGuidance.Trim())) 'Build-ClarificationSummary keeps a long sub-agent answer in full'

$clarificationContract = Read-ClarificationResponseContract @"
Status: resolved
## Direct Answer
Use the composite index on tenant_id and created_at.
## Evidence And Constraints
The current query path filters by tenant first and sorts by created_at.
## Remaining Uncertainty
Review ingest amplification before enabling it on the highest-volume table.
"@
Assert-Equal $clarificationContract.status 'resolved' 'Read-ClarificationResponseContract reads the declared status'
Assert-True $clarificationContract.resolved 'Read-ClarificationResponseContract recognizes a complete resolved clarification contract'
Assert-Equal $clarificationContract.missingSections.Count 0 'Read-ClarificationResponseContract tracks no missing sections for a complete contract'

$clarificationMissingSections = Read-ClarificationResponseContract @"
Status: partial
## Direct Answer
Use the composite index.
"@
Assert-True (-not $clarificationMissingSections.resolved) 'Read-ClarificationResponseContract does not treat partial answers as resolved'
Assert-True ($clarificationMissingSections.missingSections -contains 'Evidence And Constraints') 'Read-ClarificationResponseContract reports missing evidence sections'

$consultingResearchDef = Read-AgentDef -agentName 'consulting-research' -root $script:repoRoot
Assert-True ($null -ne $consultingResearchDef) 'Read-AgentDef loads the Consulting Research definition'
Assert-True ($consultingResearchDef.constraints.Count -gt 0) 'Read-AgentDef parses multiline frontmatter constraints'
Assert-True ($consultingResearchDef.canModify -contains 'docs/coaching/**') 'Read-AgentDef parses nested can_modify boundaries'
Assert-True ($consultingResearchDef.cannotModify -contains 'src/**') 'Read-AgentDef parses nested cannot_modify boundaries'

$architectDef = Read-AgentDef -agentName 'architect' -root $script:repoRoot
Assert-True ($architectDef.agents -contains 'Frontier TPM') 'Read-AgentDef parses multiline collaborator agents from frontmatter'
$architectClarifyTargets = @(Resolve-ClarificationTargetList -agentDef $architectDef)
Assert-True ($architectClarifyTargets -contains 'product-manager') 'Resolve-ClarificationTargetList maps Architect collaborators to runtime agent IDs'
foreach ($agentFile in Get-ChildItem -LiteralPath (Join-Path $script:repoRoot '.github/agents') -Recurse -Filter '*.agent.md') {
    $agentId = $agentFile.Name -replace '\.agent\.md$', ''
    $displayName = ((Select-String -LiteralPath $agentFile.FullName -Pattern '^name:\s*(.+)$' | Select-Object -First 1).Matches.Groups[1].Value).Trim().Trim("'", '"')
    Assert-Equal (Resolve-AgentReference $displayName) $agentId "Resolve-AgentReference maps display name '$displayName' to its runtime agent ID"
}

$engineerDef = Read-AgentDef -agentName 'engineer' -root $script:repoRoot
Assert-Equal $engineerDef.constraints.Count 5 'Read-AgentDef stops constraints at the next top-level key'
Assert-Equal $engineerDef.tools.Count 10 'Read-AgentDef stops tools at the next top-level key'
Assert-Equal $engineerDef.agents.Count 9 'Read-AgentDef parses only collaborator entries as agents'
Assert-Equal $engineerDef.canModify.Count 5 'Read-AgentDef parses only can_modify boundary entries'
Assert-Equal $engineerDef.cannotModify.Count 4 'Read-AgentDef parses only cannot_modify boundary entries'
Assert-True (-not ($engineerDef.constraints -contains 'Frontier Architecture FDE')) 'Read-AgentDef does not inject collaborators as constraints'
$engineerClarifyTargets = @(Resolve-ClarificationTargetList -agentDef $engineerDef)
Assert-True ($engineerClarifyTargets -contains 'architect') 'Resolve-ClarificationTargetList keeps direct runtime agent IDs available for Engineer'
Assert-True ($engineerClarifyTargets -contains 'data-scientist') 'Resolve-ClarificationTargetList includes Data Scientist for Engineer alignment checkpoints'

$consultingResearchPrompt = Build-SystemPrompt -agentDef $consultingResearchDef -agentName 'consulting-research'
Assert-True ($consultingResearchPrompt -match '## Output Types') 'Build-SystemPrompt includes output type guidance for deliverable agents'
Assert-True ($consultingResearchPrompt -match 'docs/coaching/BRIEF-\{topic\}\.md') 'Build-SystemPrompt includes Consulting Research deliverable file targets'
Assert-True ($consultingResearchPrompt -match 'create or update the appropriate file in the workspace') 'Build-SystemPrompt explicitly instructs the agent to create required deliverable files'
foreach ($agentFile in Get-ChildItem -LiteralPath (Join-Path $script:repoRoot '.github/agents') -Recurse -Filter '*.agent.md') {
    $runtimeAgentId = $agentFile.Name -replace '\.agent\.md$', ''
    $runtimeAgentPrompt = Build-SystemPrompt -agentDef (Read-AgentDef -agentName $runtimeAgentId -root $script:repoRoot) -agentName $runtimeAgentId
    Assert-True ($runtimeAgentPrompt -match 'Pre-edit gate \(NON-SKIPPABLE\)') "Build-SystemPrompt carries the $runtimeAgentId role body into native runs"
}

$architectPrompt = Build-SystemPrompt -agentDef $architectDef -agentName 'architect'
Assert-True ($architectPrompt -match 'Use runtime agent IDs such as product-manager, architect, ux-designer, engineer, data-scientist') 'Build-SystemPrompt documents runtime agent IDs for clarification requests'
Assert-True ($architectPrompt -match 'Workflow And Skill Adherence') 'Build-SystemPrompt includes workflow and skill adherence guidance'

$consultingResearchBoundaries = Read-BoundaryRuleSet -AgentDef $consultingResearchDef
Assert-True ($consultingResearchBoundaries.canModify -contains 'docs/coaching/**') 'Read-BoundaryRuleSet honors frontmatter can_modify entries'
Assert-True (-not (Test-BoundaryAllowed -FilePath 'src/app.ts' -Rules $consultingResearchBoundaries -WorkspaceRoot $script:repoRoot)) 'Test-BoundaryAllowed blocks Consulting Research writes outside allowed paths'
Assert-True (Test-BoundaryAllowed -FilePath 'docs/coaching/BRIEF-demo.md' -Rules $consultingResearchBoundaries -WorkspaceRoot $script:repoRoot) 'Test-BoundaryAllowed permits Consulting Research writes in coaching docs'

$tmpRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("agentx-runner-" + [System.IO.Path]::GetRandomFileName())
New-Item -ItemType Directory -Path $tmpRoot -Force | Out-Null
try {
    $sessionMessages = @(
        @{ role = 'system'; content = 'system prompt' }
        @{ role = 'user'; content = 'initial request' }
    )
    $sessionMeta = @{
        sessionId = 'session-1'
        agentName = 'engineer'
        pendingHumanClarification = @{
            fromAgent = 'engineer'
            targetAgent = 'architect'
            topic = 'auth flow'
            question = 'Which auth path should we keep?'
            exchanges = @(
                @{ question = 'Which auth path should we keep?'; response = 'Need human input.'; iteration = 1; respondedBy = 'sub-agent' }
            )
        }
    }
    Save-Session -sessionId 'session-1' -messages $sessionMessages -meta $sessionMeta -root $tmpRoot
    $loadedSession = Read-Session -sessionId 'session-1' -root $tmpRoot
    Assert-True ($null -ne $loadedSession) 'Read-Session loads a saved session payload'
    Assert-Equal $loadedSession.meta.agentName 'engineer' 'Read-Session preserves session metadata'
    Assert-Equal $loadedSession.messages.Count 2 'Read-Session preserves saved messages'
} finally {
    Remove-Item $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
}

# ---------------------------------------------------------------------------
# Clarification Ledger Persistence Tests
# ---------------------------------------------------------------------------
$ledgerRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("agentx-ledger-" + [System.IO.Path]::GetRandomFileName())
New-Item -ItemType Directory -Path $ledgerRoot -Force | Out-Null
try {
    # Test 1: Save a resolved clarification record
    $ledgerId = Save-ClarificationRecord `
        -WorkspaceRoot $ledgerRoot `
        -IssueNumber 42 `
        -FromAgent 'engineer' `
        -TargetAgent 'architect' `
        -Topic 'database indexing strategy' `
        -Exchanges @(
            @{ question = 'What index should we use?'; response = 'Use a composite index.'; iteration = 1; respondedBy = 'sub-agent' }
        ) `
        -Resolved $true `
        -EscalatedToHuman $false `
        -RecordType 'clarification'
    Assert-Equal $ledgerId 'CLR-42-001' 'Save-ClarificationRecord generates sequential CLR ID'

    $ledgerFile = Join-Path $ledgerRoot '.frontier' 'state' 'clarifications' 'issue-42.json'
    Assert-True (Test-Path $ledgerFile) 'Save-ClarificationRecord creates the ledger file on disk'

    $ledgerContent = Get-Content $ledgerFile -Raw -Encoding utf8 | ConvertFrom-Json -Depth 20
    Assert-Equal $ledgerContent.issueNumber 42 'Ledger file records the correct issue number'
    Assert-Equal $ledgerContent.clarifications.Count 1 'Ledger file contains one clarification record'
    Assert-Equal $ledgerContent.clarifications[0].id 'CLR-42-001' 'Ledger record has the correct ID'
    Assert-Equal $ledgerContent.clarifications[0].from 'engineer' 'Ledger record captures the from agent'
    Assert-Equal $ledgerContent.clarifications[0].to 'architect' 'Ledger record captures the to agent'
    Assert-Equal $ledgerContent.clarifications[0].topic 'database indexing strategy' 'Ledger record captures the topic'
    Assert-Equal $ledgerContent.clarifications[0].status 'resolved' 'Ledger record status is resolved'
    Assert-True ($ledgerContent.clarifications[0].thread.Count -ge 2) 'Ledger record contains thread entries for question and answer'

    # Test 2: Append a second record to the same issue
    $ledgerId2 = Save-ClarificationRecord `
        -WorkspaceRoot $ledgerRoot `
        -IssueNumber 42 `
        -FromAgent 'engineer' `
        -TargetAgent 'data-scientist' `
        -Topic 'model evaluation threshold' `
        -Exchanges @(
            @{ question = 'What eval threshold?'; response = 'Use 0.85 F1.'; iteration = 1; respondedBy = 'sub-agent' },
            @{ question = 'Any caveats?'; response = 'Watch for class imbalance.'; iteration = 2; respondedBy = 'sub-agent' }
        ) `
        -Resolved $true `
        -EscalatedToHuman $false `
        -RecordType 'clarification'
    Assert-Equal $ledgerId2 'CLR-42-002' 'Save-ClarificationRecord increments the sequence number'

    $ledgerContent2 = Get-Content $ledgerFile -Raw -Encoding utf8 | ConvertFrom-Json -Depth 20
    Assert-Equal $ledgerContent2.clarifications.Count 2 'Ledger file appends the second record'

    # Test 3: Escalated clarification gets status=escalated
    $ledgerId3 = Save-ClarificationRecord `
        -WorkspaceRoot $ledgerRoot `
        -IssueNumber 42 `
        -FromAgent 'engineer' `
        -TargetAgent 'architect' `
        -Topic 'auth flow decision' `
        -Exchanges @(
            @{ question = 'Which auth?'; response = 'Need human input.'; iteration = 1; respondedBy = 'human' }
        ) `
        -Resolved $false `
        -EscalatedToHuman $true `
        -RecordType 'clarification'
    Assert-Equal $ledgerId3 'CLR-42-003' 'Escalated record gets the next sequential ID'
    $ledgerContent3 = Get-Content $ledgerFile -Raw -Encoding utf8 | ConvertFrom-Json -Depth 20
    Assert-Equal $ledgerContent3.clarifications[2].status 'escalated' 'Escalated clarification has status=escalated'
    $escalationEntries = @($ledgerContent3.clarifications[2].thread | Where-Object { $_.type -eq 'escalation' })
    Assert-True ($escalationEntries.Count -gt 0) 'Escalated record contains an escalation thread entry'

    # Test 4: Brainstorm record type
    $brainstormId = Save-ClarificationRecord `
        -WorkspaceRoot $ledgerRoot `
        -IssueNumber 42 `
        -FromAgent 'frontier' `
        -TargetAgent 'architect' `
        -Topic 'scaling approach brainstorm' `
        -Exchanges @(
            @{ question = 'How should we scale the ingest pipeline?'; response = 'Consider horizontal partitioning with event-driven consumers.'; iteration = 1; respondedBy = 'sub-agent' }
        ) `
        -Resolved $true `
        -EscalatedToHuman $false `
        -RecordType 'brainstorm'
    Assert-Equal $brainstormId 'CLR-42-004' 'Brainstorm record gets next sequential ID'
    $ledgerContent4 = Get-Content $ledgerFile -Raw -Encoding utf8 | ConvertFrom-Json -Depth 20
    Assert-Equal $ledgerContent4.clarifications[3].recordType 'brainstorm' 'Brainstorm record preserves the recordType field'

    # Test 5: Issue 0 (no issue context) creates a general ledger
    $generalId = Save-ClarificationRecord `
        -WorkspaceRoot $ledgerRoot `
        -IssueNumber 0 `
        -FromAgent 'engineer' `
        -TargetAgent 'architect' `
        -Topic 'general question' `
        -Exchanges @(
            @{ question = 'General question?'; response = 'General answer.'; iteration = 1; respondedBy = 'sub-agent' }
        ) `
        -Resolved $true `
        -EscalatedToHuman $false
    $generalFile = Join-Path $ledgerRoot '.frontier' 'state' 'clarifications' 'issue-0.json'
    Assert-True (Test-Path $generalFile) 'Save-ClarificationRecord creates a general ledger for issue 0'
    Assert-Equal $generalId 'CLR-0-001' 'General ledger record gets CLR-0 prefix'
} finally {
    Remove-Item $ledgerRoot -Recurse -Force -ErrorAction SilentlyContinue
}

$runnerTestRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("agentx-runner-loop-" + [System.IO.Path]::GetRandomFileName())
New-Item -ItemType Directory -Path $runnerTestRoot -Force | Out-Null
try {
    $loopStateDir = Join-Path $runnerTestRoot '.frontier\state'
    New-Item -ItemType Directory -Path $loopStateDir -Force | Out-Null
    $loopStatePath = Join-Path $loopStateDir 'loop-state.json'
    $currentLoopTimestamp = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')

    $script:runnerMessages = [System.Collections.Generic.List[object]]::new()
    $script:runnerLlmCalls = 0
    $script:selfReviewCalls = 0
    $script:selfReviewApproved = $true
    $script:lastSavedSessionMeta = $null
    $script:runnerMutationPending = $true

    function Get-GitHubToken { return 'fake-token' }
    function Initialize-ApiMode { param([string]$ghToken) $Script:ApiMode = 'models' }
    function Read-AgentDef { param([string]$agentName, [string]$root) return @{ name = $agentName; description = ''; model = ''; modelFallback = ''; body = ''; tools = @('file_write'); canModify = @('src/**'); cannotModify = @() } }
    function Get-ModelCandidateList { param([string]$preferredModel, [string]$modelFallback) return @('gpt-4o') }
    function Build-SystemPrompt { param($agentDef, [string]$agentName) return 'system prompt' }
    function Get-ToolSchemaList { return @() }
    function Save-Session {
        param($sessionId, $messages, $meta, $root)
        $script:lastSavedSessionMeta = $meta
    }
    function New-LoopDetector { return [PSCustomObject]@{} }
    function Add-LoopRecord { param($detector, $toolName, $paramsJson, $resultSnippet) }
    function Test-LoopDetection { param($detector) return @{ severity = 'none'; message = '' } }
    function Invoke-LlmChat {
        param($token, $modelId, $messages, $tools, $maxTokens)
        $latencyWatch = [System.Diagnostics.Stopwatch]::StartNew()
        while ($latencyWatch.ElapsedMilliseconds -lt 2) { }
        $script:runnerLlmCalls++
        $script:runnerMessages.Add(($messages[-1]).content) | Out-Null
        if ($script:runnerMutationPending) {
            $script:runnerMutationPending = $false
            return [PSCustomObject]@{ choices = @([PSCustomObject]@{ message = [PSCustomObject]@{
                content = ''; tool_calls = @([PSCustomObject]@{ id = 'covered-write'; function = [PSCustomObject]@{ name = 'file_write'; arguments = '{"filePath":"src/fixture.ts","content":"export const fixture = 1;"}' } })
            } }) }
        }
        return [PSCustomObject]@{
            choices = @(
                [PSCustomObject]@{
                    message = [PSCustomObject]@{
                        content = 'Candidate final answer'
                        tool_calls = @()
                    }
                }
            )
        }
    }
    function Invoke-SelfReviewLoop {
        param($AgentName, $WorkOutput, $Token, $ModelId, $WorkspaceRoot, $MaxReviewerIterations)
        $latencyWatch = [System.Diagnostics.Stopwatch]::StartNew()
        while ($latencyWatch.ElapsedMilliseconds -lt 2) { }
        $script:selfReviewCalls++
        if ($script:selfReviewApproved) {
            return @{ approved = $true; findings = @(); feedback = 'Looks good' }
        }
        return @{
            approved = $false
            findings = @(@{ impact = 'high'; category = 'correctness'; description = 'Still broken' })
            feedback = 'Address the remaining HIGH finding.'
        }
    }

    @{
        active = $true
        status = 'active'
        issueNumber = 0
        iteration = 1
        minIterations = 5
        maxIterations = 20
        completionCriteria = 'TASK_COMPLETE'
        startedAt = $currentLoopTimestamp
        lastIterationAt = $currentLoopTimestamp
        history = @(
            @{
                iteration = 1
            timestamp = $currentLoopTimestamp
                summary = 'Loop started'
                status = 'active'
                outcome = 'pending'
            }
        )
    } | ConvertTo-Json -Depth 6 | Set-Content -Path $loopStatePath -Encoding UTF8

    $result = Invoke-AgenticLoop -Agent 'engineer' -Prompt 'Implement the login fix' -MaxIterations 10 -WorkspaceRoot $runnerTestRoot -InteractionMode autonomous
    $syncedLoopState = Get-Content -Path $loopStatePath -Raw | ConvertFrom-Json

    Assert-Equal $result.exitReason 'text_response' 'Invoke-AgenticLoop exits normally after one approved internal self-review'
    Assert-Equal $script:selfReviewCalls 1 'Invoke-AgenticLoop performs one approved internal self-review by default'
    Assert-Equal $result.iterations 2 'Invoke-AgenticLoop uses a covered tool turn and one final answer'
    Assert-True ($result.finalText -match '\[SELF-REVIEW SUMMARY\] Completed 1/1 required review iterations') 'Invoke-AgenticLoop appends the single internal-review summary'
    Assert-True ($result.finalText -match '\[SELF-REVIEW SUMMARY\] Iteration 1: APPROVED') 'Invoke-AgenticLoop records the approved internal review'
    Assert-True ([int]$result.stageTimings.modelMs -gt 0) 'Invoke-AgenticLoop returns measured model latency'
    Assert-True ([int]$result.stageTimings.selfReviewMs -gt 0) 'Invoke-AgenticLoop returns measured self-review latency'
    Assert-True ([int]$result.stageTimings.compactionMs -ge 0) 'Invoke-AgenticLoop returns cumulative compaction latency'
    Assert-True ([double]$result.stageTimings.providerReadinessMs -ge 0 -and [double]$result.stageTimings.toolMs -gt 0 -and [double]$result.stageTimings.retrievalMs -ge 0) 'Invoke-AgenticLoop returns readiness, tool and retrieval phase timings'
    Assert-Equal $syncedLoopState.status 'active' 'Invoke-AgenticLoop leaves the loop active for independent review after a successful run'
    Assert-True ([bool]$syncedLoopState.active) 'Invoke-AgenticLoop preserves the active loop flag until independent review'
    Assert-Equal ([int]$syncedLoopState.iteration) 1 'Invoke-AgenticLoop preserves the external loop minimum for independent review'
    $minimumReminderSeen = @($script:runnerMessages | Where-Object {
        $_ -match '^\[Self-Review MINIMUM NOT YET MET'
    }).Count -gt 0
    Assert-True (-not $minimumReminderSeen) 'Invoke-AgenticLoop does not inject duplicate-review reminders after approval'
    Assert-True ($null -ne $script:lastSavedSessionMeta.sessionSummary) 'Invoke-AgenticLoop saves a bounded session summary in session metadata'
    Assert-True ([string]$script:lastSavedSessionMeta.sessionSummary).Length -le 1600 'Invoke-AgenticLoop bounds the saved session summary length'

    @{
        active = $true
        status = 'active'
        issueNumber = 0
        prompt = 'Fix bug in login redirect handling'
        taskClass = 'standard'
        iteration = 1
        minIterations = 3
        maxIterations = 20
        completionCriteria = 'TASK_COMPLETE'
        startedAt = $currentLoopTimestamp
        lastIterationAt = $currentLoopTimestamp
        history = @(
            @{
                iteration = 1
                timestamp = $currentLoopTimestamp
                summary = 'Loop started'
                status = 'active'
                outcome = 'pending'
            }
        )
    } | ConvertTo-Json -Depth 6 | Set-Content -Path $loopStatePath -Encoding UTF8

    $script:runnerMessages.Clear()
    $script:selfReviewCalls = 0
    $script:runnerMutationPending = $true
    $bugResult = Invoke-AgenticLoop -Agent 'engineer' -Prompt 'Fix bug in login redirect handling' -MaxIterations 10 -WorkspaceRoot $runnerTestRoot -InteractionMode autonomous
    $bugLoopState = Get-Content -Path $loopStatePath -Raw | ConvertFrom-Json

    Assert-Equal $bugResult.exitReason 'text_response' 'Invoke-AgenticLoop still completes successfully for standard bug work'
    Assert-Equal $script:selfReviewCalls 1 'Invoke-AgenticLoop does not copy the external loop minimum into internal self-review'
    Assert-Equal $bugResult.iterations 2 'Invoke-AgenticLoop finishes covered work after a tool turn and one approved internal review'
    Assert-True ($bugResult.finalText -match '\[SELF-REVIEW SUMMARY\] Completed 1/1 required review iterations') 'Invoke-AgenticLoop records the single internal review for bug work'
    Assert-Equal ([int]$bugLoopState.iteration) 1 'Invoke-AgenticLoop leaves remaining external iterations to the quality loop'

    @{
        active = $true
        status = 'active'
        issueNumber = 0
        iteration = 1
        minIterations = 5
        maxIterations = 20
        completionCriteria = 'TASK_COMPLETE'
        startedAt = $currentLoopTimestamp
        lastIterationAt = $currentLoopTimestamp
        history = @(
            @{
                iteration = 1
            timestamp = $currentLoopTimestamp
                summary = 'Loop started'
                status = 'active'
                outcome = 'pending'
            }
        )
    } | ConvertTo-Json -Depth 6 | Set-Content -Path $loopStatePath -Encoding UTF8

    $script:runnerMessages.Clear()
    $script:selfReviewCalls = 0
    $skipResult = Invoke-AgenticLoop -Agent 'engineer' -Prompt 'Answer the clarification request' -MaxIterations 10 -WorkspaceRoot $runnerTestRoot -SkipLoopStateSync -InteractionMode autonomous
    $unsyncedLoopState = Get-Content -Path $loopStatePath -Raw | ConvertFrom-Json

    Assert-Equal $skipResult.exitReason 'text_response' 'Invoke-AgenticLoop still completes successfully when loop-state sync is skipped'
    Assert-Equal $unsyncedLoopState.status 'active' 'Invoke-AgenticLoop leaves the parent loop active when SkipLoopStateSync is used'
    Assert-True $unsyncedLoopState.active 'Invoke-AgenticLoop preserves the active loop flag when SkipLoopStateSync is used'
    Assert-Equal ([int]$unsyncedLoopState.iteration) 1 'Invoke-AgenticLoop does not mutate loop iterations when SkipLoopStateSync is used'
    Assert-Equal $script:selfReviewCalls 0 'Read-only clarification turn does not start self-review'

    '{"harness":{"selfReview":{"minIterations":2,"maxIterations":4,"stallThreshold":2,"enableCategoryVerdicts":false,"enableCalibrationExamples":false,"enableStallDetection":false}}}' | Set-Content -Path (Join-Path $runnerTestRoot '.frontier\config.json') -Encoding UTF8
    $script:runnerMessages.Clear()
    $script:selfReviewCalls = 0
    $script:runnerMutationPending = $true
    $configuredResult = Invoke-AgenticLoop -Agent 'engineer' -Prompt 'Implement the login fix' -MaxIterations 10 -WorkspaceRoot $runnerTestRoot -InteractionMode autonomous

    Assert-Equal $configuredResult.exitReason 'text_response' 'Invoke-AgenticLoop still completes successfully with self-review config overrides'
    Assert-Equal $script:selfReviewCalls 2 'Invoke-AgenticLoop honors an explicit higher internal-review minimum'
    Assert-Equal $configuredResult.iterations 3 'Invoke-AgenticLoop stops after the covered tool turn and configured internal-review minimum'
    Remove-Item -LiteralPath (Join-Path $runnerTestRoot '.frontier\config.json') -Force

    @{
        active = $true
        status = 'active'
        issueNumber = 0
        iteration = 0
        minIterations = 5
        maxIterations = 20
        completionCriteria = 'TASK_COMPLETE'
        startedAt = $currentLoopTimestamp
        lastIterationAt = $currentLoopTimestamp
        history = @()
    } | ConvertTo-Json -Depth 6 | Set-Content -Path $loopStatePath -Encoding UTF8
    $script:runnerMessages.Clear()
    $script:selfReviewCalls = 0
    $script:selfReviewApproved = $false
    $script:runnerMutationPending = $true
    $failedReviewResult = Invoke-AgenticLoop -Agent 'engineer' -Prompt 'Implement a still-broken change' -MaxIterations 10 -WorkspaceRoot $runnerTestRoot -InteractionMode autonomous
    $failedReviewState = Get-Content -Path $loopStatePath -Raw | ConvertFrom-Json

    Assert-Equal $failedReviewResult.exitReason 'self_review_failed' 'self-review exhaustion exits as failure rather than text_response'
    Assert-Equal $script:selfReviewCalls 3 'self-review exhaustion uses the bounded default retry budget'
    Assert-True ([bool]$failedReviewState.active) 'failed self-review leaves the quality loop active'
    Assert-Equal ([string]$failedReviewState.status) 'active' 'failed self-review does not mark durable state complete'
    Assert-Equal ([int]$failedReviewState.iteration) 1 'internal self-review retries count as one durable work cycle'
    Assert-True ($failedReviewResult.finalText -match 'without approval') 'self-review exhaustion reports the unresolved approval blocker'
    Assert-True ([double]$failedReviewResult.stageTimings.modelMs -ge 8) 'model telemetry accumulates across four retry-path turns'
    Assert-True ([double]$failedReviewResult.stageTimings.selfReviewMs -ge 6) 'self-review telemetry accumulates across three failed reviews'
    $script:selfReviewApproved = $true
} finally {
    Remove-Item Function:Get-GitHubToken -ErrorAction SilentlyContinue
    Remove-Item Function:Initialize-ApiMode -ErrorAction SilentlyContinue
    Remove-Item Function:Read-AgentDef -ErrorAction SilentlyContinue
    Remove-Item Function:Get-ModelCandidateList -ErrorAction SilentlyContinue
    Remove-Item Function:Build-SystemPrompt -ErrorAction SilentlyContinue
    Remove-Item Function:Get-ToolSchemaList -ErrorAction SilentlyContinue
    Remove-Item Function:Save-Session -ErrorAction SilentlyContinue
    Remove-Item Function:New-LoopDetector -ErrorAction SilentlyContinue
    Remove-Item Function:Add-LoopRecord -ErrorAction SilentlyContinue
    Remove-Item Function:Test-LoopDetection -ErrorAction SilentlyContinue
    Remove-Item Function:Invoke-LlmChat -ErrorAction SilentlyContinue
    Remove-Item Function:Invoke-SelfReviewLoop -ErrorAction SilentlyContinue
    Remove-Item $runnerTestRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
Write-Host ' Workspace path sandbox' -ForegroundColor White

$sandboxRoot = Join-Path ([IO.Path]::GetTempPath()) ("agentx-sandbox-{0}" -f [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path (Join-Path $sandboxRoot 'src') -Force | Out-Null
# The 8.3 alias checks need the real directories to exist, because an alias only
# resolves when its target does.
New-Item -ItemType Directory -Path (Join-Path $sandboxRoot '.git\hooks') -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $sandboxRoot '.frontier\state') -Force | Out-Null
try {
    Assert-True (Test-SandboxPath -Path 'src/app.ts' -WorkspaceRoot $sandboxRoot).allowed 'workspace-relative path is allowed'
    Assert-True (Test-SandboxPath -Path 'src/secretRedactor.ts' -WorkspaceRoot $sandboxRoot).allowed 'source file naming a secret is not blocked'

    $traversal = Test-SandboxPath -Path '../outside.txt' -WorkspaceRoot $sandboxRoot
    Assert-True (-not $traversal.allowed) 'parent traversal is blocked'
    Assert-Equal $traversal.reason 'Path traversal attempt detected' 'traversal reports the traversal reason'

    $nested = Test-SandboxPath -Path 'src/../../outside.txt' -WorkspaceRoot $sandboxRoot
    Assert-True (-not $nested.allowed) 'embedded traversal is blocked'

    $absolute = Test-SandboxPath -Path ([IO.Path]::GetTempPath()) -WorkspaceRoot $sandboxRoot
    Assert-True (-not $absolute.allowed) 'absolute path outside the workspace is blocked'
    Assert-Equal $absolute.reason 'Path is outside workspace root' 'outside path reports the containment reason'

    Assert-True (-not (Test-SandboxPath -Path '.env' -WorkspaceRoot $sandboxRoot).allowed) 'dotenv file is blocked'
    Assert-True (-not (Test-SandboxPath -Path '.env.production' -WorkspaceRoot $sandboxRoot).allowed) 'dotenv variant is blocked'
    Assert-True (-not (Test-SandboxPath -Path 'certs/server.pem' -WorkspaceRoot $sandboxRoot).allowed) 'pem certificate is blocked'
    Assert-True (-not (Test-SandboxPath -Path 'certs/server.KEY' -WorkspaceRoot $sandboxRoot).allowed) 'private key is blocked case-insensitively'
    Assert-True (-not (Test-SandboxPath -Path '.ssh/id_rsa' -WorkspaceRoot $sandboxRoot).allowed) 'ssh directory is blocked'
    Assert-True (-not (Test-SandboxPath -Path '.aws/credentials' -WorkspaceRoot $sandboxRoot).allowed) 'aws directory is blocked'
    Assert-True (-not (Test-SandboxPath -Path '.config/gh/hosts.yml' -WorkspaceRoot $sandboxRoot).allowed) 'gh config directory is blocked'
    Assert-True (-not (Test-SandboxPath -Path '' -WorkspaceRoot $sandboxRoot).allowed) 'empty path is rejected'

    $readBlocked = Invoke-Tool 'file_read' @{ filePath = '../escape.txt' } $sandboxRoot
    Assert-True $readBlocked.error 'file_read rejects a traversal path'
    Assert-True ($readBlocked.text -like '*PATH BLOCKED*') 'file_read reports the sandbox block'

    $writeBlocked = Invoke-Tool 'file_write' @{ filePath = '../escape.txt'; content = 'nope' } $sandboxRoot
    Assert-True $writeBlocked.error 'file_write rejects a traversal path'
    Assert-True (-not (Test-Path (Join-Path (Split-Path $sandboxRoot -Parent) 'escape.txt'))) 'blocked file_write creates nothing outside the workspace'

    $nestedWorkspace = Join-Path $sandboxRoot 'scripts/consumer'
    [IO.Directory]::CreateDirectory($nestedWorkspace) | Out-Null
    $caseWriter = @{ body = ''; tools = @('file_write'); canModify = @('tests/**'); cannotModify = @() }
    $exemptCaseWrite = Invoke-Tool 'file_write' @{ filePath = 'tests/integration/test_api.py'; content = 'assert True' } $nestedWorkspace 'engineer' $caseWriter
    Assert-True (-not $exemptCaseWrite.error) 'Dedicated integration case remains exempt beneath a scripts-named workspace parent'
    $sharedHelperWrite = Invoke-Tool 'file_write' @{ filePath = 'tests/integration/helper.py'; content = 'def helper(): pass' } $nestedWorkspace 'engineer' $caseWriter
    Assert-True ($sharedHelperWrite.error -and $sharedHelperWrite.text -like '*LOOP BLOCKED*') 'Shared integration helper still requires a loop beneath a scripts-named workspace parent'

    $editBlocked = Invoke-Tool 'file_edit' @{ filePath = '.env'; oldString = 'a'; newString = 'b' } $sandboxRoot
    Assert-True $editBlocked.error 'file_edit rejects a sensitive file'

    $listBlocked = Invoke-Tool 'list_dir' @{ dirPath = '../' } $sandboxRoot
    Assert-True $listBlocked.error 'list_dir rejects a traversal path'

    # Wildcards would glob past the validated string onto other files.
    Assert-True (-not (Test-SandboxPath -Path '.en?' -WorkspaceRoot $sandboxRoot).allowed) 'single-character wildcard is blocked'
    Assert-True (-not (Test-SandboxPath -Path '.[e]nv' -WorkspaceRoot $sandboxRoot).allowed) 'character-class wildcard is blocked'
    Assert-True (-not (Test-SandboxPath -Path '*' -WorkspaceRoot $sandboxRoot).allowed) 'star wildcard is blocked'
    Assert-True (-not (Test-SandboxPath -Path '.env::$DATA' -WorkspaceRoot $sandboxRoot).allowed) 'alternate data stream syntax is blocked'
    Assert-True (-not (Test-SandboxPath -Path 'src/app.ts' -WorkspaceRoot '').allowed) 'missing workspace root is rejected rather than throwing'
    Assert-True (-not (Test-SandboxPath -Path '.netrc' -WorkspaceRoot $sandboxRoot).allowed) 'netrc credential file is blocked'
    Assert-True (-not (Test-SandboxPath -Path 'keys/service.p8' -WorkspaceRoot $sandboxRoot).allowed) 'p8 private key is blocked'

    # Single-stream ADS syntax hides content behind an otherwise allowed leaf.
    Assert-True (-not (Test-SandboxPath -Path 'notes.txt:hidden' -WorkspaceRoot $sandboxRoot).allowed) 'single-colon alternate data stream is blocked'
    Assert-True (Test-SandboxPath -Path (Join-Path $sandboxRoot 'src/app.ts') -WorkspaceRoot $sandboxRoot).allowed 'a drive-letter colon is not mistaken for a stream'

    # The enforcement surfaces themselves must be out of reach.
    Assert-True (-not (Test-SandboxPath -Path '.git/hooks/pre-commit' -WorkspaceRoot $sandboxRoot).allowed) 'git hooks directory is blocked'
    Assert-True (-not (Test-SandboxPath -Path '.git/config' -WorkspaceRoot $sandboxRoot).allowed) 'git config is blocked'
    Assert-True (-not (Test-SandboxPath -Path '.frontier/state/loop-state.json' -WorkspaceRoot $sandboxRoot).allowed) 'gate-bearing loop state is blocked'
    $runnerModulePaths = @(Get-ChildItem -LiteralPath (Join-Path $script:repoRoot '.frontier/runtime/runner') -Filter '*.ps1' -File | ForEach-Object { '.frontier/runtime/runner/' + $_.Name })
    foreach ($protectedPath in @('.frontier/state/tests-baseline.json', '.frontier/runtime/frontier.ps1', '.frontier/runtime/frontier.sh', '.frontier/runtime/agentic-runner.ps1',
        '.frontier/runtime/hydrafusion/engine.ps1', '.frontier/runtime/hydrafusion/policy.ps1', '.frontier/runtime/hydrafusion/protocol.ps1', '.frontier/runtime/hydrafusion/workspace.ps1') + $runnerModulePaths) {
        Assert-True (-not (Test-SandboxPath -Path $protectedPath -WorkspaceRoot $sandboxRoot).allowed) "$protectedPath is protected"
        $protectedWrite = Invoke-Tool 'file_write' @{ filePath = $protectedPath; content = 'tampered' } $sandboxRoot
        Assert-True $protectedWrite.error "file_write rejects $protectedPath"
    }
    # The gate implementations are protected by the same rationale as the state.
    Assert-True (-not (Test-SandboxPath -Path '.frontier/runtime/frontier-cli.ps1' -WorkspaceRoot $sandboxRoot).allowed) 'the CLI that implements the gate is blocked'
    Assert-True (-not (Test-SandboxPath -Path '.frontier/runtime/cli/loop-iterate.ps1' -WorkspaceRoot $sandboxRoot).allowed) 'the CLI command modules that implement the gate are blocked'
    Assert-True (-not (Test-SandboxPath -Path '.github/hooks/pre-commit' -WorkspaceRoot $sandboxRoot).allowed) 'the installed hook source is blocked'
    Assert-True (Test-SandboxPath -Path '.github/workflows/ci.yml' -WorkspaceRoot $sandboxRoot).allowed 'the .github directory is not confused with .git'
    Assert-True (Test-SandboxPath -Path '.frontier/runtime/plugins/readme.md' -WorkspaceRoot $sandboxRoot).allowed 'only gate-bearing paths under .frontier/runtime are blocked'

    # 8.3 aliases reach a blocked location under a different spelling. They only
    # exist on volumes with short-name generation enabled, so the check is skipped
    # where the alias does not resolve.
    if (Test-Path -LiteralPath (Join-Path $sandboxRoot 'GIT~1')) {
        Assert-True (-not (Test-SandboxPath -Path 'GIT~1/hooks/pre-commit' -WorkspaceRoot $sandboxRoot).allowed) 'short-name alias for .git is blocked'
        $shortNameWrite = Invoke-Tool 'file_write' @{ filePath = 'GIT~1/hooks/pre-commit'; content = 'exit 0' } $sandboxRoot
        Assert-True $shortNameWrite.error 'file_write rejects a short-name alias path'
    } else {
        Assert-True $true 'short-name alias tests skipped (8.3 generation disabled on this volume)'
        Assert-True $true 'short-name alias write test skipped (8.3 generation disabled on this volume)'
    }
    if (Test-Path -LiteralPath (Join-Path $sandboxRoot 'FRONTI~1')) {
        Assert-True (-not (Test-SandboxPath -Path 'FRONTI~1/state/loop-state.json' -WorkspaceRoot $sandboxRoot).allowed) 'short-name alias for .frontier is blocked'
    } else {
        Assert-True $true 'frontier short-name alias test skipped (8.3 generation disabled on this volume)'
    }

    # The alias rule keys on whether the component really exists under that name,
    # so ordinary files containing a tilde stay reachable.
    Set-Content -LiteralPath (Join-Path $sandboxRoot 'notes~1.md') -Value 'tilde file' -Encoding utf8
    Assert-True (Test-SandboxPath -Path 'notes~1.md' -WorkspaceRoot $sandboxRoot).allowed 'a real file containing a tilde is not mistaken for an 8.3 alias'
    $tildeRead = Invoke-Tool 'file_read' @{ filePath = 'notes~1.md' } $sandboxRoot
    Assert-True (-not $tildeRead.error) "file_read can still read a real tilde-named file (text: $($tildeRead.text))"

    $hardlinkAlias = Join-Path $sandboxRoot 'loop-state-alias.json'
    foreach ($excluded in @('node_modules/pkg', '.git/objects', 'out', 'dist')) {
        New-Item -ItemType Directory -Path (Join-Path $sandboxRoot $excluded) -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $sandboxRoot "$excluded/hidden.txt") -Value 'needle-excluded' -Encoding utf8
    }
    New-Item -ItemType Directory -Path (Join-Path $sandboxRoot 'src/nested') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $sandboxRoot 'src/nested/a.txt') -Value @('needle-one', 'needle-two', 'needle-three') -Encoding utf8
    $prunedSearch = Invoke-Tool 'grep_search' @{ pattern = 'needle'; includePattern = '*.txt'; maxResults = 2 } $sandboxRoot
    Assert-True ($prunedSearch.text -notmatch 'excluded') 'grep_search prunes excluded directories before descent'
    Assert-Equal @($prunedSearch.text -split "`n").Count 2 'grep_search stops at the result limit'
    $invalidPattern = Invoke-Tool 'grep_search' @{ pattern = '('; includePattern = '*.txt' } $sandboxRoot
    Assert-True ($invalidPattern.error -and $invalidPattern.text -match 'Invalid search pattern') 'grep_search reports an invalid regex instead of no matches'
    $mixedCase = Invoke-Tool 'grep_search' @{ pattern = 'NEEDLE-ONE'; includePattern = '*.txt' } $sandboxRoot
    Assert-True ($mixedCase.text -match 'a\.txt:1:') 'grep_search keeps case-insensitive matching'
    $hardlinkCreated = $false
    try {
        Set-Content -LiteralPath (Join-Path $sandboxRoot '.frontier\state\loop-state.json') -Value '{"protected":true}' -Encoding utf8
        New-Item -ItemType HardLink -Path $hardlinkAlias -Target (Join-Path $sandboxRoot '.frontier\state\loop-state.json') -ErrorAction Stop | Out-Null
        $hardlinkCreated = $true
    } catch { $hardlinkCreated = $false }
    if ($hardlinkCreated) {
        $hardlinkRead = Invoke-Tool 'file_read' @{ filePath = 'loop-state-alias.json' } $sandboxRoot
        $hardlinkWrite = Invoke-Tool 'file_write' @{ filePath = 'loop-state-alias.json'; content = '{"protected":false}' } $sandboxRoot
        $hardlinkGrep = Invoke-Tool 'grep_search' @{ pattern = 'protected'; includePattern = '*.json'; maxResults = 20 } $sandboxRoot
        Assert-True $hardlinkRead.error 'file_read rejects a hardlink alias to protected state'
        Assert-True $hardlinkWrite.error 'file_write rejects a hardlink alias to protected state'
        Assert-True ($hardlinkGrep.text -notmatch 'loop-state-alias\.json') 'grep_search excludes hardlink aliases'
        Assert-True ((Get-Content -LiteralPath (Join-Path $sandboxRoot '.frontier\state\loop-state.json') -Raw) -match 'true') 'blocked hardlink write preserves protected content'
    } else {
        Assert-True $true 'hardlink alias tests skipped (hardlink creation not permitted)'
        Assert-True $true 'hardlink write test skipped (hardlink creation not permitted)'
        Assert-True $true 'hardlink grep test skipped (hardlink creation not permitted)'
        Assert-True $true 'hardlink preservation test skipped (hardlink creation not permitted)'
    }

    # Widened credential deny-list.
    Assert-True (-not (Test-SandboxPath -Path '.envrc' -WorkspaceRoot $sandboxRoot).allowed) 'envrc is blocked'
    Assert-True (-not (Test-SandboxPath -Path '.pgpass' -WorkspaceRoot $sandboxRoot).allowed) 'pgpass is blocked'
    Assert-True (-not (Test-SandboxPath -Path 'deploy/kubeconfig' -WorkspaceRoot $sandboxRoot).allowed) 'kubeconfig is blocked outside the .kube directory'
    Assert-True (-not (Test-SandboxPath -Path 'keys/putty.ppk' -WorkspaceRoot $sandboxRoot).allowed) 'ppk private key is blocked'
    Assert-True (-not (Test-SandboxPath -Path '.gitconfig' -WorkspaceRoot $sandboxRoot).allowed) 'gitconfig is blocked'

    $stateWrite = Invoke-Tool 'file_write' @{ filePath = '.frontier/state/loop-state.json'; content = '{"reviewGate":null}' } $sandboxRoot
    Assert-True $stateWrite.error 'file_write cannot rewrite the gate-bearing loop state'
    $hookWrite = Invoke-Tool 'file_write' @{ filePath = '.git/hooks/pre-commit'; content = 'exit 0' } $sandboxRoot
    Assert-True $hookWrite.error 'file_write cannot replace the pre-commit hook'
    $terminalWrite = Invoke-Tool 'terminal_exec' @{ command = "Set-Content -LiteralPath '.frontier/state/loop-state.json' -Value '{}'" } $sandboxRoot 'engineer'
    Assert-True $terminalWrite.error 'terminal_exec is fail-closed for autonomous agents'
    Assert-True ($terminalWrite.text -match 'Autonomous terminal execution is disabled') 'terminal_exec explains the external-sandbox requirement'

    Set-Content -LiteralPath (Join-Path $sandboxRoot 'realfile.txt') -Value 'real' -Encoding utf8
    $globWrite = Invoke-Tool 'file_write' @{ filePath = '*'; content = 'clobbered' } $sandboxRoot
    Assert-True $globWrite.error 'file_write rejects a bare wildcard path'
    Assert-Equal (Get-Content -LiteralPath (Join-Path $sandboxRoot 'realfile.txt') -Raw).Trim() 'real' 'wildcard write did not clobber existing files'

    # Symlink escape: skipped where the platform denies link creation.
    $linkOutside = Join-Path ([IO.Path]::GetTempPath()) ("agentx-sandbox-outside-{0}" -f [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $linkOutside -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $linkOutside 'loot.txt') -Value 'loot' -Encoding utf8
    $linkPath = Join-Path $sandboxRoot 'escape-link'
    $linkCreated = $false
    try {
        New-Item -ItemType SymbolicLink -Path $linkPath -Target $linkOutside -ErrorAction Stop | Out-Null
        $linkCreated = $true
    } catch { $linkCreated = $false }
    if ($linkCreated) {
        $linkGuard = Test-SandboxPath -Path 'escape-link' -WorkspaceRoot $sandboxRoot
        Assert-True (-not $linkGuard.allowed) 'symlink pointing outside the workspace is blocked'
        # An intermediate link carries an allowed-looking relative path outside
        # the root, so every component must be followed, not just the leaf.
        $viaLink = Test-SandboxPath -Path 'escape-link/loot.txt' -WorkspaceRoot $sandboxRoot
        Assert-True (-not $viaLink.allowed) 'a path traversing an escaping link is blocked'
        $viaLinkNew = Test-SandboxPath -Path 'escape-link/newfile.txt' -WorkspaceRoot $sandboxRoot
        Assert-True (-not $viaLinkNew.allowed) 'writing a new file through an escaping link is blocked'
        $readThroughLink = Invoke-Tool 'file_read' @{ filePath = 'escape-link/loot.txt' } $sandboxRoot
        Assert-True $readThroughLink.error 'file_read cannot read through an escaping link'

        $fileLinkPath = Join-Path $sandboxRoot 'escape-file.txt'
        $fileLinkCreated = $false
        try {
            New-Item -ItemType SymbolicLink -Path $fileLinkPath -Target (Join-Path $linkOutside 'loot.txt') -ErrorAction Stop | Out-Null
            $fileLinkCreated = $true
        } catch { $fileLinkCreated = $false }
        if ($fileLinkCreated) {
            $grepThroughLink = Invoke-Tool 'grep_search' @{ pattern = 'loot'; includePattern = '*.txt'; maxResults = 20 } $sandboxRoot
            Assert-True ($grepThroughLink.text -notmatch 'escape-file\.txt') 'grep_search excludes file symlinks that escape the workspace'
        } else {
            Assert-True $true 'grep file-symlink test skipped (file symlink creation not permitted)'
        }
    } else {
        Assert-True $true 'symlink escape test skipped (link creation not permitted on this host)'
    }
    Remove-Item $linkOutside -Recurse -Force -ErrorAction SilentlyContinue
} finally {
    Remove-Item $sandboxRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
Write-Host ' Runner self-review record' -ForegroundColor White
$selfReviewRoot = Join-Path ([IO.Path]::GetTempPath()) ("agentx-runner-selfreview-{0}" -f [guid]::NewGuid().ToString('N'))
try {
    New-Item -ItemType Directory -Path (Join-Path $selfReviewRoot '.frontier\state') -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $selfReviewRoot '.frontier\runtime') -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $script:repoRoot '.frontier\runtime\frontier.ps1') -Destination (Join-Path $selfReviewRoot '.frontier\runtime\frontier.ps1') -Force
    $nowStamp = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
    $srBaselinePath = Join-Path $selfReviewRoot '.frontier\state\code-quality-baseline.json'
    [IO.File]::WriteAllText($srBaselinePath, '{"version":1,"capturedAt":"' + $nowStamp + '","tracking":"workspace","files":[]}', [Text.UTF8Encoding]::new($false))
    $srBaselineSha = (Get-FileHash -LiteralPath $srBaselinePath -Algorithm SHA256).Hash
    ([ordered]@{
        active          = $true
        status          = 'active'
        prompt          = 'Self review fixture'
        completionCriteria = 'TASK_COMPLETE'
        codeQualityBaselineSha256 = $srBaselineSha
        iteration       = 5
        maxIterations   = 5
        minIterations   = 5
        reviewGate      = 'structured'
        startedAt       = $nowStamp
        lastIterationAt = $nowStamp
        history         = @()
    } | ConvertTo-Json -Depth 10) |
        Set-Content -LiteralPath (Join-Path $selfReviewRoot '.frontier\state\loop-state.json') -Encoding utf8

    Sync-AgenticLoopState -WorkspaceRoot $selfReviewRoot -IssueNumber 0 -Iterations 5 -ExitReason 'text_response' `
        -FinalText 'Autonomous run finished' -SelfReview ([PSCustomObject]@{ approved = $true; high = 0; medium = 0; low = 0 })

    $syncedState = Get-Content -LiteralPath (Join-Path $selfReviewRoot '.frontier\state\loop-state.json') -Raw | ConvertFrom-Json
    $lastEntry = @($syncedState.history)[-1]
    Assert-True ($null -ne $lastEntry) 'runner appends a history entry when its work completes'
    Assert-True ([bool]$syncedState.active) 'runner keeps the loop active for independent review'
    Assert-Equal ([string]$syncedState.status) 'active' 'runner does not claim loop completion before independent review'
    Assert-Equal ([int]$syncedState.maxIterations) 6 'runner reserves a final independent-review slot at the configured maximum'
    # A self-review is evidence, not an approval. Writing it as a 'review' record
    # would either mint the verdict the gate demands from an independent reviewer,
    # or trap the loop behind a verdict no command can clear.
    Assert-True ($lastEntry.PSObject.Properties.Name -contains 'selfReview') 'runner records its self-review under selfReview'
    Assert-True ($lastEntry.PSObject.Properties.Name -notcontains 'review') 'runner does not write a structured review record'
    Assert-True ($lastEntry.selfReview.PSObject.Properties.Name -notcontains 'verdict') 'runner self-review carries no verdict'
    Assert-Equal ([string]$lastEntry.selfReview.reviewer) 'agentic-runner-self-review' 'runner self-review is attributed to the runner'

    $evidencePath = Join-Path $selfReviewRoot 'independent-review.txt'
    Start-Sleep -Milliseconds 50
    Set-Content -LiteralPath $evidencePath -Value 'Independent review approved with zero blocking findings.' -Encoding utf8
    $startInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = (Get-Command pwsh -ErrorAction Stop).Source
    $startInfo.WorkingDirectory = $selfReviewRoot
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $startInfo.UseShellExecute = $false
    $startInfo.Environment['FRONTIER_WORKSPACE_ROOT'] = $selfReviewRoot
    foreach ($argument in @('-NoProfile', '-File', (Join-Path $script:repoRoot '.frontier\runtime\frontier-cli.ps1'), 'loop', 'iterate', '-s', 'Independent review approved', '-e', $evidencePath, '--verdict', 'approved', '--reviewer', 'runner-test-reviewer', '--high', '0', '--medium', '0', '--low', '0')) {
        $startInfo.ArgumentList.Add($argument)
    }
    $process = [System.Diagnostics.Process]::Start($startInfo)
    [void]$process.StandardOutput.ReadToEnd()
    [void]$process.StandardError.ReadToEnd()
    $process.WaitForExit()
    Assert-Equal $process.ExitCode 0 'independent verdict can be appended after autonomous work completes'
    $reviewedState = Get-Content -LiteralPath (Join-Path $selfReviewRoot '.frontier\state\loop-state.json') -Raw | ConvertFrom-Json
    $reviewEntry = @($reviewedState.history)[-1]
    Assert-Equal ([string]$reviewEntry.review.verdict) 'approved' 'appended verdict is stored as the final structured review'
} finally {
    Remove-Item $selfReviewRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
Write-Host ' Runner quality-iteration floor' -ForegroundColor White
$minimumReviewState = [PSCustomObject]@{
    active = $true
    status = 'active'
    prompt = 'Implement secure iteration floor'
    completionCriteria = 'TASK_COMPLETE'
    taskClass = 'complex-delivery'
    iteration = 0
    minIterations = 5
    maxIterations = 20
}
Assert-Equal (Get-RunnerSelfReviewMinIteration -AgentName 'engineer' -Prompt 'test' -LoopState $minimumReviewState -MaxReviewerIterations 1) 1 'internal self-review stays independent from the external loop minimum'
Assert-Equal (Get-EffectiveLoopMinIterationCount $minimumReviewState) 5 'runner keeps a stored higher loop minimum'
Assert-Equal (Get-EffectiveLoopMinIterationCount ([PSCustomObject]@{ prompt = 'Implement password reset'; taskClass = 'high-risk' })) 1 'runner uses the single feature-level minimum when none is stored'

$minimumSyncRoot = Join-Path ([IO.Path]::GetTempPath()) ("agentx-runner-minimum-{0}" -f [guid]::NewGuid().ToString('N'))
try {
    New-Item -ItemType Directory -Path (Join-Path $minimumSyncRoot '.frontier\state') -Force | Out-Null
    $minimumReviewState | Add-Member -NotePropertyName startedAt -NotePropertyValue ((Get-Date).ToUniversalTime().ToString('o')) -Force
    $minimumReviewState | Add-Member -NotePropertyName lastIterationAt -NotePropertyValue ((Get-Date).ToUniversalTime().ToString('o')) -Force
    $minimumReviewState | Add-Member -NotePropertyName history -NotePropertyValue @() -Force
    $minimumReviewState | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $minimumSyncRoot '.frontier\state\loop-state.json') -Encoding utf8

    Sync-AgenticLoopState -WorkspaceRoot $minimumSyncRoot -IssueNumber 0 -Iterations 1 -ExitReason 'text_response' `
        -FinalText 'Premature final response' -SelfReview ([PSCustomObject]@{ approved = $true; high = 0; medium = 0; low = 0 })

    $minimumSynced = Get-Content -LiteralPath (Join-Path $minimumSyncRoot '.frontier\state\loop-state.json') -Raw | ConvertFrom-Json
    Assert-Equal ([int]$minimumSynced.iteration) 1 'state synchronization preserves the actual quality-iteration count'
    Assert-True ([bool]$minimumSynced.active) 'state remains active when actual passes are below the minimum'
    Assert-Equal ([string]$minimumSynced.status) 'active' 'premature runner response does not mark the loop complete'
} finally {
    Remove-Item $minimumSyncRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
Write-Host ' Responses API transport'
. (Join-Path $script:repoRoot '.frontier/runtime/agentic-runner.ps1')
$Script:ActiveProvider = [PSCustomObject]@{ id = 'copilot' }
$responseFixture = [PSCustomObject]@{
    status='completed'; model='gpt-5.6-sol'; error=$null
    output=@(
        [PSCustomObject]@{ type='reasoning'; id='rs_fixture'; summary=@(); encrypted_content='opaque-fixture' },
        [PSCustomObject]@{ type='message'; id='msg_fixture'; role='assistant'; phase='commentary'; content=@([PSCustomObject]@{type='output_text';text='Inspecting files'}) },
        [PSCustomObject]@{ type='function_call'; call_id='call_fixture'; name='list_dir'; arguments='{"dirPath":"."}' }
    )
    usage=[PSCustomObject]@{input_tokens=10;output_tokens=20;total_tokens=30}
}
$translated = ConvertFrom-ResponsesResponse -Response $responseFixture -ModelId 'gpt-5.6-sol'
Assert-Equal $translated.choices[0].message.response_items_transport 'responses' 'Responses replay is explicitly tagged with its transport'
Assert-Equal $translated.choices[0].message.tool_calls[0].id 'call_fixture' 'Responses call IDs map to runner tool calls'
Assert-Equal $translated.choices[0].message.content 'Inspecting files' 'Responses text is normalized'
Assert-Equal $translated.usage.prompt_tokens 10 'Responses token accounting is preserved'
$conversation = @(
    @{role='system';content='Follow the role contract'},
    @{role='user';content='List the files'},
    $translated.choices[0].message,
    @{role='tool';tool_call_id='call_fixture';content='fixture.txt'}
)
$responseBody = ConvertTo-ResponsesBody -Messages $conversation -ModelId 'gpt-5.6-sol' -Tools @(@{type='function';function=@{name='list_dir';description='List files';parameters=@{type='object';properties=@{}}}}) -RequestOptions @{reasoning=@{effort='high'}} -MaxTokens 4000
Assert-Equal $responseBody.input.Count 6 'Responses history includes all replay items and the tool result'
Assert-Equal $responseBody.input[2].encrypted_content 'opaque-fixture' 'Opaque reasoning is replayed without interpretation'
Assert-Equal $responseBody.input[3].phase 'commentary' 'Assistant phase survives replay'
Assert-Equal $responseBody.input[-1].type 'function_call_output' 'Tool results use Responses format'
Assert-Equal $responseBody.tools[0].name 'list_dir' 'Responses function schema is flattened'
Assert-Equal $responseBody.reasoning.effort 'high' 'Role-specific reasoning effort is preserved'
Assert-Equal $responseBody.store $false 'Responses storage is disabled'

$transportRoot = Join-Path ([IO.Path]::GetTempPath()) ('frontier-replay-transport-' + [guid]::NewGuid().ToString('N'))
try {
    foreach ($thinkingType in @('thinking', 'redacted_thinking')) {
        $thinkingBlock = if ($thinkingType -eq 'thinking') {
            [PSCustomObject]@{ type = 'thinking'; thinking = ''; signature = 'opaque-signature' }
        } else {
            [PSCustomObject]@{ type = 'redacted_thinking'; data = 'opaque-redacted' }
        }
        $anthropicFixture = ConvertFrom-AnthropicResponse ([PSCustomObject]@{
            stop_reason = 'tool_use'
            content = @(
                $thinkingBlock,
                [PSCustomObject]@{ type = 'text'; text = 'Inspecting source' },
                [PSCustomObject]@{ type = 'tool_use'; id = 'call_native'; name = 'list_dir'; input = @{ dirPath = 'src' } }
            )
        })
        foreach ($tagged in @($true, $false)) {
            $assistant = $anthropicFixture.choices[0].message | ConvertTo-Json -Depth 15 | ConvertFrom-Json -Depth 20
            if (-not $tagged) { $assistant.PSObject.Properties.Remove('response_items_transport') }
            $originalBlocks = ConvertTo-Json -InputObject @($assistant.response_items) -Depth 15 -Compress
            $history = @(
                @{ role = 'user'; content = 'Inspect source' },
                $assistant,
                @{ role = 'tool'; tool_call_id = 'call_native'; content = 'source.txt' }
            )
            Save-Session -sessionId 'anthropic-replay' -messages $history -meta @{ sessionId = 'anthropic-replay' } -root $transportRoot
            $restored = Read-Session -sessionId 'anthropic-replay' -root $transportRoot
            $native = ConvertTo-AnthropicMessage -Messages @($restored.messages)
            $nativeBlocks = ConvertTo-Json -InputObject @($native.messages[1].content) -Depth 15 -Compress
            Assert-Equal $nativeBlocks $originalBlocks "$thinkingType replay survives session storage unchanged (tagged=$tagged)"
            Assert-Equal $native.messages[2].content[0].tool_use_id 'call_native' 'Anthropic tool-result correlation survives replay'

            $foreign = ConvertTo-ResponsesBody -Messages @($restored.messages) -ModelId 'gpt-5.6-sol' -Tools @() -RequestOptions @{} -MaxTokens 4096
            Assert-Equal $foreign.input.Count 4 'An Anthropic history becomes two messages, a function call and its result on Responses'
            Assert-Equal $foreign.input[1].content 'Inspecting source' 'Provider switches preserve normalized assistant text'
            Assert-Equal $foreign.input[2].type 'function_call' 'Anthropic tool_use is translated to a Responses function call'
            Assert-Equal $foreign.input[2].name 'list_dir' 'Provider switches preserve the tool name'
            Assert-Equal ($foreign.input[2].arguments | ConvertFrom-Json).dirPath 'src' 'Provider switches preserve tool arguments'
            Assert-Equal $foreign.input[2].call_id 'call_native' 'Provider switches preserve the tool-call ID'
            Assert-Equal $foreign.input[3].type 'function_call_output' 'Provider switches translate tool results to the target transport'
            Assert-Equal $foreign.input[3].call_id 'call_native' 'Translated tool results still match their tool call'
            Assert-Equal $foreign.input[3].output 'source.txt' 'Provider switches preserve the tool output'
            Assert-True (($foreign | ConvertTo-Json -Depth 20) -notmatch 'opaque-signature|opaque-redacted|redacted_thinking|tool_use') 'Responses excludes foreign opaque replay blocks'
            Assert-Equal (ConvertTo-Json -InputObject @($restored.messages[1].response_items) -Depth 15 -Compress) $originalBlocks 'Transport conversion does not mutate stored Anthropic replay'
        }
    }
    foreach ($tagged in @($true, $false)) {
        $history = $conversation | ConvertTo-Json -Depth 15 | ConvertFrom-Json -Depth 20
        if (-not $tagged) { $history[2].PSObject.Properties.Remove('response_items_transport') }
        Save-Session -sessionId 'responses-replay' -messages @($history) -meta @{ sessionId = 'responses-replay' } -root $transportRoot
        $restored = Read-Session -sessionId 'responses-replay' -root $transportRoot
        $native = ConvertTo-ResponsesBody -Messages @($restored.messages) -ModelId 'gpt-5.6-sol' -Tools @() -RequestOptions @{} -MaxTokens 4096
        Assert-Equal $native.input[2].encrypted_content 'opaque-fixture' "Responses reasoning survives session storage (tagged=$tagged)"
        Assert-Equal $native.input[3].phase 'commentary' 'Responses assistant phase survives session storage'
        $foreign = ConvertTo-AnthropicMessage -Messages @($restored.messages)
        Assert-Equal $foreign.messages[1].content[0].text 'Inspecting files' 'Responses-to-Anthropic conversion preserves assistant text'
        Assert-Equal $foreign.messages[1].content[1].type 'tool_use' 'Responses-to-Anthropic conversion translates tool calls'
        Assert-Equal $foreign.messages[1].content[1].id 'call_fixture' 'Responses-to-Anthropic conversion preserves tool-call IDs'
        Assert-Equal $foreign.messages[2].content[0].tool_use_id 'call_fixture' 'Responses-to-Anthropic conversion preserves result correlation'
        Assert-True (($foreign | ConvertTo-Json -Depth 20) -notmatch 'opaque-fixture|encrypted_content|response_items_transport') 'Anthropic excludes foreign replay blocks and internal metadata'
    }
} finally {
    if (Test-Path -LiteralPath $transportRoot) { Remove-Item -LiteralPath $transportRoot -Recurse -Force }
}

foreach ($status in @('failed','incomplete','cancelled','queued')) {
    $responseFixture.status = $status
    $rejected = $false
    try { $null = ConvertFrom-ResponsesResponse -Response $responseFixture -ModelId 'gpt-5.6-sol' }
    catch { $rejected = $true }
    Assert-True $rejected "Responses $status result cannot become a successful answer"
}
$responseFixture.status = 'completed'
function Invoke-RestMethod {
    param($Uri, $Method, $Headers, $Body, $TimeoutSec, $ErrorAction)
    $script:capturedResponseUri = [string]$Uri
    $script:capturedResponseBody = $Body | ConvertFrom-Json
    return $responseFixture
}
try {
    $wireResult = Invoke-LlmChat -token 'fixture-token' -modelId 'gpt-5.6-sol' -messages $conversation -tools @() -RequestOptions @{}
    Assert-True ($script:capturedResponseUri.EndsWith('/responses')) 'Sol is sent to the Responses endpoint'
    Assert-Equal $script:capturedResponseBody.model 'gpt-5.6-sol' 'Wire request preserves exact model selection'
    Assert-Equal $wireResult.choices[0].message.content 'Inspecting files' 'Responses transport returns the runner contract'
    $null = Invoke-LlmChat -token 'fixture-token' -modelId 'gpt-4o' -messages $conversation -tools @() -RequestOptions @{}
    Assert-True ($script:capturedResponseUri.EndsWith('/chat/completions')) 'A fallback model uses chat completions'
    Assert-True (($script:capturedResponseBody | ConvertTo-Json -Depth 20) -notmatch 'response_items|opaque-fixture') 'Chat fallback excludes Responses replay payloads'
    Assert-Equal $script:capturedResponseBody.messages[2].tool_calls[0].id 'call_fixture' 'Chat fallback preserves tool correlation'
    Assert-Equal $conversation[2].response_items[0].encrypted_content 'opaque-fixture' 'Transport conversion does not mutate durable history'
} finally {
    Remove-Item Function:Invoke-RestMethod
    $Script:ActiveProvider = $null
}

Write-Host ' Product repair: role permissions and adapter loops'
$repairRoot = Join-Path ([IO.Path]::GetTempPath()) ('product-repair-core-' + [guid]::NewGuid().ToString('N'))
$savedRepairFunctions = @{}
foreach ($functionName in @('Get-GitHubToken', 'Initialize-ApiMode', 'Get-ProviderExecutionToken', 'Get-RunnerConfig', 'Get-RunnerRelevantLearnings', 'Invoke-RunnerCommandWithInput', 'Sync-AgenticLoopState')) {
    $savedRepairFunctions[$functionName] = (Get-Item "Function:$functionName").ScriptBlock
}
try {
    [IO.Directory]::CreateDirectory((Join-Path $repairRoot '.github/agents/internal')) | Out-Null
    [IO.Directory]::CreateDirectory((Join-Path $repairRoot 'src')) | Out-Null
    foreach ($definition in @('engineer.agent.md', 'internal/functional-reviewer.agent.md')) {
        Copy-Item -LiteralPath (Join-Path $script:repoRoot ".github/agents/$definition") -Destination (Join-Path $repairRoot ".github/agents/$definition")
    }
    $functionalDef = Read-AgentDef 'functional-reviewer' $repairRoot
    $functionalRules = Read-BoundaryRuleSet $functionalDef
    Assert-True (-not (Test-BoundaryAllowed 'unlisted.txt' $functionalRules $repairRoot)) 'report-only empty can_modify denies every write'
    $annotatedDef = $functionalDef.Clone()
    $annotatedDef.canModify = @('**')
    $annotatedRules = Read-BoundaryRuleSet $annotatedDef
    foreach ($deniedPath in @('src/app.ts', 'tests/test.ps1', 'docs/guide.md', '.github/workflows/check.yml')) {
        Assert-True (-not (Test-BoundaryAllowed $deniedPath $annotatedRules $repairRoot)) "annotated boundary denies $deniedPath"
    }
    $functionalDef.body = "can_modify: ['**']"
    Assert-True (-not (Test-BoundaryAllowed 'unlisted.txt' (Read-BoundaryRuleSet $functionalDef) $repairRoot)) 'body examples cannot override explicit empty frontmatter boundaries'

    $allTools = @(Get-ToolSchemaList)
    $functionalTools = @(Get-AgentProviderToolSchema -AgentName 'functional-reviewer' -Tools $allTools)
    Assert-Equal (($functionalTools.function.name | Sort-Object) -join ',') 'file_read,grep_search,list_dir,repository_context' 'report-only schema advertises only declared read and navigation capabilities'
    $engineerTools = @(Get-AgentProviderToolSchema -AgentName 'engineer' -Tools $allTools)
    Assert-Equal (($engineerTools.function.name | Sort-Object) -join ',') 'file_edit,file_read,file_write,grep_search,list_dir,repository_context' 'engineer schema retains guarded editing and navigation capabilities'
    Assert-Equal @(Get-AgentProviderToolSchema -AgentName 'missing-role-fixture' -Tools $allTools).Count 0 'unknown roles receive no advertised capabilities'

    $fixturePath = Join-Path $repairRoot 'src/fixture.txt'
    Set-Content -LiteralPath $fixturePath -Value 'original fixture' -NoNewline
    foreach ($toolName in @('file_write', 'file_edit')) {
        $arguments = @{ filePath = 'src/fixture.txt'; content = 'forbidden'; oldString = 'original'; newString = 'forbidden' }
        $blocked = Invoke-Tool $toolName $arguments $repairRoot 'functional-reviewer'
        Assert-True $blocked.error "dispatch denies unsolicited report-only $toolName"
        Assert-Equal (Get-Content -LiteralPath $fixturePath -Raw) 'original fixture' "report-only $toolName leaves bytes unchanged"
        Set-Content -LiteralPath $fixturePath -Value 'original fixture' -NoNewline
    }
    $unscoped = Invoke-Tool 'file_write' @{ filePath = 'src/unscoped.txt'; content = 'forbidden' } $repairRoot
    Assert-True $unscoped.error 'dispatch denies writes without a role definition'
    $forbiddenDoc = Invoke-Tool 'file_write' @{ filePath = 'docs/artifacts/adr/forbidden.txt'; content = 'forbidden' } $repairRoot 'engineer'
    Assert-True $forbiddenDoc.error 'direct engineer dispatch still enforces path boundaries'
    $forbiddenDirectory = Join-Path $repairRoot 'docs/artifacts/adr'
    [IO.Directory]::CreateDirectory($forbiddenDirectory) | Out-Null
    $forbiddenTarget = Join-Path $forbiddenDirectory 'untouched.txt'
    [IO.File]::WriteAllText($forbiddenTarget, 'original')
    $roleLink = Join-Path $repairRoot 'src/role-link'
    $linkKind = if ($IsWindows) { 'Junction' } else { 'SymbolicLink' }
    New-Item -ItemType $linkKind -Path $roleLink -Target $forbiddenDirectory -ErrorAction Stop | Out-Null
    try {
        foreach ($toolName in @('file_write', 'file_edit')) {
            $result = Invoke-Tool $toolName @{ filePath = 'src/role-link/untouched.txt'; content = 'forbidden'; oldString = 'original'; newString = 'forbidden' } $repairRoot 'engineer'
            Assert-True $result.error "role boundary rejects $toolName through an in-workspace link"
            Assert-Equal ([IO.File]::ReadAllText($forbiddenTarget)) 'original' "$toolName preserves the forbidden linked target"
        }
    } finally { Remove-Item -LiteralPath $roleLink -Force }
    $nestedWrite = Invoke-Tool 'file_write' @{ filePath = 'src/new folder/deep/output.txt'; content = 'nested fixture' } $repairRoot 'engineer'
    Assert-True (-not $nestedWrite.error) 'file_write creates nested directories with spaces'
    $nestedPath = Join-Path $repairRoot 'src/new folder/deep/output.txt'
    Assert-True (Test-Path -LiteralPath $nestedPath) 'nested file exists after a successful write'
    if (Test-Path -LiteralPath $nestedPath) {
        Assert-Equal (Get-Content -LiteralPath $nestedPath -Raw) 'nested fixture' 'nested file_write preserves exact content'
    }

    function Get-GitHubToken { return 'synthetic-token' }
    function Get-ProviderExecutionToken { param($ProviderId, $GitHubToken) return 'synthetic-token' }
    function Initialize-ApiMode {
        param($ghToken)
        $Script:ApiMode = $script:repairProvider
        $Script:ActiveProvider = [PSCustomObject]@{ id = $script:repairProvider; displayName = 'Offline fixture'; transport = $script:repairProvider; authSource = 'mock'; reason = 'mock'; selectionSource = 'test'; ready = $true }
    }
    function Get-RunnerConfig { param($WorkspaceRoot) return @{ researchFirstMode = 'off' } }
    function Get-RunnerRelevantLearnings { param($WorkspaceRoot, $Query, $Limit) return @() }
    function Sync-AgenticLoopState {
        param($WorkspaceRoot, $IssueNumber, $Iterations, $ExitReason, $FinalText, $SelfReview, [switch]$SkipLoopStateSync)
        if (-not $SkipLoopStateSync) { throw 'Repair fixture must never synchronize parent loop state.' }
    }
    $script:repairVerdict = "``````review`nAPPROVED: true`nFINDINGS:`n``````"
    function Invoke-RestMethod {
        param($Uri, $Method, $Headers, $Body, $ErrorAction)
        $request = $Body | ConvertFrom-Json
        $script:repairRequests.Add($request)
        $isReview = $request.system -like '*SKEPTICAL EVALUATOR*'
        $requestCount = @($script:repairRequests | Where-Object { ($_.system -like '*SKEPTICAL EVALUATOR*') -eq $isReview }).Count
        if ($requestCount -eq 1) {
            return [PSCustomObject]@{
                stop_reason = 'tool_use'
                content = @(
                    [PSCustomObject]@{ type = 'tool_use'; id = 'read-fixture'; name = 'file_read'; input = @{ filePath = 'src/fixture.txt' } },
                    [PSCustomObject]@{ type = 'tool_use'; id = 'write-fixture'; name = 'file_write'; input = @{ filePath = $(if ($isReview) { 'src/review-forbidden.txt' } else { 'src/adapter/nested.txt' }); content = 'adapter fixture' } },
                    [PSCustomObject]@{ type = 'tool_use'; id = 'edit-fixture'; name = 'file_edit'; input = @{ filePath = 'src/fixture.txt'; oldString = 'original'; newString = $(if ($isReview) { 'review-forbidden' } else { 'edited' }) } }
                )
            }
        }
        return [PSCustomObject]@{ stop_reason = 'end_turn'; content = @([PSCustomObject]@{ type = 'text'; text = $(if ($isReview) { $script:repairVerdict } else { 'Offline adapter answer' }) }) }
    }
    $script:repairProvider = 'anthropic-api'
    # Repository context is a Frontier workspace capability: seed an initialized fixture with a built graph.
    [IO.Directory]::CreateDirectory((Join-Path $repairRoot '.frontier')) | Out-Null
    Set-Content -LiteralPath (Join-Path $repairRoot '.frontier/config.json') -Value '{"mode":"local"}'
    $null = Get-FrontierRepositoryContext -WorkspaceRoot $repairRoot
    foreach ($roleName in @('engineer', 'functional-reviewer')) {
        Set-Content -LiteralPath $fixturePath -Value 'original fixture' -NoNewline
        $adapterPath = Join-Path $repairRoot 'src/adapter/nested.txt'
        if (Test-Path -LiteralPath $adapterPath) { Remove-Item -LiteralPath $adapterPath -Force }
        $script:repairRequests = [Collections.Generic.List[object]]::new()
        $adapterResult = Invoke-AgenticLoop -Agent $roleName -Prompt 'Inspect fixture' -Model 'claude-opus-4.8' -WorkspaceRoot $repairRoot -MaxIterations 3 -SkipLoopStateSync -InteractionMode autonomous
        Assert-Equal $adapterResult.exitReason 'text_response' "Anthropic $roleName completes the real mocked loop"
        Assert-Equal $adapterResult.toolCalls 3 "Anthropic $roleName processes normalized tool calls"
        Assert-Equal $script:repairRequests.Count 2 "Anthropic $roleName skips self-review for exempt text-file mutations"
        Assert-True ($adapterResult.finalText -match 'Offline adapter answer') "Anthropic $roleName retains final content"
        Assert-Equal (Test-Path -LiteralPath $adapterPath) ($roleName -eq 'engineer') "Anthropic $roleName enforces write permissions in loop dispatch"
        Assert-Equal (Get-Content -LiteralPath $fixturePath -Raw) $(if ($roleName -eq 'engineer') { 'edited fixture' } else { 'original fixture' }) "Anthropic $roleName enforces edit permissions in loop dispatch"
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $repairRoot 'src/review-forbidden.txt'))) 'internal self-review cannot create files'
        if ($script:repairRequests.Count -eq 4) {
            Assert-True (($script:repairRequests[0].messages | ConvertTo-Json -Depth 20) -match '\[Repository context:|Repository navigation \[graph:') 'Native agent work receives a current repository-context slice'
            Assert-True (($script:repairRequests[2].messages | ConvertTo-Json -Depth 20) -match '\[Repository context:|Repository navigation \[graph:') 'Internal review receives its own repository-context slice'
            $mainReply = $script:repairRequests[1].messages.content | Where-Object { (Get-MessageFieldValue $_ 'type') -eq 'tool_result' }
            Assert-Equal (($mainReply.tool_use_id | Sort-Object) -join ',') 'edit-fixture,read-fixture,write-fixture' 'Anthropic replay preserves every tool-result ID'
            $reviewReply = $script:repairRequests[3].messages.content | Where-Object { (Get-MessageFieldValue $_ 'type') -eq 'tool_result' }
            Assert-Equal @($reviewReply | Where-Object { $_.content -match 'not available in review mode' }).Count 2 'internal self-review rejects both write and edit attempts'
            Assert-Equal (($script:repairRequests[2].tools.name | Sort-Object) -join ',') 'file_read,grep_search,list_dir,repository_context' 'self-review wire schema remains source-read-only with managed navigation context'
            if ($roleName -eq 'functional-reviewer') {
                Assert-Equal (($script:repairRequests[0].tools.name | Sort-Object) -join ',') 'file_read,grep_search,list_dir,propose_plan,report_progress,repository_context,request_user_input' 'report-only Anthropic schema remains source-read-only while supporting guided input and progress'
                Assert-Equal @($mainReply | Where-Object { $_.content -match 'BLOCKED' }).Count 2 'unsolicited report-only writes return tool errors'
            }
        }
    }
    Remove-Item Function:Invoke-RestMethod
    $script:repairProvider = 'claude-code'
    function Invoke-RunnerCommandWithInput {
        param($FileName, $Arguments, $InputText)
        $script:repairClaudeCalls++
        $toolIndex = [Array]::IndexOf($Arguments, '--tools')
        Assert-Equal $Arguments[$toolIndex + 1] '""' 'mocked Claude loop never enables native tools'
        $answer = if ($script:repairClaudeCalls -eq 1) { 'Offline adapter answer' } else { $script:repairVerdict }
        return [PSCustomObject]@{ output = $(if ($script:repairClaudeRaw) { $answer } else { @{ result = $answer } | ConvertTo-Json -Compress }); exitCode = 0 }
    }
    foreach ($rawResponse in @($false, $true)) {
        $script:repairClaudeCalls = 0
        $script:repairClaudeRaw = $rawResponse
        $claudeLoop = Invoke-AgenticLoop -Agent 'engineer' -Prompt 'Inspect fixture' -Model 'claude-opus-4.8' -WorkspaceRoot $repairRoot -MaxIterations 2 -SkipLoopStateSync -InteractionMode autonomous
        Assert-Equal $claudeLoop.exitReason 'text_response' "Claude raw=$rawResponse completes the real mocked loop"
        Assert-Equal $script:repairClaudeCalls 1 "Claude raw=$rawResponse skips internal self-review for a read-only turn"
        Assert-True ($claudeLoop.finalText -match 'Offline adapter answer') "Claude raw=$rawResponse preserves final content"
    }
} finally {
    Remove-Item Function:Invoke-RestMethod -ErrorAction SilentlyContinue
    foreach ($functionName in $savedRepairFunctions.Keys) {
        Set-Item -Path "Function:$functionName" -Value $savedRepairFunctions[$functionName]
    }
    $Script:ActiveProvider = $null
    Remove-Item -LiteralPath $repairRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
Write-Host ' Usage ledger and token budget'
. (Join-Path $script:repoRoot '.frontier/runtime/agentic-runner.ps1')
$anthropicUsage = ConvertFrom-AnthropicUsage ([PSCustomObject]@{ input_tokens = 100; cache_read_input_tokens = 40; cache_creation_input_tokens = 10; output_tokens = 20 })
Assert-Equal $anthropicUsage.prompt_tokens 150 'Anthropic prompt tokens include cache reads and writes'
Assert-Equal $anthropicUsage.prompt_tokens_details.cached_tokens 40 'Anthropic cache reads map to cached prompt tokens'
Assert-Equal $anthropicUsage.cache_write_tokens 10 'Anthropic cache writes are preserved'
Assert-True ($null -eq (ConvertFrom-AnthropicUsage ([PSCustomObject]@{ input_tokens = 5 }))) 'Anthropic usage without output tokens stays unknown'
$uncachedAnthropic = ConvertFrom-AnthropicUsage ([PSCustomObject]@{ input_tokens = 70; output_tokens = 9 })
Assert-True ($uncachedAnthropic.prompt_tokens -eq 70 -and $uncachedAnthropic.prompt_tokens_details.cached_tokens -eq 0 -and $uncachedAnthropic.cache_write_tokens -eq 0) 'Absent Anthropic cache counters count as zero'
Assert-True ($null -eq (ConvertFrom-AnthropicUsage ([PSCustomObject]@{ input_tokens = 5; output_tokens = 1; cache_read_input_tokens = 'x' }))) 'A malformed Anthropic cache counter leaves usage unknown'
$anthropicHistory = ConvertTo-AnthropicMessage -Messages @(
    @{ role = 'system'; content = 'rules' },
    @{ role = 'user'; content = 'task' },
    @{ role = 'assistant'; content = 'text-only answer' },
    @{ role = 'user'; content = 'review feedback' }
)
Assert-True ($anthropicHistory.messages.Count -eq 3 -and @($anthropicHistory.messages[1].content).Count -eq 1 -and $anthropicHistory.messages[1].content[0].type -eq 'text') 'A text-only assistant turn converts to one Anthropic text block'
$claudeCodePrompt = ConvertTo-ClaudeCodePrompt -Messages @(
    @{ role = 'user'; content = 'task' },
    @{ role = 'assistant'; content = 'text-only answer' },
    @{ role = 'assistant'; content = ''; tool_calls = @(@{ id = 'call-1'; type = 'function'; function = @{ name = 'file_read'; arguments = '{"path":"a.md"}' } }) },
    @{ role = 'user'; content = 'review feedback' }
)
Assert-True ($claudeCodePrompt -match '\[ASSISTANT\]\s+text-only answer' -and @([regex]::Matches($claudeCodePrompt, '\[ASSISTANT TOOL REQUEST\]')).Count -eq 1 -and $claudeCodePrompt -match 'file_read \{"path":"a.md"\}') 'Claude Code prompts keep text-only turns and list each tool request once'

Register-LlmUsage -Response ([PSCustomObject]@{ usage = [PSCustomObject]@{ prompt_tokens = 1; completion_tokens = 1 } }) -ModelId 'gpt-4o' -Purpose 'agent'
Assert-True ($null -eq $Script:CurrentUsageLedger) 'Usage outside a run is ignored'
$parentLedger = Start-UsageLedger
Register-LlmUsage -Response ([PSCustomObject]@{ usage = [PSCustomObject]@{ prompt_tokens = 100; completion_tokens = 20; prompt_tokens_details = [PSCustomObject]@{ cached_tokens = 30 } } }) -ModelId 'gpt-4o' -Purpose 'agent'
Register-LlmUsage -Response ([PSCustomObject]@{ choices = @() }) -ModelId 'gpt-4o' -Purpose 'self-review'
$childLedger = Start-UsageLedger
Register-LlmUsage -Response ([PSCustomObject]@{ usage = $anthropicUsage }) -ModelId 'claude-opus-4.8' -Purpose 'agent'
Register-LlmUsage -Response ([PSCustomObject]@{ usage = [PSCustomObject]@{ prompt_tokens = 10; completion_tokens = 5; prompt_tokens_details = [PSCustomObject]@{ cached_tokens = 99 } } }) -ModelId 'gpt-4o' -Purpose 'compaction'
$childSummary = Stop-UsageLedger $childLedger
Assert-Equal $childSummary.calls 2 'A delegated run reports its own calls'
Assert-True ($null -eq (Get-MessageFieldValue $childSummary.records[1] 'cacheReadTokens')) 'Inconsistent cache counts are dropped instead of exported'
$usageSummary = Stop-UsageLedger $parentLedger
Assert-Equal (Get-MessageFieldValue $usageSummary.records[0] 'cacheWriteTokens') 0 'OpenAI-compatible usage records zero cache writes'
Assert-True ($null -eq $Script:CurrentUsageLedger) 'Closing the outermost ledger clears the active ledger'
Assert-Equal $usageSummary.calls 4 'The parent ledger includes delegated calls'
Assert-Equal $usageSummary.reportedCalls 3 'Calls without provider usage are counted as unreported'
Assert-True (-not $usageSummary.complete) 'A ledger with unreported calls is incomplete'
Assert-Equal $usageSummary.inputTokens 260 'Input tokens sum only provider-reported values'
Assert-Equal $usageSummary.outputTokens 45 'Output tokens sum only provider-reported values'
Assert-Equal $usageSummary.cacheReadTokens 70 'Cached tokens sum only consistent reported values'
Assert-Equal $usageSummary.byPurpose.agent.calls 2 'Usage is grouped by call purpose'
Assert-True ((Format-UsageSummary $usageSummary) -match 'lower bound') 'The console summary flags incomplete usage'
Assert-Equal (Get-RunnerTokenBudget @{ harness = @{ tokenBudget = 500 } }) 500 'harness.tokenBudget is read from config'
foreach ($invalidBudget in @('abc', 0, -5, $true)) {
    Assert-True ($null -eq (Get-RunnerTokenBudget @{ harness = @{ tokenBudget = $invalidBudget } })) "invalid token budget '$invalidBudget' is ignored"
}
Assert-True ($null -eq (Get-RunnerTokenBudget @{})) 'No token budget is enforced by default'

$ledgerRoot = Join-Path ([IO.Path]::GetTempPath()) ('usage-ledger-' + [guid]::NewGuid().ToString('N'))
$savedLedgerFunctions = @{}
foreach ($functionName in @('Get-GitHubToken', 'Initialize-ApiMode', 'Get-ProviderExecutionToken', 'Get-RunnerConfig', 'Get-RunnerRelevantLearnings')) {
    $savedLedgerFunctions[$functionName] = (Get-Item "Function:$functionName").ScriptBlock
}
try {
    [IO.Directory]::CreateDirectory((Join-Path $ledgerRoot '.github/agents')) | Out-Null
    [IO.Directory]::CreateDirectory((Join-Path $ledgerRoot 'src')) | Out-Null
    Copy-Item -LiteralPath (Join-Path $script:repoRoot '.github/agents/engineer.agent.md') -Destination (Join-Path $ledgerRoot '.github/agents/engineer.agent.md')
    Set-Content -LiteralPath (Join-Path $ledgerRoot 'src/fixture.txt') -Value 'fixture' -NoNewline
    $exportPath = Save-UsageLedger -SessionId 'ledger-fixture' -Summary $usageSummary -Root $ledgerRoot
    $budgetRun = & (Get-Process -Id $PID).Path -NoProfile -File (Join-Path $script:repoRoot 'scripts/budget.ps1') -File $exportPath -Json | ConvertFrom-Json
    Assert-Equal $budgetRun.status 'ok' 'scripts/budget.ps1 accepts the exported usage ledger'
    Assert-Equal $budgetRun.totals.inputTokensKnownSubtotal 260 'Budget totals match the ledger input tokens'
    $priced = Get-Content -LiteralPath $exportPath -Raw | ConvertFrom-Json
    $priced | Add-Member -NotePropertyName rates -NotePropertyValue @(
        [PSCustomObject]@{ id = 'openai-fixture'; model = 'gpt-4o'; currency = 'USD'; source = 'test fixture'; asOf = '2026-01-01'; perMillion = [PSCustomObject]@{ input = 2; cacheRead = 1; cacheWrite = 0; output = 8 } },
        [PSCustomObject]@{ id = 'anthropic-fixture'; model = 'claude-opus-4.8'; currency = 'USD'; source = 'test fixture'; asOf = '2026-01-01'; perMillion = [PSCustomObject]@{ input = 15; cacheRead = 1.5; cacheWrite = 18.75; output = 75 } }
    )
    foreach ($call in $priced.calls) {
        $call | Add-Member -NotePropertyName rateId -NotePropertyValue $(if ($call.model -eq 'gpt-4o') { 'openai-fixture' } else { 'anthropic-fixture' })
    }
    $pricedPath = Join-Path $ledgerRoot 'priced-usage.json'
    $priced | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $pricedPath -Encoding utf8
    $pricedRun = & (Get-Process -Id $PID).Path -NoProfile -File (Join-Path $script:repoRoot 'scripts/budget.ps1') -File $pricedPath -Json | ConvertFrom-Json
    $pricedCalls = @($pricedRun.calls | Where-Object { $_.pricing.known })
    Assert-Equal $pricedCalls.Count 2 'Reported OpenAI-compatible and Anthropic calls are priceable after adding rates'
    $openAiCost = [double](@($pricedCalls | Where-Object model -eq 'gpt-4o')[0].pricing.costUSD)
    Assert-True ([math]::Abs($openAiCost - 0.00033) -lt 1e-12) 'OpenAI-compatible pricing uses uncached, cached and output tokens'

    function Get-GitHubToken { return 'synthetic-token' }
    function Get-ProviderExecutionToken { param($ProviderId, $GitHubToken) return 'synthetic-token' }
    function Initialize-ApiMode {
        param($ghToken)
        $Script:ApiMode = 'anthropic-api'
        $Script:ActiveProvider = [PSCustomObject]@{ id = 'anthropic-api'; displayName = 'Offline fixture'; transport = 'anthropic-api'; authSource = 'mock'; reason = 'mock'; selectionSource = 'test'; ready = $true }
    }
    function Get-RunnerConfig { param($WorkspaceRoot) return $script:ledgerConfig }
    function Get-RunnerRelevantLearnings { param($WorkspaceRoot, $Query, $Limit) return @() }
    function Invoke-RestMethod {
        param($Uri, $Method, $Headers, $Body, $ErrorAction)
        $request = $Body | ConvertFrom-Json
        $isReview = $request.system -like '*SKEPTICAL EVALUATOR*'
        $isResponder = -not $isReview -and $Body.Contains('You are being asked a clarification question')
        $usage = [PSCustomObject]@{ input_tokens = 90; cache_read_input_tokens = 10; cache_creation_input_tokens = 0; output_tokens = 20 }
        $useTool = if ($isReview) { $script:ledgerReviewUsesTool } elseif ($isResponder) { $script:ledgerResponderUsesTool } else { $script:ledgerUseTool }
        if ($useTool) {
            return [PSCustomObject]@{ stop_reason = 'tool_use'; usage = $usage; content = @([PSCustomObject]@{ type = 'tool_use'; id = "read-$([guid]::NewGuid().ToString('N'))"; name = 'file_read'; input = @{ filePath = 'src/fixture.txt' } }) }
        }
        $text = if ($isReview) {
            "``````review`nAPPROVED: true`nFINDINGS:`n``````"
        } elseif ($isResponder) {
            "Status: resolved`n## Direct Answer`nRetry three times with exponential backoff.`n## Evidence And Constraints`nFixture policy.`n## Remaining Uncertainty`nNone."
        } elseif ($script:ledgerClarify -and -not $Body.Contains('[Clarification from')) {
            'I need clarification from architect about retry policy'
        } else { 'Ledger fixture answer' }
        return [PSCustomObject]@{ stop_reason = 'end_turn'; usage = $usage; content = @([PSCustomObject]@{ type = 'text'; text = $text }) }
    }

    $script:ledgerConfig = @{ researchFirstMode = 'off' }
    $script:ledgerUseTool = $false
    $script:ledgerReviewUsesTool = $false
    $script:ledgerResponderUsesTool = $false
    $script:ledgerClarify = $false
    # A ledger left open by an earlier run that threw must not become this run's parent.
    $Script:CurrentUsageLedger = [PSCustomObject]@{ parent = $null; tokenBudget = 1; calls = [System.Collections.Generic.List[object]]::new() }
    $ledgerRun = Invoke-AgenticLoop -Agent 'engineer' -Prompt 'Inspect fixture' -Model 'claude-opus-4.8' -WorkspaceRoot $ledgerRoot -MaxIterations 3 -SkipLoopStateSync -InteractionMode autonomous
    Assert-Equal $ledgerRun.exitReason 'text_response' 'Metered run completes normally'
    Assert-True ($null -eq $Script:CurrentUsageLedger) 'A top-level run replaces a stale ledger and closes its own'
    Assert-Equal $ledgerRun.usage.calls 1 'Metered read-only run records only the main call'
    Assert-True $ledgerRun.usage.complete 'Metered run usage is complete when the provider reports it'
    Assert-Equal $ledgerRun.usage.totalTokens 120 'Metered run totals are measured, not estimated'
    Assert-True ($null -eq (Get-MessageFieldValue $ledgerRun.usage.byPurpose 'self-review')) 'Read-only turns incur no self-review spend'
    $usageFile = Join-Path $ledgerRoot ".frontier/sessions/$($ledgerRun.sessionId).usage.json"
    Assert-True (Test-Path -LiteralPath $usageFile) 'Metered run writes a budget-compatible usage file'
    $journalLines = @(Get-Content -LiteralPath ([IO.Path]::ChangeExtension($usageFile, '.jsonl')) -Encoding utf8 | Where-Object { $_ } | ForEach-Object { $_ | ConvertFrom-Json })
    Assert-True ($journalLines.Count -eq 2 -and @($journalLines | Where-Object { $_.purpose -eq 'agent' -and $_.inputTokens -eq 100 -and $null -ne $_.durationMs }).Count -eq 1 -and
        @($journalLines | Where-Object { $_.PSObject.Properties.Name -contains 'content' }).Count -eq 0) 'Metered run appends one usage journal line per call with timing and no content'

    $script:ledgerConfig = @{ researchFirstMode = 'off'; harness = @{ tokenBudget = 50 } }
    $script:ledgerUseTool = $true
    $budgetStop = Invoke-AgenticLoop -Agent 'engineer' -Prompt 'Inspect fixture' -Model 'claude-opus-4.8' -WorkspaceRoot $ledgerRoot -MaxIterations 5 -SkipLoopStateSync -InteractionMode autonomous
    Assert-Equal $budgetStop.exitReason 'token_budget' 'A tool-call run stops at the next iteration once the token budget is spent'
    Assert-Equal $budgetStop.iterations 1 'Token budget stop does not count an unexecuted iteration'
    Assert-True ($budgetStop.finalText -match '120 of 50') 'Token budget stop reports spend against the budget'

    $script:ledgerUseTool = $false
    $textStop = Invoke-AgenticLoop -Agent 'engineer' -Prompt 'Inspect fixture' -Model 'claude-opus-4.8' -WorkspaceRoot $ledgerRoot -MaxIterations 5 -SkipLoopStateSync -InteractionMode autonomous
    Assert-Equal $textStop.exitReason 'token_budget' 'A text response over budget ends the run before self-review'
    Assert-Equal $textStop.usage.calls 1 'No self-review call is made once the budget is spent'
    Assert-True ($textStop.finalText -match 'before review or clarification' -and $textStop.finalText -match 'The draft has not satisfied execution and review gates; no completion was accepted') 'The unreviewed response is returned with the budget note'

    $script:ledgerConfig = @{ researchFirstMode = 'off'; harness = @{ tokenBudget = 200 } }
    $script:ledgerReviewUsesTool = $true
    $reviewStop = Invoke-AgenticLoop -Agent 'engineer' -Prompt 'Inspect fixture' -Model 'claude-opus-4.8' -WorkspaceRoot $ledgerRoot -MaxIterations 5 -SkipLoopStateSync -InteractionMode autonomous
    Assert-Equal $reviewStop.exitReason 'text_response' 'Read-only turns ignore configured reviewer tools'
    Assert-True ($null -eq (Get-MessageFieldValue $reviewStop.usage.byPurpose 'self-review')) 'Read-only turns make no reviewer calls'
    Assert-Equal $reviewStop.usage.calls 1 'Read-only turns spend only the main call budget'
    $reviewStopLast = Invoke-AgenticLoop -Agent 'engineer' -Prompt 'Inspect fixture' -Model 'claude-opus-4.8' -WorkspaceRoot $ledgerRoot -MaxIterations 1 -SkipLoopStateSync -InteractionMode autonomous
    Assert-Equal $reviewStopLast.exitReason 'text_response' 'Read-only last iteration does not run a reviewer'
    Assert-True ($reviewStopLast.finalText -match 'Ledger fixture answer' -and $reviewStopLast.finalText -notmatch 'during self-review') 'Read-only answer is returned without a synthetic reviewer budget stop'
    $script:ledgerReviewUsesTool = $false

    $savedNonInteractive = $env:FRONTIER_NONINTERACTIVE_HUMAN
    $env:FRONTIER_NONINTERACTIVE_HUMAN = '1'
    try {
        $script:ledgerClarify = $true
        $script:ledgerConfig = @{ researchFirstMode = 'off' }
        $usageDir = Join-Path $ledgerRoot '.frontier/sessions'
        $usageFilesBefore = @(Get-ChildItem -LiteralPath $usageDir -Filter '*.usage.json' -ErrorAction SilentlyContinue).Count
        $clarified = Invoke-AgenticLoop -Agent 'engineer' -Prompt 'Inspect fixture' -Model 'claude-opus-4.8' -WorkspaceRoot $ledgerRoot -MaxIterations 5 -SkipLoopStateSync -InteractionMode autonomous
        Assert-Equal $clarified.exitReason 'text_response' 'A delegated clarification completes end to end'
        Assert-Equal $clarified.usage.byPurpose.agent.calls 3 'Clarification responder calls merge into the requesting run ledger'
        $usageFilesAfter = @(Get-ChildItem -LiteralPath $usageDir -Filter '*.usage.json' -ErrorAction SilentlyContinue).Count
        $clarifiedExport = Get-Content -LiteralPath (Join-Path $usageDir "$($clarified.sessionId).usage.json") -Raw | ConvertFrom-Json
        Assert-Equal ($usageFilesAfter - $usageFilesBefore) 1 'Only the requesting run writes a usage export'
        Assert-Equal @($clarifiedExport.calls | Where-Object { $_.id -like 'agent-*' }).Count 3 'The requesting run export includes its responder calls'
        Assert-Equal @($clarifiedExport.calls).Count $clarified.usage.calls 'The usage export lists every call of the run'
        $clarifiedJournal = @(Get-Content -LiteralPath (Join-Path $usageDir "$($clarified.sessionId).usage.jsonl") -Encoding utf8 | Where-Object { $_ })
        Assert-Equal $clarifiedJournal.Count $clarified.usage.calls 'Delegated clarification calls append to the requesting run journal'
        $clarificationLedger = Get-Content -LiteralPath (Join-Path $ledgerRoot '.frontier/state/clarifications/issue-0.json') -Raw | ConvertFrom-Json
        Assert-Equal @($clarificationLedger.clarifications)[-1].status 'resolved' 'A resolved clarification is recorded in the ledger'

        $script:ledgerConfig = @{ researchFirstMode = 'off'; harness = @{ tokenBudget = 150 } }
        $script:ledgerResponderUsesTool = $true
        $clarifyStop = Invoke-AgenticLoop -Agent 'engineer' -Prompt 'Inspect fixture' -Model 'claude-opus-4.8' -WorkspaceRoot $ledgerRoot -MaxIterations 5 -SkipLoopStateSync -InteractionMode autonomous
        Assert-Equal $clarifyStop.exitReason 'token_budget' 'A budget stop inside a delegated clarification ends the requesting run'
        Assert-Equal $clarifyStop.usage.calls 2 'No further clarification rounds run after the budget is spent'
        Assert-True ($clarifyStop.finalText -match 'during clarification: 240 of 150') 'The budget stop names the clarification stage'
    } finally {
        $env:FRONTIER_NONINTERACTIVE_HUMAN = $savedNonInteractive
        $script:ledgerClarify = $false
        $script:ledgerResponderUsesTool = $false
    }

    $savedLlmChat = (Get-Item Function:Invoke-LlmChat).ScriptBlock
    $script:compactionModelCalls = 0
    try {
        function Invoke-LlmChat { $script:compactionModelCalls++; return [PSCustomObject]@{ choices = @([PSCustomObject]@{ message = [PSCustomObject]@{ content = 'model summary' } }) } }
        $outerLedger = Start-UsageLedger -TokenBudget 10
        Register-LlmUsage -Response ([PSCustomObject]@{ usage = [PSCustomObject]@{ prompt_tokens = 40; completion_tokens = 5 } }) -ModelId 'gpt-4o' -Purpose 'agent'
        $compacted = Invoke-CompactionSummary -Token 'synthetic-token' -ModelId 'gpt-4o' -Messages @(@{ role = 'user'; content = 'Keep docs/a.md in scope.' })
        Assert-Equal $script:compactionModelCalls 0 'Compaction makes no model call once the budget is spent'
        Assert-True ($compacted -like '*Deterministic facts:*') 'Compaction falls back to the deterministic summary over budget'
        $delegatedLedger = Start-UsageLedger -TokenBudget 999
        Assert-Equal $delegatedLedger.tokenBudget 10 'A delegated run inherits the outermost token budget'
        Register-LlmUsage -Response ([PSCustomObject]@{ usage = [PSCustomObject]@{ prompt_tokens = 4; completion_tokens = 1 } }) -ModelId 'gpt-4o' -Purpose 'agent'
        Assert-Equal (Get-TokenBudgetStatus).spent 50 'Budget spend includes delegated calls before they merge'
        [void](Stop-UsageLedger $delegatedLedger)
        Assert-Equal (Get-TokenBudgetStatus).spent 50 'Merged delegated calls are counted once'
        [void](Stop-UsageLedger $outerLedger)
        Assert-True (-not (Get-TokenBudgetStatus).reached) 'No budget applies outside a run'
    } finally {
        Set-Item -Path Function:Invoke-LlmChat -Value $savedLlmChat
        $Script:CurrentUsageLedger = $null
    }
} finally {
    Remove-Item Function:Invoke-RestMethod -ErrorAction SilentlyContinue
    foreach ($functionName in $savedLedgerFunctions.Keys) {
        Set-Item -Path "Function:$functionName" -Value $savedLedgerFunctions[$functionName]
    }
    $Script:ActiveProvider = $null
    $Script:CurrentUsageLedger = $null
    Remove-Item -LiteralPath $ledgerRoot -Recurse -Force -ErrorAction SilentlyContinue
}

# Plugin engine: contract selection and system-prompt injection
$pluginTestRoot = Join-Path ([IO.Path]::GetTempPath()) ('plugin-engine-' + [guid]::NewGuid().ToString('N'))
$savedPluginHome = $env:FRONTIER_PLUGIN_HOME
$savedPluginFunctions = @{}
foreach ($functionName in @('Get-GitHubToken', 'Initialize-ApiMode', 'Get-ProviderExecutionToken', 'Get-RunnerConfig', 'Get-RunnerRelevantLearnings', 'Get-RunnerPluginContract')) {
    $savedPluginFunctions[$functionName] = (Get-Item "Function:$functionName").ScriptBlock
}
try {
    $pluginWs = Join-Path $pluginTestRoot 'ws'
    [IO.Directory]::CreateDirectory((Join-Path $pluginWs '.frontier')) | Out-Null
    [IO.Directory]::CreateDirectory((Join-Path $pluginWs '.github/agents')) | Out-Null
    Set-Content -LiteralPath (Join-Path $pluginWs '.frontier/config.json') -Value '{"provider":"local"}'
    Copy-Item -LiteralPath (Join-Path $script:repoRoot '.github/agents/engineer.agent.md') -Destination (Join-Path $pluginWs '.github/agents/engineer.agent.md')
    $env:FRONTIER_PLUGIN_HOME = Join-Path $pluginTestRoot 'store'
    Assert-True ($null -eq (Get-RunnerPluginContract -WorkspaceRoot $pluginWs -Prompt 'Modernize the legacy monolith')) 'No plugin store means no plugin contract'

    $pluginsScript = Join-Path $script:repoRoot 'scripts/plugins.ps1'
    foreach ($sample in @('modernization-offering', 'oracle-offering')) {
        $samplePath = Join-Path $script:repoRoot "examples/plugins/$sample"
        $digest = (& (Get-Process -Id $PID).Path -NoProfile -File $pluginsScript -Action inspect -Target $samplePath -Json | ConvertFrom-Json).sha256
        & (Get-Process -Id $PID).Path -NoProfile -File $pluginsScript -Action install -Target $samplePath -ConfirmHash $digest -Json | Out-Null
    }
    $selected = Get-RunnerPluginContract -WorkspaceRoot $pluginWs -Prompt 'Modernize the legacy monolith billing app'
    Assert-Equal $selected.status 'selected' 'A matching enabled plugin is selected for the runner'
    Assert-True ($selected.contract -match 'Active plugin: Application Modernization' -and $selected.contract -match 'Workflow: modernization-delivery') 'The runner contract carries the plugin lead agent and workflow'
    Assert-True ($null -eq (Get-RunnerPluginContract -WorkspaceRoot $pluginWs -Prompt 'Fix the CSS padding on the nav bar')) 'Unrelated requests stay core-only'
    $ambiguous = 'Modernize our legacy Oracle PL/SQL packages'
    Assert-Equal (Get-RunnerPluginContract -WorkspaceRoot $pluginWs -Prompt $ambiguous).status 'select-plugin' 'Several matching plugins ask the user to choose'
    Assert-True ($null -eq (Get-RunnerPluginContract -WorkspaceRoot $pluginWs -Prompt $ambiguous -Delegated)) 'Delegated runs do not inject a choose-plugin contract they cannot ask about'
    $registryEntries = @((Get-Content -LiteralPath (Join-Path $env:FRONTIER_PLUGIN_HOME 'plugins.json') -Raw | ConvertFrom-Json).plugins.PSObject.Properties.Value)
    $prefilterMisses = @(foreach ($sample in @('modernization-offering', 'oracle-offering')) {
        $cases = (Get-Content -LiteralPath (Join-Path $script:repoRoot "examples/plugins/$sample/tests/routing.json") -Raw | ConvertFrom-Json).cases
        foreach ($case in @($cases | Where-Object { $_.routes })) {
            if (-not (Test-RunnerPluginMayRoute ([string]$case.prompt) $registryEntries)) { $case.prompt }
        }
    })
    Assert-Equal $prefilterMisses.Count 0 'The runner prefilter admits every prompt the example plugins route'

    function Get-GitHubToken { return 'synthetic-token' }
    function Get-ProviderExecutionToken { param($ProviderId, $GitHubToken) return 'synthetic-token' }
    function Initialize-ApiMode {
        param($ghToken)
        $Script:ApiMode = 'anthropic-api'
        $Script:ActiveProvider = [PSCustomObject]@{ id = 'anthropic-api'; displayName = 'Offline fixture'; transport = 'anthropic-api'; authSource = 'mock'; reason = 'mock'; selectionSource = 'test'; ready = $true }
    }
    function Get-RunnerConfig { param($WorkspaceRoot) return @{ researchFirstMode = 'off' } }
    function Get-RunnerRelevantLearnings { param($WorkspaceRoot, $Query, $Limit) return @() }
    function Invoke-RestMethod {
        param($Uri, $Method, $Headers, $Body, $ErrorAction)
        $script:pluginSystemPrompt = [string]($Body | ConvertFrom-Json).system
        $usage = [PSCustomObject]@{ input_tokens = 10; cache_read_input_tokens = 0; cache_creation_input_tokens = 0; output_tokens = 5 }
        return [PSCustomObject]@{ stop_reason = 'end_turn'; usage = $usage; content = @([PSCustomObject]@{ type = 'text'; text = 'Plugin fixture answer' }) }
    }
    function Get-RunnerPluginContract { param($WorkspaceRoot, $Prompt, [switch]$Delegated) return [PSCustomObject]@{ status = 'selected'; selected = @('fixture-plugin'); contract = '## Active plugin: FIXTURE-CONTRACT-MARKER' } }
    $injectedRun = Invoke-AgenticLoop -Agent 'engineer' -Prompt 'Modernize fixture' -Model 'claude-opus-4.8' -WorkspaceRoot $pluginWs -MaxIterations 2 -SkipLoopStateSync -InteractionMode autonomous
    Assert-Equal $injectedRun.exitReason 'text_response' 'A run with a plugin contract completes'
    Assert-True ($script:pluginSystemPrompt -match 'FIXTURE-CONTRACT-MARKER') 'The plugin contract is injected into the system prompt'
    function Get-RunnerPluginContract { param($WorkspaceRoot, $Prompt, [switch]$Delegated) throw 'plugin activation exited 1: fixture failure' }
    $failedActivationRun = Invoke-AgenticLoop -Agent 'engineer' -Prompt 'Modernize fixture' -Model 'claude-opus-4.8' -WorkspaceRoot $pluginWs -MaxIterations 2 -SkipLoopStateSync -InteractionMode autonomous
    Assert-Equal $failedActivationRun.exitReason 'text_response' 'A failed plugin activation falls back to core behavior'
    Assert-True ($script:pluginSystemPrompt -notmatch 'Active plugin') 'A failed activation injects no plugin contract'
} finally {
    Remove-Item Function:Invoke-RestMethod -ErrorAction SilentlyContinue
    foreach ($functionName in $savedPluginFunctions.Keys) {
        Set-Item -Path "Function:$functionName" -Value $savedPluginFunctions[$functionName]
    }
    $env:FRONTIER_PLUGIN_HOME = $savedPluginHome
    $Script:ActiveProvider = $null
    $Script:CurrentUsageLedger = $null
    Remove-Item -LiteralPath $pluginTestRoot -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Host ' ================================================' -ForegroundColor DarkGray
$total = $script:pass + $script:fail
Write-Host " Results: $($script:pass)/$total passed" -ForegroundColor $(if ($script:fail -eq 0) { 'Green' } else { 'Yellow' })
if ($script:fail -gt 0) {
    Write-Host " Failures: $($script:fail)" -ForegroundColor Red
}
Write-Host ''

exit $script:fail