---
name: browser-test
description: Use this skill to open a web app in a real browser and check that a change works, using Playwright — automatically selected for "test it in the browser", "verify the UI", "check the page", or after changing anything a user sees.
license: MIT
---

# Browser Test

Passing unit tests do not show that a page works. Drive the running app like a user would.

## Steps

1. **Check the tools.** Use the Playwright MCP browser tools, or the editor's built-in browser tools.
   If neither is available, say the UI was not verified and how to enable Playwright (add
   `@playwright/mcp` as an MCP server). Do not report it as tested.
2. **Start the app** with the run command from `AGENTS.md` or `package.json`, in the background.
   Wait until the URL responds.
3. **Exercise each acceptance criterion:** navigate, click, type, and submit. Include one failure
   path, such as invalid input.
4. **Check what the screen does not show:** console errors and failed network requests. For layout
   changes, also resize to a mobile width and take a screenshot.
5. **Fix and repeat** until the checks pass.
6. **Keep a regression test** if the project already uses Playwright: add a test for the flow and run
   it. Do not add Playwright to a project without asking.
7. **Clean up:** close the browser and stop the server you started. Report each check and its result.

Use only local or test environments and test data. Never enter real credentials, and ask before any
action that sends email, takes payment, or deletes data.
