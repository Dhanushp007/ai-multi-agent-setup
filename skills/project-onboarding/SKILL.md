---
name: project-onboarding
description: Use this skill when starting work in a new or unfamiliar project, or when AGENTS.md is missing, generic, or out of date — automatically selected for "onboard this project", "set up AGENTS.md", or "learn this codebase".
license: MIT
---

# Project Onboarding

Record the facts an agent needs in `AGENTS.md`, so later tasks do not rediscover them.

## Steps

1. Read the README, dependency manifests (`package.json`, `pyproject.toml`, `requirements.txt`,
   `*.csproj`), CI workflows, and the top two levels of the source tree.
2. Find the real install, lint, test, build, and run commands. CI workflows are the most reliable
   source. Run the lint and test commands to confirm they work.
3. Note only what cannot be guessed from the code at a glance: where new code goes, how modules
   depend on each other, required environment variables (names only, never values), and local setup
   traps.
4. Update `AGENTS.md`:
   - Replace the "Project" section with the purpose, stack, and layout.
   - Replace the "Commands" section with the verified commands. Mark any that fail and why.
   - Keep existing rules that the team wrote. Keep the whole file under about 60 lines.
5. If the project is empty, ask what is being built and which stack to use, then record that.
6. Report what was verified, what failed, and what still needs a human decision.
