# @webship.co/workspace-authelia

<!-- links:start -->
**Links:** [npm](https://www.npmjs.com/package/@webship.co/workspace-authelia) · [GitHub](https://github.com/webship/workspace-authelia) · [Issues](https://github.com/webship/workspace-authelia/issues) · [Releases](https://github.com/webship/workspace-authelia/releases) · [Webship Workspace](https://webship.co/docs/webship-workspace/1.0.x)
<!-- links:end -->

Authelia for the [Webship Workspace](https://github.com/webship/workspace) dashboard: a builder that makes a real site
behind the open-source sign-in portal in containers (the portal from its official release, checked against the
release's checksums, in front of a small protected app, with the file user backend, SQLite and the project's mail
catcher; with `--install` the one-time code of the first account, with `--add-users` the accounts `user`, `member`
and `recovery`), a tool that runs the portal's own command line, a restart, the log and the counts on a site, the
[sign-in portal step pack](https://github.com/webship/authelia-steps) wired into the workspace's testing setup, and its
AI items (two agents, a skill, a command and two prompts), each listed in the workspace folder of its kind.

<p align="center"><img src="https://raw.githubusercontent.com/webship/authelia-steps/2.0.x/assets/logo.svg" alt="Authelia logo" width="96"></p>

The workspace is container-based (DDEV by default): a site is a row like any other, so the row menus the core draws
(start, stop, launch, clone, remove, tests) work on it unchanged. The plugin claims its sites with a file of its own
(`.ddev/config.authelia.yaml`), so the Tests menu of the row asks the plugin for its test users (see
[Accounts](#accounts)).

It is made from the reference platform plugin, `@webship.co/workspace-wordpress`, and runs the portal the way the
workspace's other single-binary plugins run their apps: the release as a daemon of the web container, here beside the
nginx that serves the protected app.

## Install

```bash
cd ~/workspace
bash core/scripts/plugins.sh --require @webship.co/workspace-authelia --with-needs   # npm install into the dashboard
bash core/scripts/plugins.sh --activate authelia --with-needs                        # plugins.authelia in settings.yml
bash core/scripts/plugins.sh --install authelia                                      # commands, functions, args, AI items
bash core/scripts/plugins.sh --configure authelia                                    # nothing to configure: it has no settings file
```

Or the same steps with the core's command line, from the workspace: `webship-workspace plugin require authelia --with-needs`, then `plugin activate`, `plugin install` (and `plugin configure`) with the same name.

The same four steps are buttons on the dashboard's **Settings → Plugins** page. `--install` is idempotent.
`--uninstall` removes what it placed; an AI item you edited stays. `--remove authelia` then takes the package out of
the dashboard.

Everything the plugin carries lands in the folder it belongs to, when that folder is an active workspace folder:

| What | Lands in |
| --- | --- |
| `cmd-authelia-project.sh`, `cmd-tools-authelia-cli.sh` | every active sites folder: `dev/`, `test/`, `sandboxes/`, `demos/` |
| The agents `authelia-site-builder`, `authelia-tester` | `ai-agents/` |
| The skill `authelia-scenarios` | `ai-skills/` |
| The command `/authelia-test` | `ai-commands/` |
| The prompts `authelia-build-and-test`, `authelia-scenarios-for-an-area` | `ai-prompts/` |

There they are listed like any other item of the folder, and installed into Claude Code from there.

## What it needs

A workspace starts empty, so the manifest says what else this plugin needs (`needs`):

- one sites folder, for the builder and the tool: `dev`, `test`, `sandboxes`, `demos` (`dev` is the one added when none is there). The folder also carries `cmd-tools-testing.sh` and the Users tools this plugin's hooks answer to.
- `ai-agents`, `ai-skills`, `ai-commands` and `ai-prompts`: the AI folders its agents, its skill, its command and its prompts are placed in.

`--require` says so, `--activate` and `--install` stop until the workspace has them, and `--with-needs` adds what is missing first:

```bash
bash core/scripts/plugins.sh --activate authelia --with-needs   # dev and the four AI folders are required, activated and installed first
bash core/scripts/plugins.sh --install authelia
```

Everything the builder runs for a site runs in containers, through the container tool the workspace already needs:
npm (which fetches the site files from the step pack's package), the download of the release (checked against its
checksums), the password hashes, the portal's command line and the portal itself run in the web container. The plugin
asks for no command of its own on the machine. Its sites run on DDEV, the workspace's default runtime; the builder
does not offer the other runtimes of the workspace yet.

A site is one web container (nginx, PHP 8.3 for the app, the portal, the mail catcher, Node.js 24), capped at 1 GB;
the site takes about 250 MB. There is no database container: the portal keeps its data in SQLite and its accounts in a
users file. Its mail goes to the mail catcher every DDEV web container has, whose inbox answers at port 8026 of the
site's address: mail never leaves the project.

## What the package holds

| Path | What it is |
| --- | --- |
| `commands/cmd-authelia-project.sh` | The builder, in the Build list as **Authelia (a sign-in portal with one-time codes, in front of a small app)**, installed into every sites folder |
| `commands/cmd-tools-authelia-cli.sh` | The run of a site: what it is, the portal's command line, a restart, its log, what it holds |
| `scripts/functions/fun-authelia.sh` | The bash functions behind both, sourced by bootstrap once installed; the names the core's tools look for (`set_authelia_users`, `add_authelia_users`, `cancel_authelia_users`, `testing_configure_authelia`) |
| `scripts/args/arg-authelia.sh`, `arg-authelia-cli.sh` | Their argparse; the Build form draws the builder's flags from the first |
| `testing/site.feature` | The first feature a site gets when testing is set up |
| `ai/agents/authelia-site-builder.md` | The agent that builds and maintains sites with these commands |
| `ai/agents/authelia-tester.md` | The agent that writes and runs scenarios with the sign-in portal step pack |
| `ai/skills/authelia-scenarios/` | The skill: the step pack's phrases by area, the traps found on a real site, three example features |
| `ai/commands/authelia-test.md` | The slash command `/authelia-test <site>`: set up, match every step, run, report |
| `ai/prompts/authelia-build-and-test.md`, `authelia-scenarios-for-an-area.md` | Two prompts: whole launch commands for a new session |
| `src/index.ts` | `register(api)`: what the assistant is told about Authelia here |
| `features/authelia.feature` | Scenarios for the dashboard's own browser suite |

The site files (`site/` of `@webship-js/authelia-steps`: the app, the portal's configuration and access rules, nginx's
server blocks, the daemon) are not copied here: the builder takes them from the step pack's package at the release
line it pins (`^2.0.0`), so the site the workspace builds is the one the pack's CI proves.
`AUTHELIA_STEPS_SOURCE=<a package tarball or a checkout of the pack>` takes them from there instead.

The `workspacePlugin` block in `package.json` is the manifest the installer reads.

## What is different from a CMS

DDEV has no project type for the portal. The plugin keeps the shape of the reference and changes only this:

| | WordPress (the reference) | Authelia |
| --- | --- | --- |
| Project | `--project-type=wordpress` | `--project-type=php --docroot=app --omit-containers=db`, with the portal's host name `auth.<name>` added |
| Recognised by | The DDEV project type | The file `.ddev/config.authelia.yaml`: the portal as a daemon of the web container, its secret files, and the plugin's claim on the project |
| Getting the code | `wp core download` | The app, the portal's configuration and nginx's from the step pack; the official release of the portal for the container's architecture, checked against its checksums (only the binary is kept) |
| Install | `wp core install` | The users file and the secrets (random, read by the portal only); with `--install` the one-time codes, with the portal's own command line |
| Database | MariaDB | None: SQLite and a users file |
| Accounts | WP-CLI | The users file, with password hashes made in the web container from a file only its owner reads |
| Mail | The mail catcher | The same: the portal's notifier points at it |
| Removing it | `ddev delete` | The same |
| Tests menu of the row | Reads the project type | The plugin's claim: the core asks the plugin's list (`authelia`) |

No public domain and no account anywhere: the site answers at `https://<name>.ddev.site` and
`https://auth.<name>.ddev.site` through the container tool's router. Authelia is under the Apache-2.0 licence; the
plugin runs its release unchanged and ships none of its code.

## Accounts

`set_authelia_users` lists the default accounts, with the workspace's shared test password:

| Handle | Groups | One-time code | What it may open |
| --- | --- | --- | --- |
| `administrator` | admins, users | with `--install` | everything; the first account, in every build |
| `user` | users | yes | the app with the password, the reports with both factors; not the administration |
| `member` | users | none | the app; asked to register a device for the reports |
| `recovery` | users | none | the app; the account of the reset password scenarios |

The keys of the one-time codes are fixed test keys (base32), so the step pack works out the codes the way an
authenticator app does. **Add the test users** of the row's Tests menu (and
`bash cmd-tools-add-users.sh autheliasite authelia`) writes the four accounts into the users file and sets up their
codes again; **Cancel the test users** (and `bash cmd-tools-cancel-users.sh autheliasite authelia`) removes `user`,
`member` and `recovery` and their codes; the first account stays. `--add-users` of the builder does the same as Add.
The password is never printed and never on a command line.

## The commands

Run them from a sites folder. `--help` is safe on both.

### Build a site

```bash
cd ~/workspace/dev
bash cmd-authelia-project.sh autheliasite --install --add-users     # the current release, 4.39.28, set up for the step pack
bash cmd-authelia-project.sh autheliasite --install                 # the first account and its one-time code only
bash cmd-authelia-project.sh autheliabare                           # the first account, the password only
```

| Flag | What it does |
| --- | --- |
| (none) | The portal in front of the app, with the first account `administrator` (the password only) |
| `--install` | The one-time code of `administrator`, set up with its key: the setup the step pack needs |
| `--add-users` | With `--install`: `user` (with a one-time code), `member` and `recovery` |
| `--server-version <X.Y.Z>` | The release of the portal, `4.39.28` (the current one) by default |
| `--launch` | Open the app when it is ready |

The app answers at `https://autheliasite.ddev.site`, the portal at `https://auth.autheliasite.ddev.site`, its mail at
`https://autheliasite.ddev.site:8026`. A project of the same name is deleted first. A build takes a few minutes (the
container, the release of about 20 MB, the site files from npm).

`ddev config`, `ddev start` and `ddev restart` run one at a time on the machine: the builder and its tool hold the
lock the dashboard and the core's ddev wrapper hold (`.ddev-router.lock` in the workspace folder; `WORKSPACE_DDEV_LOCK`
names another file), so two builds never recreate DDEV's router at once. The builder waits for the portal by asking it
again, not by sleeping. Two optional keys in `core/config/plugin.authelia.settings.yml` set how long: `wait` (the
seconds it waits for the portal to answer, 120 by default) and `lock_wait` (the seconds it waits for the lock, 1800).

### Work on a site

```bash
bash cmd-tools-authelia-cli.sh autheliasite                          # release, addresses, mail, served, what it holds
bash cmd-tools-authelia-cli.sh autheliasite --authelia "storage user totp export csv --file /dev/stdout"
bash cmd-tools-authelia-cli.sh autheliasite --restart                # the portal started again
bash cmd-tools-authelia-cli.sh autheliasite --logs                   # the end of the web container's log
bash cmd-tools-authelia-cli.sh autheliasite --counts                 # the accounts, the one-time codes, the mails
```

`--authelia` runs the portal's own command line in the web container, with the site's configuration. A value that
starts with a dash is joined to the flag with `=` (`--authelia="--version"`), or the tool takes it for an option of
its own.

### Test a site

```bash
bash cmd-tools-testing.sh autheliasite                  # webship-js, the step pack, the accounts, the settings, a first feature
bash cmd-tools-testing.sh autheliasite --run            # run the suite in the container
bash cmd-tools-testing.sh autheliasite --run --path tests/features/site.feature
```

`cmd-tools-testing.sh` is the workspace's own. For a site it also adds `@webship-js/authelia-steps` to
`package.json`, lists its step definitions in `cucumber.js` after webship-js's own, writes the users registry of the
default accounts (with the keys of their one-time codes), the pack's settings (`portal`: the portal's address, the
mail catcher, the waits), the tags that keep the pack's assertions that must fail out of a normal run, the console
lines to ignore (a refused page, a refused password) and the site's address in place of the starter's
`http://localhost:8080`. It places `tests/features/site.feature` when the project has none. Run it again and it adds
what is missing and keeps what you changed.

A scenario of your own reads like this one, from the step pack's phrases (the skill `authelia-scenarios` lists them by
area):

```gherkin
Feature: The reports need both factors
  Scenario: The password, then the one-time code
    When I open the protected page "/secure/"
    Then I should be sent to the sign-in portal
    When I sign in as "user"
    Then I should be asked for a one-time code
    When I enter the one-time code of "user"
    Then I should be on the protected page "/secure/"
    And I should be signed in as "user" with two factors
```

`tests/features/site.feature` and the features of the step pack pass on a site built with `--install --add-users`.

## The AI items

`ai/` in the package holds one folder per kind, the manifest's `ai` block names each item, and `--install` places
it in the workspace folder of that kind.

| Kind | Item | Use it to |
| --- | --- | --- |
| Agent | `authelia-site-builder` | Build, maintain or remove a site with the commands above, in containers only |
| Agent | `authelia-tester` | Set the testing stack up, look at the site in the Playwright MCP browser first, write scenarios from the pack's steps and run them; it never writes a platform name into a step phrase |
| Skill | `authelia-scenarios` | Write a scenario from phrases that exist: the pack's steps by area, the traps found on a real site, and three features that pass on a site with the default accounts |
| Command | `/authelia-test <site> [feature or @tag]` | Run the suite of a site from inside a session: set up when missing, match every step, run, report what failed and why |
| Prompt | `authelia-build-and-test` | Start a session that builds a site, says what it is, sets the testing stack up and runs the first feature |
| Prompt | `authelia-scenarios-for-an-area` | Start a session that writes and runs the scenarios of one area of a site |

After `--install` each is in its folder on the dashboard. **Install** there puts an agent, a skill or a command
into Claude Code (`~/.claude/agents`, `~/.claude/skills`, `~/.claude/commands`), or from the command line:

```bash
cd ~/workspace/ai-agents   && bash cmd-tools-ai-items.sh authelia-tester --install
cd ~/workspace/ai-skills   && bash cmd-tools-ai-items.sh authelia-scenarios --install
cd ~/workspace/ai-commands && bash cmd-tools-ai-items.sh authelia-test --install
```

A prompt is not installed: it is the whole `claude …` launch command of a new session, and the dashboard's
**New screen** form lists it as a template. By hand, fill the placeholders in and run the command of the file from
the folder it names.

The items are written for any AI CLI, with Claude Code as the default shape: the frontmatter and the file layout
are Claude Code's, the body of each item is plain Markdown that names no tool or feature of one CLI, a command says
in words what its arguments are, and the text between the triple quotes of a prompt can be given to another AI CLI
as it is.

Every step phrase the items show is checked against the definitions of the step pack and of webship-js
(`tests/fixtures/step-definitions.txt`), and every command and flag against the plugin's own.

## Develop it

```bash
npm install     # builds dist/ (TypeScript)
npm run lint
npm test        # the manifest, the commands, the AI items, the functions against a scaffolded project
```

CI runs the same on Node.js 24 and 26, parses every shell script, and runs the plugin's `features/authelia.feature`
against a dashboard with this plugin installed (`webship/workspace/.github/workflows/plugin-browser-suite.yml`).

## Languages

The strings this plugin draws are in `i18n/en.json`, written from the sources by the core's extractor, and translated in `i18n/ar.json`, which the manifest's `translations` ships. On a dashboard drawn in Arabic the plugin's menus, pages and settings labels are in Arabic; an older dashboard shows the English text.

After changing a text a person reads, run `WORKSPACE_APP=<core>/core/workspace-app npm run i18n` and add its translation to each catalog: `npm test` fails on a string that is not in the catalogs.

## Sponsor

Webship-js, its step packs, Webship Workspace and its plugins are free and open source. If they help your team, please [sponsor Webship](https://webship.co/sponsor). Sponsorship keeps them working with every new release of the platforms they test.

---

Logo: [Simple Icons](https://simpleicons.org) 16.37.0, the Authelia icon (its source is the Authelia repository,
Apache-2.0; [branding guide](https://www.authelia.com/reference/guides/branding)), coloured #113155.
