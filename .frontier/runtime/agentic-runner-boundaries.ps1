# Boundary enforcement: part of agentic-runner.ps1, dot-sourced in order by it.

# ---------------------------------------------------------------------------
# Boundary Enforcement (prevents agents from modifying unauthorized paths)
# ---------------------------------------------------------------------------
# Mirrors the TypeScript boundaryHook.ts behavior:
#   - Parses canModify / cannotModify globs from agent definition
#   - Blocks file_write and file_edit calls targeting unauthorized paths
#   - Returns $true if the operation is allowed, $false if blocked
# ---------------------------------------------------------------------------

function Read-BoundaryRuleSet([hashtable]$AgentDef) {
    $canModify = @()
    $cannotModify = @()
    $canModifySpecified = $AgentDef.ContainsKey('canModify')
    $cannotModifySpecified = $AgentDef.ContainsKey('cannotModify')

    if ($AgentDef.canModify) {
        $canModify += @($AgentDef.canModify)
    }
    if ($AgentDef.cannotModify) {
        $cannotModify += @($AgentDef.cannotModify)
    }

    if ($AgentDef.body) {
        # Parse canModify from frontmatter or body
        $cmMatch = [regex]::Match($AgentDef.body, '(?s)can_modify\s*[:=]\s*\[([^\]]*)\]')
        if ($cmMatch.Success -and -not $canModifySpecified) {
            $canModifySpecified = $true
            $canModify = @($cmMatch.Groups[1].Value -replace "['""]", '' -split ',' |
                ForEach-Object { $_.Trim() } | Where-Object { $_ })
        }
        # Parse cannotModify from frontmatter or body
        $cnmMatch = [regex]::Match($AgentDef.body, '(?s)cannot_modify\s*[:=]\s*\[([^\]]*)\]')
        if ($cnmMatch.Success -and -not $cannotModifySpecified) {
            $cannotModify = @($cnmMatch.Groups[1].Value -replace "['""]", '' -split ',' |
                ForEach-Object { $_.Trim() } | Where-Object { $_ })
        }

        # Also parse from Boundaries section (markdown table or list format)
        $boundaryMatch = [regex]::Match($AgentDef.body, '(?s)## Boundaries[^\n]*\n(.*?)(?=\n## |\n---|\z)')
        if ($boundaryMatch.Success -and -not $canModifySpecified) {
            $section = $boundaryMatch.Groups[1].Value
            # Can modify patterns
            $cmLines = [regex]::Matches($section, '(?i)can modify[:\s]*([\w\s,/*.*]+)')
            foreach ($m in $cmLines) {
                $patterns = $m.Groups[1].Value -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }
                $canModify += $patterns
                $canModifySpecified = $true
            }
            # Cannot modify patterns
            $cnmLines = [regex]::Matches($section, '(?i)cannot modify[:\s]*([\w\s,/*.*]+)')
            foreach ($m in $cnmLines) {
                $patterns = $m.Groups[1].Value -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }
                if (-not $cannotModifySpecified) { $cannotModify += $patterns }
            }
        }
    }

    return @{
        canModify = @($canModify | ForEach-Object { ($_ -replace '\s+\([^()]*\)\s*$', '').Trim() })
        cannotModify = @($cannotModify | ForEach-Object { ($_ -replace '\s+\([^()]*\)\s*$', '').Trim() })
        canModifySpecified = $canModifySpecified
    }
}

function Test-BoundaryAllowed {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [Parameter(Mandatory)][hashtable]$Rules,
        [string]$WorkspaceRoot = ''
    )

    # Normalize path to relative
    $relativePath = $FilePath -replace '\\', '/'
    if ($WorkspaceRoot) {
        $wsNorm = ($WorkspaceRoot -replace '\\', '/').TrimEnd('/')
        if ($relativePath.StartsWith($wsNorm, [System.StringComparison]::OrdinalIgnoreCase)) {
            $relativePath = $relativePath.Substring($wsNorm.Length).TrimStart('/')
        }
    }

    # Check cannotModify first (deny takes precedence)
    foreach ($pattern in $Rules.cannotModify) {
        $glob = $pattern -replace '\\', '/'
        # Convert glob to regex: ** -> .*, * -> [^/]*, ? -> .
        $escaped = [regex]::Escape($glob)
        $bodyRegex = $escaped -replace '\\\*\\\*', '.*' -replace '\\\*', '[^/]*' -replace '\\\?', '.'
        $regex = '^' + $bodyRegex + '$'
        if ($relativePath -match $regex) {
            return $false
        }
    }

    # If canModify is specified, path must match at least one pattern
    if ($Rules.canModify.Count -gt 0) {
        foreach ($pattern in $Rules.canModify) {
            $glob = $pattern -replace '\\', '/'
            $escaped = [regex]::Escape($glob)
            $bodyRegex = $escaped -replace '\\\*\\\*', '.*' -replace '\\\*', '[^/]*' -replace '\\\?', '.'
            $regex = '^' + $bodyRegex + '$'
            if ($relativePath -match $regex) {
                return $true
            }
        }
        return $false  # canModify specified but no pattern matched
    }

    return -not ($Rules.ContainsKey('canModifySpecified') -and $Rules.canModifySpecified)
}
