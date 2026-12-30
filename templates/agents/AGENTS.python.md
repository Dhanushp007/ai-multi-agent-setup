# Agent Instructions

## Project

Python project. Once there is code, run the `project-onboarding` skill to record the architecture,
layout, and verified commands here.

## Commands

- Create environment: `python -m venv .venv`
- Install: `pip install -r requirements.txt`
- Lint: `ruff check .`
- Format check: `black --check .`
- Test: `pytest`

## How to work

- Read the surrounding code first and follow its conventions.
- Keep changes focused on the request.
- Add or update tests for changed behavior, and run them before reporting the work as done.
- Use Conventional Commits: `type(scope): subject`.
- Work on a feature branch; do not push to `main` directly.
- Never commit secrets; read them from environment variables.
