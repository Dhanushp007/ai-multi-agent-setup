# AI Multi-Agent Setup

A setup kit for starting new projects. Agents, skills, hooks, coding standards, CI and starter
tooling live here once, so a new project is ready to work in with one command. No application is
developed in this repository.

It works with GitHub Copilot, and with Claude, Gemini and OpenAI Codex where the client supports the
format. For large, cross-domain tasks see the [Multi-Agent Orchestration Guide](ORCHESTRATION_GUIDE.md).

## Start a new project

Requires Git and PowerShell 7+, plus Node 22.13+, Python 3 or the .NET SDK for your stack.

```powershell
cd C:\Projects\Setup
.\scripts\new-project.ps1 -Name my-api -Stack node -CI
```

Run from inside this folder, the project is created next to it (`C:\Projects\my-api`). Use
`-BasePath` to put it elsewhere, and `-GitHubRepo` to create and push a GitHub repository too.

| You get | Details |
|---|---|
| Working code | `node`: TypeScript, ESLint, Prettier, Vitest. `python`: ruff, black, pytest in `.venv`. `dotnet`: solution, console app, xUnit tests. |
| Dependencies | Installed, with the first commit already made. |
| Agent setup | `AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, coding standards and Copilot hooks. |
| Guardrails | Git hooks for commit messages, linting and direct pushes to `main`; CI with `-CI`. |
| Shared agents and skills | Installed into `~/.copilot` on first use, so every project has them. |

Then open the project and say "Ship this feature: ...".

## What is included

| Path | Purpose | Native or portable surface |
|---|---|---|
| `.github/agents/` | 54 specialist and orchestration profiles | GitHub Copilot / compatible agent clients |
| `skills/` | Reusable task-specific skill bundles | Copilot-compatible clients; reusable Markdown elsewhere |
| `commands/` | Slash-command prompt definitions | Copilot CLI-style clients; copied when supported |
| `prompts/` | Reusable prompt templates | Portable Markdown prompts |
| `.github/instructions/` | Path-specific coding standards | GitHub Copilot and tools that read instruction files |
| `AGENTS.md` | Repository-wide agent instructions | OpenAI Codex and other clients that read `AGENTS.md` |
| `CLAUDE.md` | Claude-oriented project guidance | Claude-compatible clients |
| `GEMINI.md` | Gemini-oriented project guidance | Gemini-compatible clients |
| `mcp/` | Individual MCP server definitions | MCP-capable clients |
| `vscode/` | VS Code settings, keybindings, tasks, extensions, LSP, and MCP template | VS Code |
| `hooks/` | Universal and stack-specific Git hooks | Git on Windows, macOS, and Linux |
| `workflows/templates/` | Reusable GitHub Actions workflows | GitHub Actions |
| `templates/` | Starter code, `AGENTS.md` and CI files added to target projects | Portable |
| `scripts/` | Install, apply, scaffold, bootstrap, and validation scripts | PowerShell 7+ |

## Shared agents, skills and existing projects

### Shared agents and skills

`new-project.ps1` installs these if they are missing. Run the installer yourself to choose options or
to take updates:

```powershell
.\scripts\install.ps1 -DryRun   # preview
.\scripts\install.ps1
```

This copies the skills and eight core agents (planner, architect, general coder, reviewer and tester,
debugger, security reviewer, documentation specialist) into `~/.copilot`. They are then available in
every project, in VS Code and Copilot CLI, with nothing to copy into the project.

| Option | Effect |
|---|---|
| `-All` | Install all agents, including `master-orchestrator`. Every agent description adds to each request. |
| `-Instructions` | Also install the path-specific coding standards for yourself. |
| `-Force` | Overwrite installed files that differ. Use after pulling updates. |
| `-Uninstall` | Remove installed files that you have not edited. |

### Existing projects

```powershell
.\scripts\apply.ps1 -TargetPath "C:\Projects\MyApp" -Stack python -DryRun
.\scripts\apply.ps1 -TargetPath "C:\Projects\MyApp" -Stack python
```

This adds the agent setup and Git hooks, not starter code. Existing files are kept, and missing JSON
settings are merged in.

| Option | Effect |
|---|---|
| `-CI` | Add a GitHub Actions CI workflow for the stack. |
| `-Full` | Also commit agents, skills, prompts, MCP and LSP config to the project, for teammates and the Copilot cloud agent. |
| `-Force` | Overwrite files that differ (add `-Backup` to keep `.bak` copies). |

`new-project.ps1` also takes `-CI` and `-Full`, plus `-NoStarter` (agent setup only) and
`-SkipSharedInstall`. Stacks are `node`, `python`, `dotnet`, and `*` (shared files only, no
`pre-commit` hook). On macOS or Linux use `apply.sh` and `new-project.sh`, which call the same
PowerShell scripts.

### Daily use

| You want to | Ask the agent |
|---|---|
| Learn an existing repository | "Run project-onboarding" |
| Build something | "Ship this feature: ..." |
| Check a UI in a real browser | "Test it in the browser" (needs the Playwright MCP server) |
| Review changes | "Review my diff" |
| Audit security | "Run a security audit of this module" |
| Cut a release | "Write release notes since the last tag" |

In an existing project, run onboarding first. An accurate `AGENTS.md` saves the agent from
rediscovering the project's commands and layout in every session.

## Changing the kit

To change what every new project starts with, edit the files here:

| To change | Edit |
|---|---|
| Starter code and tooling | `templates/starters/` (a `.template` suffix is dropped on copy, so editors ignore the file here; .NET comes from `dotnet new` in `new-project.ps1`) |
| Project instructions | `templates/agents/` |
| Which agents everyone gets | `coreAgents` in `scripts/manifest.json` |
| Skills | `skills/` |
| What gets copied where | `scripts/manifest.json` |

## Vendor compatibility

This is a shared setup repository, not a single universal agent runtime. Compatibility depends on
the client:

- **GitHub Copilot** can use `.github/agents/`, `.github/instructions/`, Copilot hooks, prompts,
  skills, MCP configuration, and the VS Code templates.
- **OpenAI Codex** can use `AGENTS.md`, the shared prompts, scripts, hooks, and MCP configuration
  when MCP is enabled. Copilot-specific agent and hook metadata is not automatically interpreted by
  Codex.
- **Claude** can use `CLAUDE.md`, shared prompts, scripts, hooks, and MCP configuration when the
  client supports MCP. `.github/agents/` is not a native Claude agent registry.
- **Gemini** can use `GEMINI.md`, shared prompts, scripts, hooks, and MCP configuration when the
  client supports MCP. `.github/agents/` is not a native Gemini agent registry.

The Markdown instructions are intentionally vendor-neutral where possible, but native agent
registration, slash commands, hooks, and skill discovery are client-specific. Do not assume that a
configuration being present in the repository means every vendor will execute it automatically.

## MCP setup

`-Full` adds `.vscode/mcp.json` with the Playwright server; you can also copy it from
`vscode/mcp.json`. Copilot already includes GitHub tools. Other clients can use the hosted GitHub
server in `mcp/github.json`, which signs in with OAuth. Keep credentials outside the repository, and
if you enable the filesystem server, limit `ALLOWED_PATHS` to the minimum paths required.

## Validation

Run the local checks before pushing changes:

```powershell
.\scripts\validate.ps1
.\scripts\test-apply.ps1
```

The validator checks YAML and JSON/JSONC syntax, agent metadata, manifest source paths, and hook
shebangs. The tests run the apply, scaffold, install, and hook behaviour in a temporary directory.
Both run in `.github/workflows/validate.yml` on pushes and pull requests.

## Repository layout

The manifest in `scripts/manifest.json` is the source of truth for what `apply.ps1` adds to projects
and what `install.ps1` adds to `~/.copilot`. Project instruction files come from `templates/`, not
from this repository's own `AGENTS.md`. Workflow templates not covered by `-CI` remain under
`workflows/templates/` for manual adoption; copy them into the project's `.github/workflows/`.
The `.github/agents/` directory is both the live GitHub Copilot location and the source used by the
scripts, which keeps the agent profiles in one place.

VS Code is retiring prompt files (`prompts/`) along with its Local harness. Prefer skills for new
reusable workflows.

## Security

Review generated and copied files before committing. Store secrets in environment variables or a
secrets manager, use least-privilege tokens, and keep MCP filesystem access restricted to required
paths.