/**
 * Authelia for Webship Workspace: a platform plugin.
 *
 * What the package carries is placed by the installer from the manifest: the builder and the CLI tool in the sites
 * folders, their functions and argparse under core/scripts/plugins/authelia/ (with the first feature of a site),
 * and its AI items (ai/ in this package) in the folder of their kind: the agents in AI Agents, the skill in AI Skills,
 * the command in AI Commands, the prompts in AI Prompts. The dashboard needs nothing drawn for it: the builder is in
 * the Build list because it is a cmd-*-project.sh, the row menus are the core's, the AI items are listed like any
 * other. What register() adds is what the assistant is told.
 *
 * Everything the dashboard is asked for goes through `api`; this package requires nothing from the dashboard's own
 * files, so it can be installed from npm and removed without a trace.
 */

import type { PluginApi } from '@webship.co/workspace-plugin-api';

/**
 * The plugin's name. An Authelia site is a DDEV project of type php (the protected app): the plugin claims it with
 * .ddev/config.authelia.yaml, and the core's tools call its functions under authelia.
 */
export const PLATFORM = 'authelia';

/** The commands the installer places in every sites folder. */
export const COMMANDS = ['cmd-authelia-project.sh', 'cmd-tools-authelia-cli.sh'];

/** The agents the installer places in the AI Agents folder. */
export const AGENTS = ['authelia-site-builder', 'authelia-tester'];

/** The skill the installer places in the AI Skills folder (a folder each, with its SKILL.md). */
export const SKILLS = ['authelia-scenarios'];

/** The slash command the installer places in the AI Commands folder. */
export const AI_COMMANDS = ['authelia-test'];

/** The prompts the installer places in the AI Prompts folder: each a whole launch command for a new session. */
export const PROMPTS = ['authelia-build-and-test', 'authelia-scenarios-for-an-area'];

/** What the assistant is told about Authelia in this workspace. */
export function assistantContext(): string {
  return [
    'Authelia (a plugin, @webship.co/workspace-authelia): a site of the open-source sign-in portal (the sign-in form, one-time codes as the second factor, access rules per page and group, the reset password mail) in front of a small protected PHP app is built with',
    '`bash cmd-authelia-project.sh <name> --install --add-users` from a sites folder (dev, test, sandboxes, demos):',
    'the official release (4.39.28 by default, with `--server-version`), checked against the release\'s checksums,',
    'run as a daemon of a DDEV project of type php with no database container (the file user backend and SQLite; the web container capped at 1 GB): the app at https://<name>.ddev.site, the portal at https://auth.<name>.ddev.site, its mail sent to the project\'s mail catcher (port 8026).',
    'Every build has the first account, administrator (group admins); `--install` sets up its one-time code with a known key; `--add-users` adds user (with a one-time code), member and recovery (group users), with the workspace\'s shared test password.',
    '`bash cmd-tools-authelia-cli.sh <name>` says what the site is; `--authelia="<command line>"` runs the portal\'s own command line in the web container,',
    '`--restart` starts it again, `--logs` shows its log, `--counts` lists what it holds.',
    '`bash cmd-tools-testing.sh <name>` sets up webship-js with the sign-in portal step pack; `--run` runs the suite.',
    `For Authelia work, hand over to the agents ${AGENTS.map((a) => `\`${a}\``).join(' and ')}.`,
    `The plugin also places the skill ${SKILLS.map((a) => `\`${a}\``).join(', ')} (the step pack's phrases, by area) in ai-skills/,`,
    `the command ${AI_COMMANDS.map((a) => `\`/${a} <site>\``).join(', ')} in ai-commands/ and the prompts ${PROMPTS.map((a) => `\`${a}\``).join(' and ')} in ai-prompts/.`,
    'Only the open-source portal: never a hosted service or a sign-in to any vendor; mail only to the project\'s mail catcher, made-up accounts only.',
  ].join(' ');
}

export function register(api: PluginApi): void {
  api.addAssistantContext(assistantContext);
}
