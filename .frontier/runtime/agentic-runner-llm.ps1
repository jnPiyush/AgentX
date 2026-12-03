# LLM chat: part of agentic-runner.ps1, dot-sourced in order by it.

function ConvertTo-ResponsesBody {
    param([array]$Messages, [string]$ModelId, [array]$Tools, [hashtable]$RequestOptions, [int]$MaxTokens)
    $inputItems = @()
    foreach ($message in $Messages) {
        $role = Get-MessageFieldValue $message 'role'
        $content = Get-MessageFieldValue $message 'content'
        $replay = Get-MessageFieldValue $message 'response_items'
        if ($role -eq 'assistant' -and $replay -and (Get-MessageReplayTransport $message) -eq 'responses') {
            $inputItems += @($replay)
        } elseif ($role -eq 'tool') {
            $inputItems += @{ type='function_call_output'; call_id=(Get-MessageFieldValue $message 'tool_call_id'); output=[string]$content }
        } else {
            if ($content) { $inputItems += @{ role=$role; content=$content } }
            foreach ($call in @(Get-MessageFieldValue $message 'tool_calls')) {
                if ($null -ne $call) {
                    $inputItems += @{ type='function_call'; call_id=$call.id; name=$call.function.name; arguments=$call.function.arguments }
                }
            }
        }
    }
    $body = @{ model=$ModelId; input=@($inputItems); store=$false; stream=$false; max_output_tokens=$MaxTokens; include=@('reasoning.encrypted_content') }
    if ($Tools.Count) {
        $body.tools = @($Tools | ForEach-Object {
            @{ type='function'; name=$_.function.name; description=$_.function.description; parameters=$_.function.parameters; strict=$false }
        })
    }
    if ($RequestOptions.ContainsKey('reasoning')) { $body.reasoning = $RequestOptions.reasoning }
    return $body
}

function ConvertFrom-ResponsesResponse {
    param($Response, [string]$ModelId)
    if ((Get-MessageFieldValue $Response 'status') -cne 'completed' -or (Get-MessageFieldValue $Response 'error')) {
        throw 'Responses API did not return a completed response.'
    }
    $output = @(Get-MessageFieldValue $Response 'output')
    $text = @()
    $calls = @()
    foreach ($item in $output) {
        switch (Get-MessageFieldValue $item 'type') {
            'message' {
                foreach ($part in $item.content) {
                    if ($part.type -eq 'output_text') { $text += $part.text }
                    elseif ($part.type -eq 'refusal') { $text += $part.refusal }
                    else { throw 'Unsupported Responses message content.' }
                }
            }
            'function_call' {
                if (-not $item.call_id -or -not $item.name -or $item.arguments -isnot [string]) {
                    throw 'Malformed Responses function call.'
                }
                $calls += [PSCustomObject]@{ id=$item.call_id; type='function'; function=[PSCustomObject]@{ name=$item.name; arguments=$item.arguments } }
            }
            'reasoning' { }
            default { throw 'Unsupported Responses output item.' }
        }
    }
    if (-not $calls.Count -and [string]::IsNullOrWhiteSpace(($text -join "`n"))) { throw 'Empty Responses output.' }
    $usage = Get-MessageFieldValue $Response 'usage'
    return [PSCustomObject]@{
        model=$ModelId
        choices=@([PSCustomObject]@{ message=[PSCustomObject]@{ role='assistant'; content=($text -join "`n"); tool_calls=@($calls); response_items=@($output); response_items_transport='responses' } })
        usage=[PSCustomObject]@{
            prompt_tokens=(Get-MessageFieldValue $usage 'input_tokens')
            completion_tokens=(Get-MessageFieldValue $usage 'output_tokens')
            total_tokens=(Get-MessageFieldValue $usage 'total_tokens')
            prompt_tokens_details=[PSCustomObject]@{ cached_tokens=(Get-MessageFieldValue (Get-MessageFieldValue $usage 'input_tokens_details') 'cached_tokens') }
        }
    }
}

