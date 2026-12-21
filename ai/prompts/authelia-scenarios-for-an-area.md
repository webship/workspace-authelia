Write and run the webship-js scenarios of one area of an Authelia site (the sign-in form, the second factor, the pages of the app and their access rules, sign-out, the reset password mail), from the step pack's own phrases.

The launch command below is for Claude Code, the default; the text between the triple quotes can be given to another AI CLI as it is.

```
claude --permission-mode bypassPermissions """
Write and run the scenarios of <area> for the Authelia site <site> of this sites folder
# ~/workspace/<dev|test|sandboxes|demos> · the app https://<site>.ddev.site · the portal https://auth.<site>.ddev.site · container-based (DDEV by default)
# the area: <the sign-in form|the second factor|the pages and their access rules|sign-out|the reset password mail>
# every phrase from the step pack or webship-js (the authelia-scenarios skill lists them by area): never invent a step, never name the platform in a step phrase
# accounts come from the build: never create or delete one; a reset sets the account's own password again (the account recovery); mail only to the mail catcher
# a feature to write or a run to read: the book Automated Functional Testing Recipes first (its README.md, then the matching chapter), from .claude/automated-functional-testing-recipes/ in the project, ~/.claude/automated-functional-testing-recipes/ or https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes

1. bash cmd-tools-testing.sh <site>
   (once: webship-js, the step pack, the accounts, the settings, the address)
2. Open the pages of the area in the Playwright MCP browser, in a tab of your own, signed in as the account the scenarios use; note the headings, the labels of the fields and the messages the portal gives.
3. Write tests/features/<area>.feature from those notes: one scenario per behaviour.
4. bash cmd-tools-authelia-cli.sh <site> --counts
5. bash cmd-tools-testing.sh <site> --dry-run --path tests/features/<area>.feature
6. bash cmd-tools-testing.sh <site> --run --path tests/features/<area>.feature
7. Run it a second time, then bash cmd-tools-authelia-cli.sh <site> --counts again: it must pass again, and the counts must match step 4.

If a scenario fails, read its message and its screenshot, look at the page again in the browser, then fix the scenario, not the step pack.
When the feature is green twice: the scenarios, the steps, and anything the portal did that surprised you.
"""
```
