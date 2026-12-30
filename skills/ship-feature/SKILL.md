---
name: ship-feature
description: Use this skill to take a feature or change from request to a reviewed, tested, commit-ready state — automatically selected for "build this feature", "implement this end to end", or "ship this".
license: MIT
---

# Ship a Feature

Scale each step to the task: a one-line fix does not need a written plan.

## Steps

1. **Define done.** Restate the request as short, testable acceptance criteria. Ask only if an
   ambiguity would change the design.
2. **Look first.** Read `AGENTS.md` and the code closest to the change. Reuse existing patterns and
   helpers.
3. **Plan.** For changes across several files, list the steps in order and name the risks. Use the
   `planner` or `architect` agent for large or architectural work, if available.
4. **Implement** in small steps, keeping the change focused on the request.
5. **Test.** Add tests for the new behavior, then run the lint, test, and build commands from
   `AGENTS.md`. Fix failures before continuing.
6. **Check it in the browser** when the change affects anything a user sees, following the
   `browser-test` skill.
7. **Review** the diff. For non-trivial changes, ask the `general-reviewer` agent, and
   `security-reviewer` when authentication, user input, or data handling changed. Fix real findings.
8. **Hand over.** Update affected documentation, then give a summary, the commands run with their
   results, and a Conventional Commit message. Commit or push only if asked.
