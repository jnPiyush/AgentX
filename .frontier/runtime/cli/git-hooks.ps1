# Frontier CLI module 'git-hooks': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# HOOKS: Install git hooks
# ---------------------------------------------------------------------------

function Get-ActiveGitHooksDirectory {
    $git = Get-Command git -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $git) { return $null }

    $output = @(& $git.Source -C $Script:ROOT rev-parse --git-path hooks 2>$null)
    if ($LASTEXITCODE -ne 0 -or $output.Count -eq 0) { return $null }
    $rawPath = ([string]$output[-1]).Trim()
    if ([string]::IsNullOrWhiteSpace($rawPath)) { return $null }

    if ([System.IO.Path]::IsPathRooted($rawPath)) {
        return [System.IO.Path]::GetFullPath($rawPath)
    }
    return [System.IO.Path]::GetFullPath((Join-Path $Script:ROOT $rawPath))
}

function Get-FrontierHookSource([string]$HookName) {
    foreach ($basePath in @($Script:ROOT, $Script:INSTALL_ROOT) | Select-Object -Unique) {
        $candidate = Join-Path $basePath '.github' 'hooks' $HookName
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
    }
    return $null
}

function Invoke-HooksCmd {
    $action = if ($Script:SubArgs.Count -gt 0) { $Script:SubArgs[0] } else { 'install' }

    if ($action -eq 'install') {
        $gitHooksDir = Get-ActiveGitHooksDirectory
        if (-not $gitHooksDir) {
            Write-CliOutput "$($C.r)  [FAIL] Not a git repository or unable to resolve its active hooks path.$($C.n)"
            exit 1
        }

        $hookSources = @{}
        foreach ($hook in @('pre-commit', 'commit-msg', 'post-commit')) {
            $source = Get-FrontierHookSource -HookName $hook
            if (-not $source) {
                Write-CliOutput "$($C.r)  [FAIL] Required hook source is missing: $hook$($C.n)"
                exit 1
            }
            $hookSources[$hook] = $source
        }

        New-Item -ItemType Directory -Path $gitHooksDir -Force | Out-Null
        foreach ($hook in @('pre-commit', 'commit-msg', 'post-commit')) {
            $source = $hookSources[$hook]
            $destination = Join-Path $gitHooksDir $hook
            $sourceFullPath = [System.IO.Path]::GetFullPath($source)
            $destinationFullPath = [System.IO.Path]::GetFullPath($destination)
            $pathComparison = if ($IsWindows) { [System.StringComparison]::OrdinalIgnoreCase } else { [System.StringComparison]::Ordinal }
            if (-not $sourceFullPath.Equals($destinationFullPath, $pathComparison)) {
                Copy-Item -LiteralPath $source -Destination $destination -Force
            }
            if (-not (Test-Path -LiteralPath $destination -PathType Leaf) -or
                (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -cne (Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash) {
                Write-CliOutput "$($C.r)  [FAIL] Hook installation verification failed: $hook$($C.n)"
                exit 1
            }
            if (-not $IsWindows) {
                $executableMode = [System.IO.UnixFileMode]::UserRead -bor [System.IO.UnixFileMode]::UserWrite -bor [System.IO.UnixFileMode]::UserExecute -bor
                    [System.IO.UnixFileMode]::GroupRead -bor [System.IO.UnixFileMode]::GroupExecute -bor
                    [System.IO.UnixFileMode]::OtherRead -bor [System.IO.UnixFileMode]::OtherExecute
                [System.IO.File]::SetUnixFileMode($destination, $executableMode)
                $installedMode = [System.IO.File]::GetUnixFileMode($destination)
                $executeMask = [System.IO.UnixFileMode]::UserExecute -bor [System.IO.UnixFileMode]::GroupExecute -bor [System.IO.UnixFileMode]::OtherExecute
                if (($installedMode -band $executeMask) -ne $executeMask) {
                    Write-CliOutput "$($C.r)  [FAIL] Hook is not executable after installation: $hook$($C.n)"
                    exit 1
                }
            }
            Write-CliOutput "$($C.g)  Installed: $hook -> $gitHooksDir$($C.n)"
        }
        Write-CliOutput "$($C.g)  Git hooks installed.$($C.n)"
    }
}
