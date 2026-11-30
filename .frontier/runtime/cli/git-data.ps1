# Frontier CLI module 'git-data': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

function Get-PersistenceMode {
    $cfg = Get-FrontierConfig
    if ($cfg -is [hashtable]) {
        if ($cfg.ContainsKey('persistence') -and $null -ne $cfg['persistence']) { return $cfg['persistence'] }
        return 'file'
    }
    $p = $cfg.PSObject.Properties['persistence']
    if ($p) { return $p.Value }
    return 'file'
}

function Test-GitDataBranch {
    try {
        $null = & git -C $Script:ROOT rev-parse --verify "refs/heads/$Script:DATA_BRANCH" 2>$null
        return $LASTEXITCODE -eq 0
    } catch { return $false }
}

function Initialize-GitDataBranch {
    if (Test-GitDataBranch) { return }
    try {
        $commitHash = (& git -C $Script:ROOT commit-tree $Script:EMPTY_TREE_HASH -m 'Initialize agentx data branch' 2>$null).Trim()
        & git -C $Script:ROOT update-ref "refs/heads/$Script:DATA_BRANCH" $commitHash 2>$null
    } catch {
        throw "Failed to initialize Git data branch: $_"
    }
}

function Read-GitFile([string]$filePath) {
    $normalized = $filePath -replace '\\', '/'
    try {
        $content = & git -C $Script:ROOT show "${Script:DATA_BRANCH}:${normalized}" 2>$null
        if ($LASTEXITCODE -ne 0) { return $null }
        return ($content -join "`n")
    } catch { return $null }
}

function Read-GitJson([string]$filePath) {
    $raw = Read-GitFile $filePath
    if (-not $raw) { return $null }
    try { return $raw | ConvertFrom-Json } catch { return $null }
}

function Write-GitFiles([array]$entries, [string]$message) {
    Initialize-GitDataBranch
    $gitDir = (& git -C $Script:ROOT rev-parse --git-dir 2>$null).Trim()
    if (-not [System.IO.Path]::IsPathRooted($gitDir)) {
        $gitDir = Join-Path $Script:ROOT $gitDir
    }
    $rand = [System.IO.Path]::GetRandomFileName() -replace '\.', ''
    $tmpIndex = Join-Path $gitDir "agentx-tmp-index-$rand"
    $savedIndex = $env:GIT_INDEX_FILE

    try {
        $env:GIT_INDEX_FILE = $tmpIndex

        # Read current tree into temp index
        if (Test-GitDataBranch) {
            & git -C $Script:ROOT read-tree $Script:DATA_BRANCH 2>$null
        }

        # Hash each file and add to temp index
        foreach ($entry in $entries) {
            $normalized = $entry.filePath -replace '\\', '/'
            $blobHash = ($entry.content | & git -C $Script:ROOT hash-object -w --stdin 2>$null).Trim()
            & git -C $Script:ROOT update-index --add --cacheinfo "100644,$blobHash,$normalized" 2>$null
        }

        # Write tree from temp index
        $treeHash = (& git -C $Script:ROOT write-tree 2>$null).Trim()

        # Get parent commit
        $parentArgs = @()
        try {
            $parent = (& git -C $Script:ROOT rev-parse $Script:DATA_BRANCH 2>$null).Trim()
            if ($parent) { $parentArgs = @('-p', $parent) }
        } catch { Write-Verbose "No existing data branch parent: $_" }

        $commitHash = (& git -C $Script:ROOT commit-tree $treeHash @parentArgs -m $message 2>$null).Trim()

        # Update branch ref
        & git -C $Script:ROOT update-ref "refs/heads/$Script:DATA_BRANCH" $commitHash 2>$null

        return $commitHash
    } finally {
        if ($savedIndex) { $env:GIT_INDEX_FILE = $savedIndex }
        else { Remove-Item Env:GIT_INDEX_FILE -ErrorAction SilentlyContinue }
        Remove-Item $tmpIndex -Force -ErrorAction SilentlyContinue
    }
}

function Write-GitFile([string]$filePath, [string]$content, [string]$message) {
    return Write-GitFiles @(@{ filePath = $filePath; content = $content }) $message
}

function Write-GitJson([string]$filePath, $data, [string]$message) {
    $json = ($data | ConvertTo-Json -Depth 10) + "`n"
    return Write-GitFile $filePath $json $message
}

