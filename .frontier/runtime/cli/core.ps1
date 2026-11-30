# Frontier CLI module 'core': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

# Write-CliOutput: thin wrapper over Write-Information so PSAvoidUsingWriteHost
# does not flag every console output line in this CLI script.
# -NoNewline uses [Console]::Write for interactive prompts (e.g. Read-Host pairs).


function Write-CliOutput {
    param([string]$Message = '', [switch]$NoNewline)
    if ($NoNewline) {
        [Console]::Write($Message)
    } else {
        Write-Information $Message -InformationAction Continue
    }
}

function Get-FrontierEnvironmentValue([string]$Name) {
    return [string][Environment]::GetEnvironmentVariable("FRONTIER_$Name")
}

function Read-JsonFile([string]$p) {
    if (-not (Test-Path $p)) { return $null }
    try { return Get-Content $p -Raw -Encoding utf8 | ConvertFrom-Json } catch { return $null }
}

function Write-JsonFile([string]$p, $data) {
    $parentDir = Split-Path $p -Parent
    if (-not (Test-Path $parentDir)) { New-Item -ItemType Directory -Path $parentDir -Force | Out-Null }
    $data | ConvertTo-Json -Depth 10 | Set-Content $p -Encoding utf8 -NoNewline
    # Ensure trailing newline
    Add-Content $p -Value '' -NoNewline:$false
}

function Resolve-FrontierRuntimeScript([string]$RelativePath) {
    foreach ($basePath in @($Script:ROOT, $Script:INSTALL_ROOT) | Select-Object -Unique) {
        $candidate = Join-Path $basePath $RelativePath
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            return $candidate
        }
    }
    return $null
}

# ---------------------------------------------------------------------------
# File locking helpers (cross-process atomic JSON writes)
# ---------------------------------------------------------------------------

<#
  Acquire an exclusive .lock file for a given JSON path.
  Returns $true on success, $false on timeout.
