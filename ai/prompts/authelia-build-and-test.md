Build an Authelia site with the default accounts in a sites folder and prove it with its first webship-js feature.

The launch command below is for Claude Code, the default; the text between the triple quotes can be given to another AI CLI as it is.

```
claude --permission-mode bypassPermissions """
Build the Authelia site named <name> with the release <4.39.28|X.Y.Z> in this sites folder and test it with webship-js
# ~/workspace/<dev|test|sandboxes|demos> · the app https://<name>.ddev.site · the portal https://auth.<name>.ddev.site · its mail at https://<name>.ddev.site:8026 · container-based (DDEV by default)
# the builder deletes a project of the same name first: stop if <name> is a site somebody still needs
# a project of type php with no database container (the web container capped at 1 GB): check free -g and df -h / first, build one site at a time
# nothing on the host: the portal runs in the containers; only the open-source portal, no hosted service, no account anywhere; mail only to the project's mail catcher
# a feature to write or a run to read: the book Automated Functional Testing Recipes first (its README.md, then the matching chapter), from .claude/automated-functional-testing-recipes/ in the project, ~/.claude/automated-functional-testing-recipes/ or https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes

1. bash cmd-authelia-project.sh <name> --server-version <4.39.28|X.Y.Z> --install --add-users
   (the release checked against its checksums, the app, the four accounts, the one-time codes of administrator and user)
2. bash cmd-tools-authelia-cli.sh <name>
   tell me the release, the addresses, whether it is served and what it holds
3. bash cmd-tools-testing.sh <name>
   webship-js, the step pack, the accounts, the settings and tests/features/site.feature
4. bash cmd-tools-testing.sh <name> --dry-run --path tests/features/site.feature
5. bash cmd-tools-testing.sh <name> --run --path tests/features/site.feature

If a command fails, show the line that failed and stop. Do not retry with other flags.
When the feature is green: the addresses, the release, how many scenarios and steps passed.
Then ask me whether to keep the site or remove it with: bash cmd-tools-remove.sh <name>
"""
```
