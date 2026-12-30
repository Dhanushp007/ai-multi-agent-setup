# Shared helpers for apply.ps1 and install.ps1.

$script:stats = @{ Added = 0; Updated = 0; Unchanged = 0; Kept = 0; Removed = 0; Warnings = 0 }

function Write-Step {
    param([string]$Symbol, [string]$Msg, [string]$Color = "White")
    Write-Host "  $Symbol " -NoNewline; Write-Host $Msg -ForegroundColor $Color
}

function Write-Problem ([string]$Msg) {
    Write-Step "⚠" $Msg "Yellow"
    $script:stats.Warnings++
}

# ConvertFrom-Json in PowerShell 7 accepts // comments and trailing commas.
function Read-Jsonc ([string]$Path) {
    return Get-Content $Path -Raw | ConvertFrom-Json -AsHashtable -Depth 20
}

function ConvertTo-Utf8Bytes ([string]$Text) {
    return , [System.Text.UTF8Encoding]::new($false).GetBytes($Text)
}

function Test-SameBytes ([byte[]]$Left, [byte[]]$Right) {
    return [System.Linq.Enumerable]::SequenceEqual($Left, $Right)
}

# Writes a file without ever replacing different content unless -Force is given.
function Install-Content {
    param(
        [byte[]]$Bytes,
        [string]$Destination,
        [string]$Label,
        [switch]$DryRun,
        [switch]$Force,
        [switch]$Backup
    )

    $exists = Test-Path -LiteralPath $Destination -PathType Leaf
    if ($exists) {
        if (Test-SameBytes $Bytes ([System.IO.File]::ReadAllBytes($Destination))) {
            $script:stats.Unchanged++; return
        }
        if (-not $Force) {
            Write-Step "=" "kept existing  $Label" "DarkGray"
            $script:stats.Kept++; return
        }
    }

    $verb = if ($exists) { "update" } else { "add" }
    if ($DryRun) {
        Write-Step "→" "would $verb  $Label" "DarkCyan"
    } else {
        New-Item -ItemType Directory -Force -Path (Split-Path $Destination) | Out-Null
        if ($exists -and $Backup) { Copy-Item -LiteralPath $Destination "$Destination.bak" -Force }
        [System.IO.File]::WriteAllBytes($Destination, $Bytes)
        Write-Step "✔" "$verb  $Label" "Green"
    }
    if ($exists) { $script:stats.Updated++ } else { $script:stats.Added++ }
}

function Write-Summary ([switch]$DryRun) {
    $s = $script:stats
    Write-Host ""
    Write-Host "  ─────────────────────────────────────────" -ForegroundColor DarkGray
    $prefix = if ($DryRun) { "Dry run (nothing written). " } else { "" }
    $color  = if ($s.Warnings -gt 0) { "Yellow" } else { "Green" }
    Write-Host ("  {0}Added: {1}  Updated: {2}  Removed: {3}  Unchanged: {4}  Kept existing: {5}  Warnings: {6}" -f
        $prefix, $s.Added, $s.Updated, $s.Removed, $s.Unchanged, $s.Kept, $s.Warnings) -ForegroundColor $color
    if ($s.Kept -gt 0) {
        Write-Host "  Kept files differ from this repo. Use -Force (with -Backup) to overwrite them." -ForegroundColor DarkGray
    }
    Write-Host ""
}