#>
function Lock-JsonFile([string]$jsonPath, [string]$agent = 'cli') {
    $lockPath = $jsonPath + '.lock'
    $maxRetries = 5
    $delayMs = 200
    $staleSecs = 30

    for ($i = 0; $i -lt $maxRetries; $i++) {
        if (Test-Path $lockPath) {
            try {
                $lockData = Get-Content $lockPath -Raw -Encoding utf8 | ConvertFrom-Json
                $created = [datetime]$lockData.created
                if (([datetime]::UtcNow - $created).TotalSeconds -gt $staleSecs) {
                    Remove-Item $lockPath -Force -ErrorAction SilentlyContinue
                } else {
                    Start-Sleep -Milliseconds ([int]($delayMs * [Math]::Pow(1.5, $i)))
                    continue
                }
            } catch {
                Remove-Item $lockPath -Force -ErrorAction SilentlyContinue
            }
        }

        try {
            $stream = [System.IO.File]::Open($lockPath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
            $payloadObject = @{
                agent = $agent
                created = [datetime]::UtcNow.ToString('o')
            }
            $payload = $payloadObject | ConvertTo-Json -Compress
            $bytes = [System.Text.Encoding]::UTF8.GetBytes($payload)
            $stream.Write($bytes, 0, $bytes.Length)
            $stream.Dispose()
            return $true
        } catch [System.IO.IOException] {
            Start-Sleep -Milliseconds ([int]($delayMs * [Math]::Pow(1.5, $i)))
        }
    }

    return $false
}

<#
.SYNOPSIS
  Release the .lock file for a given JSON path.
#>
function Unlock-JsonFile([string]$jsonPath) {
    $lockPath = $jsonPath + '.lock'
    Remove-Item $lockPath -Force -ErrorAction SilentlyContinue
}

<#
.SYNOPSIS
  Run a script block with an exclusive lock on $jsonPath.
  Automatically releases on success or error.
#>
function Invoke-WithJsonLock([string]$jsonPath, [string]$agent = 'cli', [scriptblock]$fn) {
    $acquired = Lock-JsonFile $jsonPath $agent
    if (-not $acquired) { throw "Lock timeout for '$jsonPath'" }
    try {
        & $fn
    } finally {
        Unlock-JsonFile $jsonPath
    }
}

function Get-Timestamp { return (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ') }

function Get-AgentDefinitionDirectories {
    return @(
        (Join-Path $Script:ROOT '.github' 'agents'),
        (Join-Path $Script:FRONTIER_STATE_DIR 'runtime' 'agents'),
        (Join-Path $Script:INSTALL_ROOT '.github' 'agents')
    )
}

function Get-AgentDefinitionFiles([switch]$IncludeInternal) {
    $files = @{}
    foreach ($agentsDir in (Get-AgentDefinitionDirectories)) {
        if (Test-Path $agentsDir) {
            foreach ($file in (Get-ChildItem $agentsDir -Filter '*.agent.md' -File -ErrorAction SilentlyContinue)) {
                $files[$file.Name] = $file.FullName
            }
        }

        if ($IncludeInternal) {
            $internalDir = Join-Path $agentsDir 'internal'
            if (Test-Path $internalDir) {
                foreach ($file in (Get-ChildItem $internalDir -Filter '*.agent.md' -File -ErrorAction SilentlyContinue)) {
                    $files[$file.Name] = $file.FullName
                }
            }
        }
    }

    return @($files.Values | Sort-Object)
}

function Resolve-AgentDefinitionFile([string]$agentName) {
    $fileName = if ($agentName -like '*.agent.md') { $agentName } else { "$agentName.agent.md" }
    foreach ($agentsDir in (Get-AgentDefinitionDirectories)) {
        foreach ($candidate in @(
            (Join-Path $agentsDir $fileName),
            (Join-Path $agentsDir 'internal' $fileName)
        )) {
            if (Test-Path $candidate) {
                return $candidate
            }
        }
    }

    return $null
}

function Get-ConfigValue($cfg, [string]$name, $default = $null) {
    if ($cfg -is [hashtable]) {
        if ($cfg.ContainsKey($name)) { return $cfg[$name] }
        return $default
    }

    if ($null -eq $cfg) { return $default }
    $prop = $cfg.PSObject.Properties[$name]
    if ($prop) { return $prop.Value }
    return $default
}

function Set-ConfigValue($cfg, [string]$name, $value) {
    if ($cfg -is [hashtable]) {
        $cfg[$name] = $value
        return
    }

    $cfg | Add-Member -NotePropertyName $name -NotePropertyValue $value -Force
}

function Get-FrontierConfig {
    $cfg = Read-JsonFile $Script:CONFIG_FILE
    if (-not $cfg) { return @{ provider = 'local'; mode = 'local' } }
    return $cfg
}

function Get-NestedConfigValue($cfg, [string]$parentName, [string]$childName, $default = $null) {
    $parent = Get-ConfigValue $cfg $parentName
    if ($null -eq $parent) { return $default }
    return Get-ConfigValue $parent $childName $default
}

function Get-Flag([string[]]$flags, [string]$default = '') {
    for ($i = 0; $i -lt $Script:SubArgs.Count; $i++) {
        if ($flags -contains $Script:SubArgs[$i] -and ($i + 1) -lt $Script:SubArgs.Count) {
            return $Script:SubArgs[$i + 1]
        }
    }
    return $default
}

function Get-JoinedFlagValue([string[]]$flags) {
    # Every occurrence counts, and an unquoted PowerShell list such as a=1,b=2 arrives as an array.
    # Keep empty trailing occurrences so count validation rejects incomplete repeated flags.
    $values = for ($i = 0; $i -lt $Script:SubArgs.Count; $i++) {
        if ($flags -contains $Script:SubArgs[$i]) {
            if (($i + 1) -lt $Script:SubArgs.Count) { @($Script:SubArgs[$i + 1]) -join ',' }
            else { '' }
        }
    }
    return @($values) -join ','
}

function Get-DecodedFlag([string[]]$plainFlags, [string[]]$encodedFlags, [string]$default = '') {
    $encoded = Get-Flag $encodedFlags
    if (-not [string]::IsNullOrWhiteSpace($encoded)) {
        try {
            return [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($encoded))
        } catch {
            throw "Invalid base64 value provided for $($encodedFlags -join '/')."
        }
    }

    return Get-Flag $plainFlags $default
}

function Test-Flag([string[]]$flags) {
    return @($Script:SubArgs | Where-Object { $flags -contains $_ }).Count -gt 0
}
