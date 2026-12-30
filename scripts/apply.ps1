<#
.SYNOPSIS
    Applies project-level configs from this Setup repo to a target project.
    Existing files are never overwritten unless -Force is given.

.PARAMETER TargetPath
    Path to the target project directory.

.PARAMETER Stack
    Stack filter: node | python | dotnet | * (default: *)

.PARAMETER Full
    Also copy agents, skills, prompts and tool configs into the project, for teams and the
    Copilot cloud agent. Not needed on your own machine after running install.ps1.

.PARAMETER CI
    Also add the GitHub Actions CI workflow for the stack.

.PARAMETER Starter
    Also add starter code and tooling for node or python. Used by new-project.ps1.

.PARAMETER Force
    Overwrite files that already exist and differ. JSON settings files are still merged.

.PARAMETER DryRun
    Preview what would be applied without making any changes.

.PARAMETER Backup
    Create .bak copies of files before changing them.

.EXAMPLE
    .\apply.ps1 -TargetPath "C:\Projects\MyApp" -Stack node
    .\apply.ps1 -TargetPath "C:\Projects\MyApp" -Stack python -DryRun
    .\apply.ps1 -TargetPath "C:\Projects\MyApp" -Stack dotnet -CI -Full
#>
param(
    [Parameter(Mandatory)]
    [string]$TargetPath,

    [ValidateSet("node", "python", "dotnet", "*")]
    [string]$Stack = "*",

    [switch]$Full,
    [switch]$CI,
    [switch]$Starter,
    [switch]$Force,
    [switch]$DryRun,
    [switch]$Backup
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

. "$PSScriptRoot\lib.ps1"
$repoRoot = Split-Path $PSScriptRoot -Parent

# ── Helpers ───────────────────────────────────────────────────────────────────

# Removes "// ── [stack: x]" sections that belong to other stacks. A section ends at the
# next tag line; repeating the current tag closes it.
function Select-Stack ([string]$Text) {
    if ($Stack -eq "*") { return $Text }
    $current = $null
    $lines = foreach ($line in $Text -split "\r?\n") {
        if ($line -match '^\s*// ── \[stack: (\w+)\]') {
            $current = if ($current -eq $Matches[1]) { $null } else { $Matches[1] }
            continue
        }
        if (-not $current -or $current -eq $Stack) { $line }
    }
    return ($lines -join "`n") -replace ',(\s*[}\]])', '$1'
}

# Adds keys and array items that are missing from $Target. Existing values always win.
function Add-Missing ([hashtable]$Target, [hashtable]$Source) {
    $changed = $false
    foreach ($key in $Source.Keys) {
        if (-not $Target.ContainsKey($key)) {
            $Target[$key] = $Source[$key]
            $changed = $true
        } elseif ($Target[$key] -is [hashtable] -and $Source[$key] -is [hashtable]) {
            if (Add-Missing $Target[$key] $Source[$key]) { $changed = $true }
        } elseif ($Target[$key] -is [array] -and $Source[$key] -is [array]) {
            $new = @($Source[$key] | Where-Object { $_ -notin $Target[$key] })
            if ($new.Count -gt 0) {
                $Target[$key] = @($Target[$key]) + $new
                $changed = $true
            }
        }
    }
    return $changed
}

function Merge-Json ([string]$Source, [string]$Destination, [string]$Label) {
    $incomingText = Select-Stack (Get-Content $Source -Raw)
    if (-not (Test-Path $Destination)) {
        Install-Content (ConvertTo-Utf8Bytes $incomingText) $Destination $Label -DryRun:$DryRun
        return
    }
    try {
        $existing = Read-Jsonc $Destination
        $incoming = $incomingText | ConvertFrom-Json -AsHashtable -Depth 20
    } catch {
        Write-Problem "Cannot parse $Label — left untouched"
        return
    }
    if (-not (Add-Missing $existing $incoming)) { $script:stats.Unchanged++; return }
    if ($DryRun) {
        Write-Step "→" "would merge  $Label" "DarkCyan"
    } else {
        # Rewriting drops comments, so always keep the original.
        Copy-Item $Destination "$Destination.bak" -Force
        $existing | ConvertTo-Json -Depth 20 | Set-Content $Destination -Encoding utf8NoBOM
        Write-Step "✔" "merge  $Label (original saved as .bak)" "Green"
    }
    $script:stats.Updated++
}

function Install-GitHook ([string]$Source, [string]$Name) {
    if (-not (Test-Path (Join-Path $TargetPath ".git"))) {
        Write-Problem "Not a git repo — skipped git hook: $Name"
        return
    }
    $customPath = git -C $TargetPath config core.hooksPath
    if ($customPath) {
        Write-Problem "core.hooksPath is '$customPath' — skipped git hook: $Name"
        return
    }
    $hooksDir = git -C $TargetPath rev-parse --git-path hooks
    if (-not [System.IO.Path]::IsPathRooted($hooksDir)) { $hooksDir = Join-Path $TargetPath $hooksDir }
    $destination = Join-Path $hooksDir $Name
    $text = [System.IO.File]::ReadAllText($Source) -replace "`r`n", "`n"
    Install-Content (ConvertTo-Utf8Bytes $text) $destination ".git/hooks/$Name" -DryRun:$DryRun -Force:$Force -Backup:$Backup
    if (-not $IsWindows -and -not $DryRun) { chmod +x $destination }
}

# ── Pre-flight ────────────────────────────────────────────────────────────────

if (-not (Test-Path $TargetPath -PathType Container)) {
    Write-Error "Target path does not exist: $TargetPath"
}
$TargetPath = Convert-Path $TargetPath

$manifest = Read-Jsonc "$PSScriptRoot\manifest.json"

Write-Host ""
if ($DryRun) { Write-Host "  [DRY RUN] No changes will be made.`n" -ForegroundColor Yellow }
Write-Host "  Target : " -NoNewline; Write-Host $TargetPath -ForegroundColor Cyan
Write-Host "  Stack  : $Stack`n"

# ── Apply entries ─────────────────────────────────────────────────────────────

foreach ($entry in $manifest.entries) {
    $stacks = $entry.stacks
    if (-not ($stacks -is [string] -and $stacks -eq "*") -and $stacks -notcontains $Stack) { continue }
    if ($entry.ContainsKey("set")) {
        if ($entry.set -eq "full" -and -not $Full) { continue }
        if ($entry.set -eq "ci" -and -not $CI) { continue }
        if ($entry.set -eq "starter" -and -not $Starter) { continue }
    }

    $src = Join-Path $repoRoot $entry.source
    $dst = Join-Path $TargetPath $entry.destination

    if (-not (Test-Path $src)) {
        Write-Problem "Missing source, skipping : $($entry.source)"
        continue
    }

    switch ($entry.mode) {
        "copy" {
            if (Test-Path $src -PathType Container) {
                foreach ($file in Get-ChildItem $src -Recurse -File -Force) {
                    $relative = [System.IO.Path]::GetRelativePath((Convert-Path $src), $file.FullName)
                    $bytes = [System.IO.File]::ReadAllBytes($file.FullName)
                    if ($entry.ContainsKey("set") -and $entry.set -eq "starter") {
                        # The suffix stops editors treating the kit's copy as a live project file.
                        $relative = $relative -replace '\.template$', ''
                        # Formatters expect LF, whatever line endings this repo was cloned with.
                        $bytes = ConvertTo-Utf8Bytes ([System.IO.File]::ReadAllText($file.FullName) -replace "`r`n", "`n")
                    }
                    $label = [System.IO.Path]::Join($entry.destination, $relative) -replace '\\', '/' -replace '^\./', ''
                    Install-Content $bytes (Join-Path $dst $relative) `
                        $label -DryRun:$DryRun -Force:$Force -Backup:$Backup
                }
            } else {
                $bytes = if ($entry.ContainsKey("filterStack")) {
                    ConvertTo-Utf8Bytes (Select-Stack (Get-Content $src -Raw))
                } else {
                    [System.IO.File]::ReadAllBytes($src)
                }
                Install-Content $bytes $dst $entry.destination -DryRun:$DryRun -Force:$Force -Backup:$Backup
            }
        }
        "merge" { Merge-Json $src $dst $entry.destination }
        "hook"  { Install-GitHook $src (Split-Path $entry.destination -Leaf) }
        default { Write-Problem "Unknown mode '$($entry.mode)' for $($entry.source)" }
    }
}

Write-Summary -DryRun:$DryRun
