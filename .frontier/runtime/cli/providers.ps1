# Frontier CLI module 'providers': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

function Get-HarnessEnforcementProfile($cfg, [string]$override = '') {
    $rawValue = if (-not [string]::IsNullOrWhiteSpace($override)) {
        $override
    } else {
        $nested = Get-NestedConfigValue $cfg 'harness' 'enforcementProfile'
        if ($null -ne $nested -and -not [string]::IsNullOrWhiteSpace([string]$nested)) {
            [string]$nested
        } else {
            [string](Get-ConfigValue $cfg 'harnessEnforcementProfile' 'balanced')
        }
    }

    switch ($rawValue.Trim().ToLowerInvariant()) {
        'strict' { return 'strict' }
        'balanced' { return 'balanced' }
        'standard' { return 'balanced' }
        'default' { return 'balanced' }
        'advisory' { return 'advisory' }
        'off' { return 'off' }
        'disabled' { return 'off' }
        'none' { return 'off' }
        'false' { return 'off' }
        'true' { return 'balanced' }
        default { return 'balanced' }
    }
}

function Get-HarnessDisabledChecks($cfg, [string[]]$overrides = @()) {
    $rawValues = @()
    if ($overrides.Count -gt 0) {
        $rawValues += $overrides
    } else {
        $nested = Get-NestedConfigValue $cfg 'harness' 'disabledChecks'
        if ($null -ne $nested) {
            $rawValues += @(ConvertTo-StringArray $nested)
        } else {
            $rawValues += @(ConvertTo-StringArray (Get-ConfigValue $cfg 'harnessDisabledChecks' @()))
        }
    }

    return @(
        $rawValues |
            ForEach-Object { ([string]$_).Trim().ToLowerInvariant() } |
            Where-Object { -not [string]::IsNullOrWhiteSpace($_) } |
            Select-Object -Unique |
            Sort-Object
    )
}

function Initialize-FrontierAdapters($cfg) {
    $adapters = Get-ConfigValue $cfg 'adapters'
    if ($adapters) { return $adapters }

    $adapters = @{}
    Set-ConfigValue $cfg 'adapters' $adapters
    return $adapters
}

function Get-FrontierAdapterValue($cfg, [string]$adapterName, [string]$name, $default = $null) {
    $adapters = Get-ConfigValue $cfg 'adapters'
    if (-not $adapters) { return $default }

    $adapter = Get-ConfigValue $adapters $adapterName
    if (-not $adapter) { return $default }

    return Get-ConfigValue $adapter $name $default
}

function Set-FrontierAdapterValue($cfg, [string]$adapterName, [string]$name, $value) {
    $adapters = Initialize-FrontierAdapters $cfg
    $adapter = Get-ConfigValue $adapters $adapterName
    if (-not $adapter) {
        $adapter = @{}
        Set-ConfigValue $adapters $adapterName $adapter
    }

    Set-ConfigValue $adapter $name $value
}

function Get-FrontierConfiguredAdapters {
    $cfg = Get-FrontierConfig
    $configured = @()

    $githubRepo = [string](Get-FrontierAdapterValue $cfg 'github' 'repo' '')
    if ([string]::IsNullOrWhiteSpace($githubRepo)) {
        $githubRepo = [string](Get-ConfigValue $cfg 'repo' '')
    }
    if (-not [string]::IsNullOrWhiteSpace($githubRepo)) {
        $configured += 'github'
    }

    $adoOrg = [string](Get-FrontierAdapterValue $cfg 'ado' 'organization' '')
    if ([string]::IsNullOrWhiteSpace($adoOrg)) {
        $adoOrg = [string](Get-ConfigValue $cfg 'organization' '')
    }
    $adoProject = [string](Get-FrontierAdapterValue $cfg 'ado' 'project' '')
    if ([string]::IsNullOrWhiteSpace($adoProject)) {
        $adoProject = [string](Get-ConfigValue $cfg 'project' '')
    }
    if (-not [string]::IsNullOrWhiteSpace($adoOrg) -and -not [string]::IsNullOrWhiteSpace($adoProject)) {
        $configured += 'ado'
    }

    return @($configured | Sort-Object -Unique)
}

function Resolve-FrontierProviderName([string]$value) {
    $normalized = if ($value) { $value.Trim().ToLowerInvariant() } else { 'local' }
    switch ($normalized) {
        'github' { return 'github' }
        'ado' { return 'ado' }
        'azure-devops' { return 'ado' }
        'azure_devops' { return 'ado' }
        'local' { return 'local' }
        default { return 'local' }
    }
}

