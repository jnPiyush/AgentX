# Frontier CLI module 'ado': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

    function Get-AdoOrganizationName {
        $cfg = Get-FrontierConfig
        $organization = [string](Get-ConfigValue $cfg 'organization' '')
        if ([string]::IsNullOrWhiteSpace($organization)) {
            $organization = [string](Get-FrontierAdapterValue $cfg 'ado' 'organization' '')
        }
        if ([string]::IsNullOrWhiteSpace($organization)) { return '' }

        $organization = $organization.Trim()
        if ($organization -notmatch '^https?://') {
            if ($organization -match '^([^.]+)\.visualstudio\.com/?$') {
                return $matches[1]
            }
            return $organization.Trim('/')
        }

        try {
            $uri = [System.Uri]$organization
        } catch {
            throw "ADO organization '$organization' is not a valid URL. Use an organization name, a dev.azure.com URL, a visualstudio.com URL, or set adapters.ado.mcpCommand explicitly."
        }

        if ($uri.Host -eq 'dev.azure.com') {
            $segments = @($uri.AbsolutePath.Trim('/') -split '/' | Where-Object { $_ })
            if ($segments.Count -gt 0) { return $segments[0] }
        }

        if ($uri.Host -match '^([^.]+)\.visualstudio\.com$') {
            return $matches[1]
        }

        throw "Unable to derive Azure DevOps organization name from '$organization'. Use an organization name, a dev.azure.com URL, a visualstudio.com URL, or set adapters.ado.mcpCommand explicitly."
    }

    function Get-AdoMcpToolName([string]$operation) {
        $defaults = @{
            get     = 'wit_get_work_item'
            create  = 'wit_create_work_item'
            update  = 'wit_update_work_item'
            comment = 'wit_add_work_item_comment'
            query   = 'wit_query_by_wiql'
            list    = 'wit_list_backlog_work_items'
        }
        $cfg = Get-FrontierConfig
        $override = Get-FrontierAdapterValue $cfg 'ado' 'mcpTools' $null
        if ($override) {
            $value = Get-ConfigValue $override $operation ''
            if (-not [string]::IsNullOrWhiteSpace([string]$value)) { return [string]$value }
        }
        return $defaults[$operation]
    }

    function Get-AdoMcpServerCommand {
        $cfg = Get-FrontierConfig
        $override = [string](Get-FrontierAdapterValue $cfg 'ado' 'mcpCommand' '')
        if (-not [string]::IsNullOrWhiteSpace($override)) {
            return $override
        }

        $org = Get-AdoOrganizationName
        if ([string]::IsNullOrWhiteSpace($org)) {
            throw 'ADO MCP requires an organization name or URL in .frontier/config.json, or adapters.ado.mcpCommand.'
        }
        return "npx -y @azure-devops/mcp $org"
    }

    function Start-AdoMcpServer {
        if ($Script:AdoMcpProcess -and -not $Script:AdoMcpProcess.HasExited) {
            return $Script:AdoMcpProcess
        }

        $command = Get-AdoMcpServerCommand
        if ([string]::IsNullOrWhiteSpace($command)) {
            throw 'ADO MCP server command is empty. Configure adapters.ado.organization or adapters.ado.mcpCommand.'
        }

        $exe = ''
        $rawArguments = ''
        if ($command -match '^\s*"([^"]+)"\s*(.*)$') {
            $exe = $matches[1]
            $rawArguments = $matches[2]
        } elseif ($command -match '^\s*(\S+)\s*(.*)$') {
            $exe = $matches[1]
            $rawArguments = $matches[2]
        }

        if ([string]::IsNullOrWhiteSpace($exe)) {
            throw "ADO MCP server command is invalid: '$command'."
        }

        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $exe
        if (-not [string]::IsNullOrWhiteSpace($rawArguments)) {
            $psi.Arguments = $rawArguments.Trim()
        }
        $psi.UseShellExecute = $false
        $psi.RedirectStandardInput = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.CreateNoWindow = $true

        try {
            $proc = [System.Diagnostics.Process]::Start($psi)
        } catch {
            throw "Failed to start ADO MCP server '$command': $($_.Exception.Message)"
        }
        if (-not $proc) {
            throw "Failed to start ADO MCP server: $command"
        }

        $Script:AdoMcpProcess = $proc
        $Script:AdoMcpRequestId = 0
        $Script:AdoMcpInitialized = $false
        return $proc
    }

    function Stop-AdoMcpServer {
        if ($Script:AdoMcpProcess) {
            try {
                if (-not $Script:AdoMcpProcess.HasExited) {
                    $Script:AdoMcpProcess.StandardInput.Close()
                    if (-not $Script:AdoMcpProcess.WaitForExit(2000)) {
                        $Script:AdoMcpProcess.Kill()
                    }
                }
            } catch { Write-Verbose "Stop-AdoMcpServer: $_" }
            $Script:AdoMcpProcess = $null
            $Script:AdoMcpInitialized = $false
        }
    }

    function Send-AdoMcpRpc([System.Diagnostics.Process]$proc, [hashtable]$message, [int]$timeoutMs = 30000) {
        $json = ($message | ConvertTo-Json -Depth 10 -Compress)
        $proc.StandardInput.WriteLine($json)
        $proc.StandardInput.Flush()

        $deadline = [DateTime]::UtcNow.AddMilliseconds($timeoutMs)
        $expectedId = if ($message.ContainsKey('id')) { [string]$message.id } else { $null }
        while ([DateTime]::UtcNow -lt $deadline) {
            if ($proc.HasExited) {
                $stderr = ''
                try { $stderr = $proc.StandardError.ReadToEnd() }
                catch { Write-Verbose "Unable to read ADO MCP stderr: $_" }
                throw "ADO MCP server exited unexpectedly. stderr: $stderr"
            }

            $remainingMs = [Math]::Max(1, [int]($deadline - [DateTime]::UtcNow).TotalMilliseconds)
            $readTask = $proc.StandardOutput.ReadLineAsync()
            if (-not $readTask.Wait($remainingMs)) {
                throw "Timed out waiting for ADO MCP response (>${timeoutMs}ms)."
            }

            $line = $readTask.Result
            if ($null -eq $line) { continue }
            $trimmed = $line.Trim()
            if (-not $trimmed) { continue }
            if ($trimmed[0] -ne '{') { continue }
            try {
                $response = ($trimmed | ConvertFrom-Json -Depth 20)
                if ($null -ne $expectedId) {
                    $responseId = $response.PSObject.Properties['id']
                    if ($null -eq $responseId -or [string]$responseId.Value -ne $expectedId) {
                        continue
                    }
                }
                return $response
            } catch {
                continue
            }
        }
        throw "Timed out waiting for ADO MCP response (>${timeoutMs}ms)."
    }

    function Initialize-AdoMcpSession {
        if ($Script:AdoMcpInitialized) { return }
        $proc = Start-AdoMcpServer
        $Script:AdoMcpRequestId++
        $req = @{
            jsonrpc = '2.0'
            id = $Script:AdoMcpRequestId
            method = 'initialize'
            params = @{
                protocolVersion = '2024-11-05'
                capabilities = @{}
                clientInfo = @{ name = 'frontier-cli'; version = '1.0.0' }
            }
        }
        $resp = Send-AdoMcpRpc $proc $req
        $errorProperty = $resp.PSObject.Properties['error']
        if ($errorProperty -and $errorProperty.Value) {
            throw "ADO MCP initialize failed: $($errorProperty.Value.message)"
        }
        $note = @{ jsonrpc = '2.0'; method = 'notifications/initialized'; params = @{} }
        $proc.StandardInput.WriteLine(($note | ConvertTo-Json -Depth 5 -Compress))
        $proc.StandardInput.Flush()
        $Script:AdoMcpInitialized = $true
    }

    function Invoke-AdoMcpTool {
        param(
            [Parameter(Mandatory)][string]$Tool,
            [hashtable]$Arguments = @{}
        )
        Initialize-AdoMcpSession
        $proc = $Script:AdoMcpProcess
        $Script:AdoMcpRequestId++
        $req = @{
            jsonrpc = '2.0'
            id = $Script:AdoMcpRequestId
            method = 'tools/call'
            params = @{ name = $Tool; arguments = $Arguments }
        }
        $resp = Send-AdoMcpRpc $proc $req
        $errorProperty = $resp.PSObject.Properties['error']
        if ($errorProperty -and $errorProperty.Value) {
            throw "ADO MCP tool '$Tool' failed: $($errorProperty.Value.message)"
        }
        $resultProperty = $resp.PSObject.Properties['result']
        if (-not $resultProperty -or -not $resultProperty.Value) {
            throw "ADO MCP tool '$Tool' returned an empty result."
        }
        $toolResult = $resultProperty.Value
        $isErrorProperty = $toolResult.PSObject.Properties['isError']
        if ($isErrorProperty -and $isErrorProperty.Value) {
            $msg = ''
            $contentProperty = $toolResult.PSObject.Properties['content']
            if ($contentProperty -and $contentProperty.Value) {
                $msg = (@($contentProperty.Value) | ForEach-Object { [string]$_.text }) -join "`n"
            }
            throw "ADO MCP tool '$Tool' returned an error: $msg"
        }
        return $toolResult
    }

    function ConvertFrom-AdoMcpToolResult($result) {
        if ($null -eq $result) { throw 'ADO MCP returned no result.' }
        $structured = $result.PSObject.Properties['structuredContent']
        if ($structured -and $null -ne $structured.Value) { return $structured.Value }
        $content = @(Get-ConfigValue $result 'content' @())
        foreach ($block in $content) {
            $text = [string](Get-ConfigValue $block 'text' '')
            if ((Get-ConfigValue $block 'type') -eq 'text' -and $text) {
                try { return ($text | ConvertFrom-Json -Depth 20 -ErrorAction Stop) }
                catch { throw "ADO MCP text result is not valid JSON: $($_.Exception.Message)" }
            }
        }
        throw 'ADO MCP returned neither structured data nor JSON text.'
    }

    function Invoke-AdoOperation {
        param(
            [Parameter(Mandatory)][scriptblock]$McpBlock,
            [string]$OperationName = 'ado'
        )
        try {
            return (& $McpBlock)
        } catch {
            $message = $_.Exception.Message
            Stop-AdoMcpServer
            throw "ADO MCP $OperationName failed: $message"
        }
    }

function Get-FrontierProviderInfo {
    $providerResolution = Get-FrontierProviderResolution
    $provider = $providerResolution.name
    $configuredAdapters = Get-FrontierConfiguredAdapters
    return [PSCustomObject]@{
        name = $provider
        source = $providerResolution.source
        inferred = $providerResolution.inferred
        warning = $providerResolution.warning
        adapters = $configuredAdapters
        readyUsesExplicitReadyState = ($provider -eq 'local')
        validationHost = if ($provider -eq 'github') { 'github-actions' } elseif ($provider -eq 'ado') { 'azure-pipelines' } else { 'local' }
    }
}