function Remove-GitFile([string]$filePath, [string]$message) {
    if (-not (Test-GitDataBranch)) { return $null }
    $gitDir = (& git -C $Script:ROOT rev-parse --git-dir 2>$null).Trim()
    if (-not [System.IO.Path]::IsPathRooted($gitDir)) {
        $gitDir = Join-Path $Script:ROOT $gitDir
    }
    $rand = [System.IO.Path]::GetRandomFileName() -replace '\.', ''
    $tmpIndex = Join-Path $gitDir "agentx-tmp-index-$rand"
    $savedIndex = $env:GIT_INDEX_FILE

    try {
        $env:GIT_INDEX_FILE = $tmpIndex
        & git -C $Script:ROOT read-tree $Script:DATA_BRANCH 2>$null
        $normalized = $filePath -replace '\\', '/'
        & git -C $Script:ROOT update-index --force-remove $normalized 2>$null
        $treeHash = (& git -C $Script:ROOT write-tree 2>$null).Trim()
        $parent = (& git -C $Script:ROOT rev-parse $Script:DATA_BRANCH 2>$null).Trim()
        $commitHash = (& git -C $Script:ROOT commit-tree $treeHash -p $parent -m $message 2>$null).Trim()
        & git -C $Script:ROOT update-ref "refs/heads/$Script:DATA_BRANCH" $commitHash 2>$null
        return $commitHash
    } finally {
        if ($savedIndex) { $env:GIT_INDEX_FILE = $savedIndex }
        else { Remove-Item Env:GIT_INDEX_FILE -ErrorAction SilentlyContinue }
        Remove-Item $tmpIndex -Force -ErrorAction SilentlyContinue
    }
}

function Get-GitFileList([string]$dirPath) {
    $normalized = ($dirPath -replace '\\', '/').TrimEnd('/')
    if ($normalized) { $normalized += '/' }
    try {
        $output = & git -C $Script:ROOT ls-tree --name-only "${Script:DATA_BRANCH}" $normalized 2>$null
        if ($LASTEXITCODE -ne 0) { return @() }
        return @($output | Where-Object { $_ } | ForEach-Object {
            if ($_.StartsWith($normalized)) { $_.Substring($normalized.Length) } else { $_ }
        })
    } catch { return @() }
}

# ---------------------------------------------------------------------------
# Git Sync: Push/pull the data branch to/from remote
# ---------------------------------------------------------------------------

function Invoke-GitSyncCmd {
    $action = if ($Script:SubArgs.Count -gt 0) { $Script:SubArgs[0] } else { 'status' }
    switch ($action) {
        'push' {
            if (-not (Test-GitDataBranch)) { Write-CliOutput "$($C.y)No data branch to push.$($C.n)"; return }
            try {
                & git -C $Script:ROOT push origin "${Script:DATA_BRANCH}:${Script:DATA_BRANCH}" 2>&1
                Write-CliOutput "$($C.g)  Pushed data branch to origin.$($C.n)"
            } catch {
                Write-CliOutput "$($C.r)  Push failed: $_$($C.n)"
            }
        }
        'pull' {
            try {
                & git -C $Script:ROOT fetch origin "${Script:DATA_BRANCH}:${Script:DATA_BRANCH}" 2>&1
                Write-CliOutput "$($C.g)  Pulled data branch from origin.$($C.n)"
            } catch {
                Write-CliOutput "$($C.r)  Pull failed: $_$($C.n)"
            }
        }
        default {
            Write-CliOutput "`n$($C.c)  Git Data Sync$($C.n)"
            Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"
            $persistence = Get-PersistenceMode
            Write-CliOutput "  Persistence mode: $persistence"
            if (Test-GitDataBranch) {
                $lastCommit = (& git -C $Script:ROOT log -1 --format='%h %s (%ar)' $Script:DATA_BRANCH 2>$null)
                if ($lastCommit) { Write-CliOutput "  Branch: $Script:DATA_BRANCH" ; Write-CliOutput "  Last commit: $lastCommit" }
            } else {
                Write-CliOutput "  No data branch found. Run 'frontier config set persistence git' to enable."
            }
            Write-CliOutput "`n  Usage: frontier git-sync [push|pull]`n"
        }
    }
}

function Invoke-BacklogSyncCmd {
    $target = if ($Script:SubArgs.Count -gt 0 -and -not $Script:SubArgs[0].StartsWith('-')) { $Script:SubArgs[0] } else { 'github' }
    $force = Test-Flag @('--force', '-f')

    switch ($target.ToLowerInvariant()) {
        'github' {
            $repo = Get-GitHubRepoSlug
            if ([string]::IsNullOrWhiteSpace($repo)) {
                Write-CliOutput 'Error: No GitHub repo configured or detected from origin.'
                exit 1
            }
            if (-not (Test-GitHubCliAuthenticated)) {
                Write-CliOutput 'Error: GitHub CLI authentication is required to sync backlog to GitHub.'
                exit 1
            }
            Sync-LocalBacklogToGitHubIfNeeded -Repo $repo -Reason 'manual backlog sync request' -Force:$force
            if (-not $Script:JsonOutput) {
                Write-CliOutput "$($C.g)  GitHub backlog sync completed for $repo.$($C.n)"
            }
        }
        default {
            Write-CliOutput "Usage: frontier backlog-sync [github] [--force]"
            exit 1
        }
    }
}

function Invoke-Shell([string]$cmd) {
    try {
        $result = & $env:COMSPEC /c $cmd 2>$null
        if ($IsLinux -or $IsMacOS) {
            $result = bash -c $cmd 2>$null
        }
        return ($result -join "`n").Trim()
    } catch { return '' }
}