function Get-FrontierProvider {
    return (Get-FrontierProviderResolution).name
}

function Get-FrontierMode { return Get-FrontierProvider }

function Get-AdoOrganizationUrl {
    $cfg = Get-FrontierConfig
    $organization = [string](Get-ConfigValue $cfg 'organization' '')
    if ([string]::IsNullOrWhiteSpace($organization)) {
        $organization = [string](Get-FrontierAdapterValue $cfg 'ado' 'organization' '')
    }
    if ([string]::IsNullOrWhiteSpace($organization)) { return '' }
    if ($organization -match '^https?://') { return $organization.TrimEnd('/') }
    return "https://dev.azure.com/$($organization.Trim('/'))"
}

function Get-AdoProjectName {
    $cfg = Get-FrontierConfig
    $project = [string](Get-ConfigValue $cfg 'project' '')
    if ([string]::IsNullOrWhiteSpace($project)) {
        $project = [string](Get-FrontierAdapterValue $cfg 'ado' 'project' '')
    }
    return $project
}

function Test-CommandAvailable([string]$commandName) {
    try {
        $null = Get-Command $commandName -ErrorAction Stop
        return $true
    } catch {
        return $false
    }
}

function Test-InteractiveConsole {
    try {
        return -not [Console]::IsInputRedirected
    } catch {
        return $false
    }
}

function Test-GitHubCliAuthenticated {
    if (-not (Test-CommandAvailable 'gh')) { return $false }
    try {
        $null = & gh auth status 2>$null
        $exitCode = if (Test-Path variable:LASTEXITCODE) { $LASTEXITCODE } else { 0 }
        return $exitCode -eq 0
    } catch {
        return $false
    }
}

function Save-InferredProvider([string]$provider, [string]$reason, [string]$repo = '') {
    if ($Script:ProviderInferencePrompted) { return }
    $Script:ProviderInferencePrompted = $true

    try {
        Invoke-WithJsonLock $Script:CONFIG_FILE 'cli' {
            $cfg = Get-FrontierConfig
            Set-ConfigValue $cfg 'provider' $provider
            Set-ConfigValue $cfg 'integration' $provider
            Set-ConfigValue $cfg 'mode' $provider
            if ($provider -eq 'github' -and -not [string]::IsNullOrWhiteSpace($repo)) {
                Set-ConfigValue $cfg 'repo' $repo
            }
            Write-JsonFile $Script:CONFIG_FILE $cfg
        }
        if (-not $Script:JsonOutput) {
            Write-CliOutput "$($C.y)  [WARN] Auto-switched provider to '$provider' because $reason.$($C.n)"
        }
        if ($provider -eq 'github' -and -not [string]::IsNullOrWhiteSpace($repo)) {
            Sync-LocalBacklogToGitHubIfNeeded -Repo $repo -Reason $reason
        }
    } catch {
        if (-not $Script:JsonOutput) {
            Write-CliOutput "$($C.y)  [WARN] Failed to persist inferred provider '$provider': $_$($C.n)"
        }
    }
}

function Get-FrontierProviderResolution {
    $cfg = Get-FrontierConfig
    $provider = Get-ConfigValue $cfg 'provider'
    $integration = Get-ConfigValue $cfg 'integration'
    $mode = Get-ConfigValue $cfg 'mode'

    if ($provider) {
        $resolved = Resolve-FrontierProviderName "$provider"
        if ($resolved -eq 'github') {
            $repoSlug = Get-GitHubRepoSlug
            if (-not [string]::IsNullOrWhiteSpace($repoSlug) -and (Test-GitHubCliAuthenticated)) {
                Sync-LocalBacklogToGitHubIfNeeded -Repo $repoSlug -Reason 'GitHub provider is configured'
            }
        }
        return [PSCustomObject]@{ name = $resolved; source = 'provider'; inferred = $false; warning = '' }
    }

    if ($integration) {
        $resolved = Resolve-FrontierProviderName "$integration"
        if ($resolved -eq 'github') {
            $repoSlug = Get-GitHubRepoSlug
            if (-not [string]::IsNullOrWhiteSpace($repoSlug) -and (Test-GitHubCliAuthenticated)) {
                Sync-LocalBacklogToGitHubIfNeeded -Repo $repoSlug -Reason 'GitHub integration is configured'
            }
        }
        return [PSCustomObject]@{ name = $resolved; source = 'integration'; inferred = $false; warning = '' }
    }

    $resolved = Resolve-FrontierProviderName "$mode"
    return [PSCustomObject]@{ name = $resolved; source = 'mode'; inferred = $false; warning = '' }
}