function Invoke-LlmChat(
    [string]$token,
    [string]$modelId,
    [array]$messages,
    [array]$tools,
    [hashtable]$RequestOptions = @{},
    [int]$maxTokens = 4096
) {
    $activeProviderId = Get-ActiveProviderId
    $modelCapability = Get-RunnerModelCapability $modelId
    $allowsSampling = -not ($modelCapability -and $modelCapability['fixedSampling'])
    # Reserve thinking headroom by default without overriding an explicit caller limit.
    if (-not $PSBoundParameters.ContainsKey('maxTokens') -and $modelCapability -and $modelCapability['adaptiveThinkingOnly']) {
        $maxTokens = 16384
    }

    if ($activeProviderId -eq 'claude-code') {
        return Invoke-ClaudeCodePrintMode -ModelId $modelId -Messages $messages -Tools $tools -RequestOptions $RequestOptions
    }

    if ($activeProviderId -eq 'anthropic-api') {
        $anthropicRequest = ConvertTo-AnthropicMessage -Messages $messages
        $body = @{
            model = $modelId
            messages = $anthropicRequest.messages
            max_tokens = $maxTokens
        }
        if ($allowsSampling) { $body['temperature'] = 0.1 }
        foreach ($key in @('thinking', 'output_config')) {
            if ($RequestOptions.ContainsKey($key)) { $body[$key] = $RequestOptions[$key] }
        }
        if ($anthropicRequest.system) {
            $body['system'] = $anthropicRequest.system
        }
        if ($tools.Count -gt 0) {
            $body['tools'] = ConvertTo-AnthropicToolSchema -Tools $tools
        }

        $json = $body | ConvertTo-Json -Depth 30 -Compress
        $headers = @{
            'x-api-key' = $token
            'anthropic-version' = if (Get-FrontierEnvironmentValue 'ANTHROPIC_VERSION') { Get-FrontierEnvironmentValue 'ANTHROPIC_VERSION' } else { $Script:ANTHROPIC_API_VERSION }
            'Content-Type' = 'application/json'
        }
        $url = Resolve-ProviderApiUrl -ProviderId 'anthropic-api'

        try {
            $resp = Invoke-RestMethod -Uri $url -Method Post -Headers $headers -Body $json -TimeoutSec $Script:MODEL_CALL_TIMEOUT_SECONDS -ErrorAction Stop
            return ConvertFrom-AnthropicResponse -Response $resp
        } catch {
            $statusCode = Get-MessageFieldValue (Get-MessageFieldValue $_.Exception 'Response') 'StatusCode'
            $errBody = if ($_.ErrorDetails) { $_.ErrorDetails.Message } else { $_.Exception.Message }
            if ($null -eq $statusCode) { throw "Anthropic API request failed: $errBody" }
            throw "Anthropic API error (HTTP $([int]$statusCode)): $errBody"
        }
    }

    $body = @{
        model = $modelId
        messages = @($messages | ForEach-Object {
            $wireMessage = @{}
            foreach ($field in @('role','content','name','tool_calls','tool_call_id')) {
                $value = Get-MessageFieldValue $_ $field
                if ($null -ne $value) { $wireMessage[$field] = $value }
            }
            $wireMessage
        })
        max_tokens = $maxTokens
    }
    if ($allowsSampling) { $body['temperature'] = 0.1 }
    if ($tools.Count -gt 0) {
        $body['tools'] = $tools
        $body['tool_choice'] = 'auto'
    }
    foreach ($key in $RequestOptions.Keys) {
        $body[$key] = $RequestOptions[$key]
    }

    $json = $body | ConvertTo-Json -Depth 20 -Compress

    # Route to the correct API endpoint
    if ($activeProviderId -eq 'copilot') {
        $headers = @{
            'Authorization' = "Bearer $token"
            'Content-Type'  = 'application/json'
            'Copilot-Integration-Id' = 'vscode-chat'
            'Editor-Version' = 'vscode/1.96.0'
            'Editor-Plugin-Version' = 'copilot-chat/0.24.0'
            'Openai-Organization' = 'github-copilot'
        }
        $url = $Script:COPILOT_API_URL
    } elseif ($activeProviderId -eq 'openai-api') {
        $headers = @{
            'Authorization' = "Bearer $token"
            'Content-Type' = 'application/json'
        }
        $url = Resolve-ProviderApiUrl -ProviderId 'openai-api'
    } else {
        $headers = @{
            'Authorization' = "Bearer $token"
            'Content-Type'  = 'application/json'
        }
        $url = $Script:GITHUB_MODELS_URL
    }

    $useResponses = $activeProviderId -in @('copilot','openai-api') -and $modelCapability -and $modelCapability['transport'] -eq 'responses'
    if ($useResponses) {
        $uri = [UriBuilder]::new($url)
        $uri.Path = $uri.Path -replace '/chat/completions/?$', '/responses'
        if ($uri.Path -notmatch '/responses/?$') { throw 'Responses models require a chat/completions or responses endpoint.' }
        $url = $uri.Uri.AbsoluteUri
        $body = ConvertTo-ResponsesBody -Messages $messages -ModelId $modelId -Tools $tools -RequestOptions $RequestOptions -MaxTokens $maxTokens
        $json = $body | ConvertTo-Json -Depth 30 -Compress
    }
    try {
        $resp = Invoke-RestMethod -Uri $url -Method Post -Headers $headers -Body $json -TimeoutSec 120 -ErrorAction Stop
    } catch {
        $statusCode = Get-MessageFieldValue (Get-MessageFieldValue $_.Exception 'Response') 'StatusCode'
        $errBody = if ($_.ErrorDetails) { $_.ErrorDetails.Message } else { $_.Exception.Message }

        $apiName = switch ($activeProviderId) {
            'copilot' { 'Copilot' }
            'openai-api' { 'OpenAI' }
            default { 'GitHub Models' }
        }
        if ($null -eq $statusCode) { throw "$apiName API request failed: $errBody" }
        throw "$apiName API error (HTTP $([int]$statusCode)): $errBody"
    }
    if ($useResponses) { return ConvertFrom-ResponsesResponse -Response $resp -ModelId $modelId }
    return $resp
}
