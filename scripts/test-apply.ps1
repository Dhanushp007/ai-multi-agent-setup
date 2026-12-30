#Requires -Version 7
<#
.SYNOPSIS
    Behaviour tests for apply.ps1, new-project.ps1, install.ps1 and the hooks.
    Everything runs in a temporary directory.
#>
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = Split-Path $PSScriptRoot -Parent
$work     = Join-Path ([System.IO.Path]::GetTempPath()) "setup-test-$(Get-Random)"
$failures = @()

function Check ([string]$Name, [bool]$Condition) {
    if ($Condition) { Write-Host "  ✔  $Name" -ForegroundColor Green }
    else { Write-Host "  ✖  $Name" -ForegroundColor Red; $script:failures += $Name }
}

$env:GIT_AUTHOR_NAME = $env:GIT_COMMITTER_NAME = "Setup Test"
$env:GIT_AUTHOR_EMAIL = $env:GIT_COMMITTER_EMAIL = "test@example.invalid"
New-Item -ItemType Directory $work | Out-Null

try {
    # ── apply to an existing project ─────────────────────────────────────────
    $app = Join-Path $work "existing"
    New-Item -ItemType Directory "$app/.vscode" -Force | Out-Null
    git -C $app init -q -b main
    Set-Content "$app/AGENTS.md" "MY RULES"
    Set-Content "$app/.vscode/settings.json" '{ "editor.tabSize": 8 }'
    Set-Content "$app/.vscode/extensions.json" '{ "recommendations": ["my.extension"] }'

    & "$PSScriptRoot/apply.ps1" -TargetPath $app -Stack node -Full 6>$null
    & "$PSScriptRoot/apply.ps1" -TargetPath $app -Stack node -Full 6>$null

    $settings   = Get-Content "$app/.vscode/settings.json" -Raw | ConvertFrom-Json -AsHashtable
    $extensions = (Get-Content "$app/.vscode/extensions.json" -Raw | ConvertFrom-Json).recommendations

    Check "existing AGENTS.md is not overwritten"       ((Get-Content "$app/AGENTS.md" -Raw).Trim() -eq "MY RULES")
    Check "existing setting wins over the template"     ($settings["editor.tabSize"] -eq 8)
    Check "node settings are added"                     ($settings.ContainsKey("[typescript]"))
    Check "other stacks' settings are left out"         (-not $settings.ContainsKey("[python]") -and -not $settings.ContainsKey("[csharp]"))
    Check "extension recommendations are combined"      ($extensions -contains "my.extension" -and $extensions -contains "dbaeumer.vscode-eslint")
    Check "other stacks' extensions are left out"       ($extensions -notcontains "ms-python.python")
    Check "other stacks' instructions are left out"     (-not (Test-Path "$app/.github/instructions/python.instructions.md"))
    Check "a second run does not nest folders"          (-not (Test-Path "$app/.github/agents/agents") -and -not (Test-Path "$app/.github/skills/skills"))
    Check "this repo's own instructions are not copied" (-not (Test-Path "$app/.github/copilot-instructions.md"))

    # ── new project ──────────────────────────────────────────────────────────
      $env:COPILOT_HOME = Join-Path $work "shared-home"
      & "$PSScriptRoot/new-project.ps1" -Name demo -Stack node -BasePath $work -CI *>$null
    $demo = Join-Path $work "demo"
    git init -q --bare "$work/remote.git"
    git -C $demo remote add origin "$work/remote.git"

    Check "new node project has an initial commit" ((git -C $demo rev-list --count HEAD) -eq "1")
    Check "CI workflow is added with -CI"          (Test-Path "$demo/.github/workflows/ci.yml")
      Check "shared skills are installed if missing" (Test-Path "$env:COPILOT_HOME/skills/ship-feature/SKILL.md")
      Check "starter files lose their .template suffix" (
          (Test-Path "$demo/tsconfig.json") -and -not (git -C $demo ls-files "*.template"))

      Push-Location $demo
      npm run lint *> $null;  Check "new node project passes lint"  ($LASTEXITCODE -eq 0)
      npm test *> $null;      Check "new node project passes tests" ($LASTEXITCODE -eq 0)
      npm run build *> $null; Check "new node project builds"       ($LASTEXITCODE -eq 0)
      Pop-Location

    git -C $demo push -q -u origin main 2>$null
    Check "first push of main is allowed" ($LASTEXITCODE -eq 0)

    git -C $demo commit -q --allow-empty -m "chore: second" 2>$null
    git -C $demo push -q origin main *> $null
    Check "later direct pushes to main are blocked" ($LASTEXITCODE -ne 0)

    git -C $demo commit -q --allow-empty -m "bad message" 2>$null
    Check "non-conventional commit messages are rejected" ($LASTEXITCODE -ne 0)

    & "$PSScriptRoot/new-project.ps1" -Name pydemo -Stack python -BasePath $work -SkipSharedInstall *>$null
    $py = Join-Path $work "pydemo"
    Check "new python project has an initial commit" ((git -C $py rev-list --count HEAD) -eq "1")
    Set-Content "$py/app/bad.py" "import os"
    git -C $py add app/bad.py
    git -C $py commit -q -m "chore: add bad file" *> $null
    Check "python hook uses the project's .venv" ($LASTEXITCODE -ne 0)

    # Run from inside a copy of the Setup repo: the project must land next to it, not in it.
    $kit = Join-Path $work "kit"
    New-Item -ItemType Directory $kit | Out-Null
    foreach ($item in "scripts", "templates", "hooks", "vscode", ".github") {
        Copy-Item "$repoRoot/$item" $kit -Recurse -Force
    }
    Push-Location $kit
    & "$kit/scripts/new-project.ps1" -Name sibling -Stack '*' -SkipSharedInstall *>$null
    Pop-Location
    Check "projects are not created inside the Setup repo" (
        (Test-Path "$work/sibling/.git") -and -not (Test-Path "$kit/sibling"))

    # ── global install ───────────────────────────────────────────────────────
    $copilot = Join-Path $work "copilot"
    $core = (Get-Content "$PSScriptRoot/manifest.json" -Raw | ConvertFrom-Json).global.coreAgents

    & "$PSScriptRoot/install.ps1" -CopilotHome $copilot 6>$null
    Check "only core agents are installed by default" (@(Get-ChildItem "$copilot/agents").Count -eq $core.Count)
    Check "skills are installed"                      (Test-Path "$copilot/skills/ship-feature/SKILL.md")

    Set-Content "$copilot/agents/planner.agent.md" "edited"
    & "$PSScriptRoot/install.ps1" -CopilotHome $copilot -Uninstall 6>$null
    Check "uninstall keeps modified files"  (Test-Path "$copilot/agents/planner.agent.md")
    Check "uninstall removes pristine files" (-not (Test-Path "$copilot/skills/ship-feature"))

    # ── Copilot preToolUse hook ──────────────────────────────────────────────
    $hook = (Get-Content "$repoRoot/.github/hooks/copilot-hooks.json" -Raw | ConvertFrom-Json).hooks.preToolUse[0]
    function Invoke-Guard ([string]$Tool, [string]$Command) {
        $payload = @{ toolName = $Tool; toolArgs = @{ command = $Command } } | ConvertTo-Json -Compress
        return ($payload | pwsh -NoProfile -Command $hook.powershell) -join ""
    }
    Check "guard denies rm -rf on src"                (( Invoke-Guard bash "rm -rf ./src") -match '"deny"')
    Check "guard denies Remove-Item -Recurse on lib"  (( Invoke-Guard powershell "Remove-Item lib -Recurse -Force") -match '"deny"')
    Check "guard stays silent for other commands"     ([string]::IsNullOrEmpty((Invoke-Guard bash "rm -rf node_modules; ls src")))
    Check "guard ignores file edits mentioning rm"    ([string]::IsNullOrEmpty((Invoke-Guard edit "rm -rf src")))
} finally {
    Pop-Location -ErrorAction SilentlyContinue
    Set-Location $repoRoot
    Remove-Item Env:COPILOT_HOME -ErrorAction SilentlyContinue
    Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
}

if ($failures.Count -gt 0) {
    Write-Host "`n  $($failures.Count) test(s) failed.`n" -ForegroundColor Red
    exit 1
}
Write-Host "`n  All tests passed.`n" -ForegroundColor Green
exit 0
