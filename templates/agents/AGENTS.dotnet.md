# Agent Instructions

## Project

.NET project. Once there is code, run the `project-onboarding` skill to record the architecture,
layout, and verified commands here.

## Commands

- Restore: `dotnet restore`
- Format check: `dotnet format --verify-no-changes`
- Build: `dotnet build`
- Test: `dotnet test`

## How to work

- Read the surrounding code first and follow its conventions.
- Keep changes focused on the request.
- Add or update tests for changed behavior, and run them before reporting the work as done.
- Use Conventional Commits: `type(scope): subject`.
- Work on a feature branch; do not push to `main` directly.
- Never commit secrets; read them from environment variables.
