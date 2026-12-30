<#
.SYNOPSIS
    Creates a new project directory, initialises git, and applies all Setup configs.

.PARAMETER Name
    Name of the new project (becomes the folder name).

.PARAMETER Stack
    Primary language stack: node | python | dotnet | *

.PARAMETER BasePath
    Parent directory for the project. Defaults to the current location, or to the folder
    containing this Setup repo when you run the script from inside it.

.PARAMETER NoStarter
    Skip the starter code and dependency install; add only the agent configuration.

.PARAMETER SkipSharedInstall
    Do not install the shared agents and skills into ~/.copilot when they are missing.

.PARAMETER Full
    Also commit agents, skills and prompts into the project (see apply.ps1).

.PARAMETER CI
    Add the GitHub Actions CI workflow for the stack.

.PARAMETER GitHubRepo
    After setup, create a GitHub repo and push the initial commit (requires gh CLI).

.PARAMETER Visibility
    GitHub repo visibility when -GitHubRepo is set: private (default) | public | internal

.EXAMPLE
    .\new-project.ps1 -Name "my-api" -Stack node
    .\new-project.ps1 -Name "ml-pipeline" -Stack python -BasePath "C:\Projects" -GitHubRepo
#>
param(
    [Parameter(Mandatory)]
    [string]$Name,

    [Parameter(Mandatory)]
    [ValidateSet("node", "python", "dotnet", "*")]
    [string]$Stack,

    [string]$BasePath,

    [switch]$GitHubRepo,

    [switch]$Full,

    [switch]$CI,

    [switch]$NoStarter,

    [switch]$SkipSharedInstall,

    [ValidateSet("private", "public", "internal")]
    [string]$Visibility = "private"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Projects never belong inside the Setup repo itself.
if (-not $BasePath) {
    $repoRoot = Split-Path $PSScriptRoot -Parent
    $current  = (Get-Location).ProviderPath
    $relative = [System.IO.Path]::GetRelativePath($repoRoot, $current)
    $inside   = -not ($relative -match '^\.\.([\\/]|$)' -or [System.IO.Path]::IsPathRooted($relative))
    $BasePath = if ($inside) { Split-Path $repoRoot -Parent } else { $current }
}

$projectPath = Join-Path (Convert-Path $BasePath) $Name

# Runs a setup command in the project and reports, rather than hides, failures.
function Invoke-Setup ([string]$Label, [scriptblock]$Command) {
    Write-Host "  · $Label..." -ForegroundColor DarkGray
    Push-Location $projectPath
    try {
        $global:LASTEXITCODE = 0
        $output = & $Command 2>&1
        if ($LASTEXITCODE -ne 0) { throw ($output | Out-String) }
        Write-Host "  ✔ $Label" -ForegroundColor Green
    } catch {
        Write-Warning "$Label failed:`n$_"
        $script:setupFailed = $true
    } finally {
        Pop-Location
    }
}
$setupFailed = $false

# ── Pre-flight ────────────────────────────────────────────────────────────────

if (Test-Path $projectPath) {
    Write-Error "Directory already exists: $projectPath"; exit 1
}

Write-Host ""
Write-Host "  Creating project : " -NoNewline; Write-Host $Name    -ForegroundColor Cyan
Write-Host "  Stack            : " -NoNewline; Write-Host $Stack   -ForegroundColor Cyan
Write-Host "  Location         : " -NoNewline; Write-Host $projectPath -ForegroundColor DarkGray
Write-Host ""

# ── 1. Create directory & git init ───────────────────────────────────────────

New-Item -ItemType Directory -Path $projectPath | Out-Null
git -C $projectPath init -q -b main
Write-Host "  ✔ git init (branch: main)" -ForegroundColor Green

# ── 2. Apply Setup configs ────────────────────────────────────────────────────

Write-Host ""
& "$PSScriptRoot\apply.ps1" -TargetPath $projectPath -Stack $Stack -Full:$Full -CI:$CI -Starter:(-not $NoStarter)

# ── 3. Create .gitignore ──────────────────────────────────────────────────────

$gitignore = @"
# OS
.DS_Store
Thumbs.db

# Editor
.vscode/*.log
*.suo
*.user

# Secrets
.env
.env.*
!.env.example

# Local agent logs and backups
.copilot/
*.bak

"@

$gitignore += switch ($Stack) {
    "node" {
@"
# Node
node_modules/
dist/
build/
.next/
.nuxt/
coverage/
*.log
"@
    }
    "python" {
@"
# Python
__pycache__/
*.py[cod]
*.pyo
.venv/
dist/
build/
*.egg-info/
.pytest_cache/
.ruff_cache/
.mypy_cache/
htmlcov/
"@
    }
    "dotnet" {
@"
# .NET
bin/
obj/
.vs/
*.suo
*.user
*.userosscache
TestResults/
"@
    }
    default { "" }
}

Set-Content "$projectPath\.gitignore" $gitignore
Write-Host "  ✔ .gitignore created" -ForegroundColor Green

# ── 4. Create README ──────────────────────────────────────────────────────────

$readme = @"
# $Name

Project scaffolded with the AI Multi-Agent Setup repository.

## Development

Agent instructions and commands are in [AGENTS.md](AGENTS.md). Add setup and run steps for people
here as the project grows.
"@

Set-Content "$projectPath\README.md" $readme
Write-Host "  ✔ README.md created" -ForegroundColor Green

# ── 5. Starter code and dependencies ─────────────────────────────────────────

if (-not $NoStarter) {
    switch ($Stack) {
        "node" {
            $packageName = $Name.ToLowerInvariant() -replace '[^a-z0-9._-]+', '-'
            Invoke-Setup "Install npm dependencies" { npm pkg set "name=$packageName"; npm install --no-fund }
        }
        "python" {
            Invoke-Setup "Create .venv and install dependencies" {
                python -m venv .venv
                if ($LASTEXITCODE -eq 0) {
                    $venvPython = if ($IsWindows) { ".venv\Scripts\python.exe" } else { ".venv/bin/python" }
                    & $venvPython -m pip install --quiet -r requirements.txt
                }
            }
        }
        "dotnet" {
            Invoke-Setup "Create solution, console app and test project" {
                $steps = @(
                    { dotnet new sln -n $Name },
                    { dotnet new console -o "src/$Name" },
                    { dotnet new xunit -o "tests/$Name.Tests" },
                    { dotnet sln add "src/$Name" "tests/$Name.Tests" },
                    { dotnet add "tests/$Name.Tests" reference "src/$Name" }
                )
                foreach ($step in $steps) { & $step; if ($LASTEXITCODE -ne 0) { break } }
            }
            # CI must use the same .NET version the projects target.
            $workflow = "$projectPath\.github\workflows\ci.yml"
            $major = (dotnet --version) -replace '\..*$'
            if (Test-Path $workflow) {
                Add-Content $workflow "    with:`n      dotnet-version: `"$major.0.x`""
            }
            if ([int]$major -lt 10) {
                Write-Warning ".NET $major is out of support. Install the .NET 10 SDK for new projects."
            }
        }
    }
}

# ── 6. Shared agents and skills (once per machine) ───────────────────────────

$copilotHome = if ($env:COPILOT_HOME) { $env:COPILOT_HOME } else { Join-Path $HOME ".copilot" }
if (-not $SkipSharedInstall -and -not (Test-Path (Join-Path $copilotHome "skills/ship-feature/SKILL.md"))) {
    Write-Host ""
    Write-Host "  Shared agents and skills are not installed yet — installing into $copilotHome" -ForegroundColor Cyan
    & "$PSScriptRoot\install.ps1"
}

# ── 7. Initial commit ─────────────────────────────────────────────────────────

git -C $projectPath -c core.safecrlf=false add . | Out-Null
git -C $projectPath commit -q -m "chore: initial project setup from Setup repo"
if ($LASTEXITCODE -ne 0) {
    Write-Error "Initial commit failed (see the git output above). Project files are in $projectPath"
}
Write-Host "  ✔ Initial commit created" -ForegroundColor Green

# ── 8. Optionally create GitHub repo ─────────────────────────────────────────

if ($GitHubRepo) {
    if (Get-Command gh -ErrorAction SilentlyContinue) {
        Write-Host ""
        Write-Host "  Creating GitHub repository ($Visibility)..." -ForegroundColor Cyan
        gh repo create $Name --$Visibility --source=$projectPath --remote=origin --push
        if ($LASTEXITCODE -ne 0) { Write-Error "gh repo create failed (see the output above)." }
        Write-Host "  ✔ GitHub repo created and pushed" -ForegroundColor Green
    } else {
        Write-Warning "gh CLI not found — skipping GitHub repo creation."
        Write-Warning "Install from: https://cli.github.com/"
    }
}

# ── Done ──────────────────────────────────────────────────────────────────────

Write-Host ""
if ($setupFailed) {
    Write-Host "  ⚠ Project created with warnings: $projectPath" -ForegroundColor Yellow
} else {
    Write-Host "  ✅ Project ready: $projectPath" -ForegroundColor Green
}
Write-Host ""
Write-Host "  Next steps:" -ForegroundColor DarkGray
Write-Host "    cd $projectPath" -ForegroundColor DarkGray
Write-Host "    Open it in your agent and say: 'Ship this feature: ...'" -ForegroundColor DarkGray
Write-Host ""
