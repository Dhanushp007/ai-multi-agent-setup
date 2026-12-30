<#
.SYNOPSIS
    Installs agents and skills into ~/.copilot so they work in every project on this machine,
    in both VS Code and Copilot CLI. Run once, and again after pulling updates.

.PARAMETER All
    Install every agent. By default only the core set in manifest.json is installed, because
    each agent's description is sent with requests.

.PARAMETER Instructions
    Also install the path-specific coding standards as personal instructions.

.PARAMETER Uninstall
    Remove installed files that are still identical to this repo's copy.

.PARAMETER Force
    Overwrite files that differ, for example to take updates from this repo.

.PARAMETER DryRun
    Preview without making changes.

.PARAMETER Backup
    Create .bak copies of files before overwriting them.

.PARAMETER CopilotHome
    Target directory. Defaults to $env:COPILOT_HOME, or ~/.copilot.

.EXAMPLE
    .\install.ps1
    .\install.ps1 -All -Force
    .\install.ps1 -Uninstall -All -Instructions
#>
param(
    [switch]$All,
    [switch]$Instructions,
    [switch]$Uninstall,
    [switch]$Force,
    [switch]$DryRun,
    [switch]$Backup,
    [string]$CopilotHome = $(if ($env:COPILOT_HOME) { $env:COPILOT_HOME } else { Join-Path $HOME ".copilot" })
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

. "$PSScriptRoot\lib.ps1"
$repoRoot = Split-Path $PSScriptRoot -Parent
$global   = (Read-Jsonc "$PSScriptRoot\manifest.json").global

# Uninstall considers everything this script could have installed.
$agentFiles = Get-ChildItem (Join-Path $repoRoot $global.agents) -File -Filter "*.agent.md"
if (-not $All -and -not $Uninstall) {
    $agentFiles = $agentFiles | Where-Object { ($_.Name -replace '\.agent\.md$') -in $global.coreAgents }
}

$files = @(
    $agentFiles | ForEach-Object { @{ Source = $_.FullName; Relative = "agents/$($_.Name)" } }

    $skillsRoot = Convert-Path (Join-Path $repoRoot $global.skills)
    Get-ChildItem $skillsRoot -Recurse -File | ForEach-Object {
        $relative = [System.IO.Path]::GetRelativePath($skillsRoot, $_.FullName) -replace '\\', '/'
        @{ Source = $_.FullName; Relative = "skills/$relative" }
    }

    if ($Instructions -or $Uninstall) {
        Get-ChildItem (Join-Path $repoRoot $global.instructions) -File -Filter "*.instructions.md" |
            ForEach-Object { @{ Source = $_.FullName; Relative = "instructions/$($_.Name)" } }
    }
)

Write-Host ""
if ($DryRun) { Write-Host "  [DRY RUN] No changes will be made.`n" -ForegroundColor Yellow }
Write-Host "  Target : " -NoNewline; Write-Host $CopilotHome -ForegroundColor Cyan
Write-Host ""

foreach ($file in $files) {
    $destination = Join-Path $CopilotHome $file.Relative
    $bytes = [System.IO.File]::ReadAllBytes($file.Source)

    if (-not $Uninstall) {
        Install-Content $bytes $destination $file.Relative -DryRun:$DryRun -Force:$Force -Backup:$Backup
        continue
    }

    if (-not (Test-Path -LiteralPath $destination)) { continue }
    if (-not (Test-SameBytes $bytes ([System.IO.File]::ReadAllBytes($destination)))) {
        Write-Step "=" "kept modified  $($file.Relative)" "DarkGray"
        $script:stats.Kept++
        continue
    }
    if ($DryRun) {
        Write-Step "→" "would remove  $($file.Relative)" "DarkCyan"
    } else {
        Remove-Item -LiteralPath $destination
        $parent = Split-Path $destination
        if ($file.Relative -like "skills/*/*" -and -not (Get-ChildItem $parent -Force)) { Remove-Item $parent }
        Write-Step "✔" "removed  $($file.Relative)" "Green"
    }
    $script:stats.Removed++
}

Write-Summary -DryRun:$DryRun
if (-not $Uninstall -and -not $DryRun) {
    Write-Host "  Start a new chat or CLI session to load them." -ForegroundColor DarkGray
    Write-Host ""
}
