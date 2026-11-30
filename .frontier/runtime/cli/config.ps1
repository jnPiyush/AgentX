# Frontier CLI module 'config': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# CONFIG: View and update configuration
# ---------------------------------------------------------------------------

function Invoke-ConfigCmd {
    $action = if ($Script:SubArgs.Count -gt 0) { $Script:SubArgs[0] } else { 'show' }

    switch ($action) {
        'show' {
            $cfg = Get-FrontierConfig
            $providerInfo = Get-FrontierProviderInfo
            if ($Script:JsonOutput) {
                $json = [PSCustomObject]@{
                    config = $cfg
                    activeProvider = $providerInfo.name
                    providerSource = $providerInfo.source
                    providerInferred = $providerInfo.inferred
                    providerWarning = $providerInfo.warning
                    configuredAdapters = @($providerInfo.adapters)
                } | ConvertTo-Json -Depth 10
                Write-CliOutput $json
            } else {
                Write-CliOutput "$($C.c)  Frontier Configuration$($C.n)"
                Write-CliOutput "$($C.d)  -----------------------------------$($C.n)"
                $cfgKeys = if ($cfg -is [hashtable]) { $cfg.Keys } else { $cfg.PSObject.Properties }
                foreach ($key in $cfgKeys) {
                    $k = if ($key -is [string]) { $key } else { $key.Name }
                    $v = $cfg.$k
                    Write-CliOutput "  $($C.w)$k$($C.n) = $v"
                }
                Write-CliOutput "  $($C.w)activeProvider$($C.n) = $($providerInfo.name)"
                Write-CliOutput "  $($C.w)providerSource$($C.n) = $($providerInfo.source)"
                Write-CliOutput "  $($C.w)configuredAdapters$($C.n) = $(@($providerInfo.adapters) -join ', ')"
                if ($providerInfo.inferred) {
                    Write-CliOutput "$($C.y)  [WARN] $($providerInfo.warning)$($C.n)"
                }
            }
        }
        'set' {
            if ($Script:SubArgs.Count -lt 3) {
                Write-CliOutput "Usage: frontier config set <key> <value>"
                Write-CliOutput "Example: frontier config set enforceIssues true"
                return
            }
            $key = $Script:SubArgs[1]
            $rawValue = $Script:SubArgs[2]
            if ($key -eq 'executionEngine' -and $rawValue -notin @('native', 'hydrafusion')) {
                Write-CliOutput "$($C.r)  [FAIL] executionEngine must be 'native' or 'hydrafusion'.$($C.n)"
                $global:LASTEXITCODE = 1
                return
            }
            # Parse boolean and numeric values
            $value = switch -Regex ($rawValue) {
                '^true$'  { $true }
                '^false$' { $false }
                '^\d+$'   { [int]$rawValue }
                default   { $rawValue }
            }
            Invoke-WithJsonLock $Script:CONFIG_FILE 'cli' {
                $cfg = Get-FrontierConfig
                Set-ConfigValue $cfg $key $value
                Write-JsonFile $Script:CONFIG_FILE $cfg
            }
            Write-CliOutput "$($C.g)  Set $key = $value$($C.n)"
            if ($key -in @('provider', 'integration', 'mode', 'repo')) {
                $repoSlug = Get-GitHubRepoSlug
                if (-not [string]::IsNullOrWhiteSpace($repoSlug) -and (Get-FrontierProvider) -eq 'github' -and (Test-GitHubCliAuthenticated)) {
                    Sync-LocalBacklogToGitHubIfNeeded -Repo $repoSlug -Reason "config '$key' changed"
                }
            }
        }
        'get' {
            if ($Script:SubArgs.Count -lt 2) {
                Write-CliOutput "Usage: frontier config get <key>"
                return
            }
            $key = $Script:SubArgs[1]
            $cfg = Get-FrontierConfig
            $val = $cfg.$key
            if ($null -ne $val) {
                Write-CliOutput $val
            } else {
                Write-CliOutput "$($C.y)  Key '$key' not set$($C.n)"
            }
        }
        default {
            Write-CliOutput "Usage: frontier config [show|get|set]"
        }
    }
}
