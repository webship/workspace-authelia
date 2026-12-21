import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const FUNCTIONS = path.join(PKG, 'scripts', 'functions', 'fun-authelia.sh');

// The cucumber.js webship-js scaffolds, as far as the testing hook reads it.
const SCAFFOLD = `module.exports = {
  default: {
    requireModule: ['tsx/cjs'],
    require: [
      'node_modules/webship-js/tests/step-definitions/**/*.js',          // Webship-js core step definitions.
      'tests/step-definitions/**/*.js',                                  // Your custom step definitions.
    ],
    paths: ['tests/features/**/*.feature'],
    worldParameters: {
      launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',
    },
  },
};
`;

/**
 * A project folder with the testing stack scaffolded, and the tooling folder the installer would have filled. A site
 * of this plugin has the builder's .ddev/config.authelia.yaml; `installed` says whether it was built with --install
 * (the marker .ddev/authelia/installed).
 */
function project(kind: 'authelia' | 'drupal', installed = true) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'authelia-plugin-'));
  const dir = path.join(root, 'dev', 'site1');
  fs.mkdirSync(path.join(dir, '.ddev', 'authelia'), { recursive: true });
  fs.writeFileSync(path.join(dir, '.ddev', 'config.yaml'), `name: site1\ntype: ${kind === 'drupal' ? 'drupal11' : 'php'}\n`);
  if (kind === 'authelia') {
    fs.writeFileSync(path.join(dir, '.ddev', 'config.authelia.yaml'), 'web_extra_daemons:\n  - name: portal\n');
    if (installed) fs.writeFileSync(path.join(dir, '.ddev', 'authelia', 'installed'), '');
  }
  fs.writeFileSync(path.join(dir, 'cucumber.js'), SCAFFOLD);
  fs.writeFileSync(path.join(dir, 'package.json'), JSON.stringify({ name: 'site1', devDependencies: { 'webship-js': '^2.0.21' } }, null, 2));
  const scripts = path.join(root, 'core', 'scripts');
  const plugin = path.join(scripts, 'plugins', 'authelia');
  fs.mkdirSync(plugin, { recursive: true });
  fs.copyFileSync(path.join(PKG, 'testing/site.feature'), path.join(plugin, 'site.feature'));
  return { root, dir, scripts };
}

/**
 * Run bash with the plugin's functions sourced and `ddev` replaced by a recorder of its command lines. When the users
 * file is written, the recorder notes the accounts asked for and the mode of the password file (both are deleted
 * after).
 */
function bash(script: string, env: Record<string, string> = {}) {
  const fake = [
    'ddev() {',
    '  echo "ddev $*" >> "${DDEV_LOG:-/dev/null}" ;',
    '  case "$*" in *write-users.sh*)',
    '    cut -d"|" -f1,4 .ddev/authelia/accounts.list | sed "s/^/account /" >> "${DDEV_LOG:-/dev/null}" ;',
    '    echo "password file $(stat -c %a .ddev/authelia/.site-password)" >> "${DDEV_LOG:-/dev/null}" ;;',
    '  esac ;',
    '  if [ ! -t 0 ] ; then cat > /dev/null ; fi ;',
    '  return 0 ;',
    '}',
  ].join('\n');
  return spawnSync('bash', ['-c', `${fake}\nsource ${FUNCTIONS}\n${script}`], { encoding: 'utf8', env: { ...process.env, ...env } });
}

test('the default accounts: administrator in admins, user, member and recovery in users, two with one-time code keys, the shared test password', () => {
  const p = project('authelia');
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' };
  const r = bash('set_authelia_users ; echo "${users[*]}" ; echo "$user_administrator_role $user_member_role" ; echo "$user_administrator_otp $user_user_otp ${user_member_otp:-none}" ; echo "$user_user_display" ; echo "$user_administrator_password"', env);
  assert.strictEqual(r.status, 0, r.stderr);
  const [list, roles, keys, display, password] = r.stdout.trim().split('\n');
  assert.strictEqual(list, 'administrator user member recovery');
  assert.strictEqual(roles, 'admins,users users');
  assert.strictEqual(keys, 'WEBSHIPADMINISTRATORONETIMECODEA WEBSHIPUSERACCOUNTONETIMECODEAAA none');
  assert.strictEqual(display, 'Uma User');
  assert.strictEqual(password, 'dD.123123ddd', 'the workspace\'s shared test password');
});

test('the default accounts are the ones of the step pack\'s site (site/accounts.txt)', () => {
  const fixture = fs.readFileSync(path.join(PKG, 'tests', 'fixtures', 'accounts.txt'), 'utf8').split('\n').filter((l) => l && !l.startsWith('#'));
  const r = bash('set_authelia_users ; for u in "${users[@]}" ; do d="user_${u}_display" ; m="user_${u}_mail" ; g="user_${u}_role" ; o="user_${u}_otp" ; echo "$u|${!d}|${!m}|${!g}|${!o}" ; done');
  assert.strictEqual(r.status, 0, r.stderr);
  assert.deepStrictEqual(r.stdout.trim().split('\n'), fixture);
});

test('the core\'s tools write the accounts into the users file in the container, and never print the password', () => {
  const p = project('authelia');
  const log = path.join(p.root, 'ddev.log');
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1', DDEV_LOG: log };
  const add = bash('authelia_wait() { return 0 ; } ; set_authelia_users ; add_authelia_users', env);
  assert.strictEqual(add.status, 0, add.stderr + add.stdout);
  assert.match(add.stdout, /User name: member/);
  assert.match(add.stdout, /One-time code: set up with its key/);
  assert.doesNotMatch(add.stdout, /dD\.123123ddd/, 'the password is not printed');
  let calls = fs.readFileSync(log, 'utf8');
  assert.match(calls, /account administrator\|admins,users\naccount user\|users\naccount member\|users\naccount recovery\|users/);
  assert.match(calls, /password file 600/, 'the password file is its owner\'s only');
  assert.match(calls, /storage user totp generate user --secret WEBSHIPUSERACCOUNTONETIMECODEAAA/);
  assert.doesNotMatch(calls, /dD\.123123ddd/, 'the password is on no command line');
  assert.ok(!fs.existsSync(path.join(p.dir, '.ddev', 'authelia', '.site-password')), 'the password file is deleted');
  fs.writeFileSync(log, '');
  const cancel = bash('set_authelia_users ; distribution_name=authelia ; declare -f cancel_${distribution_name}_users > /dev/null && cancel_${distribution_name}_users', env);
  assert.strictEqual(cancel.status, 0, cancel.stderr);
  assert.doesNotMatch(cancel.stdout, /User name: administrator/, 'the first account stays');
  calls = fs.readFileSync(log, 'utf8');
  assert.match(calls, /account administrator\|admins,users\npassword file/, 'the users file keeps the first account only');
  assert.match(calls, /storage user totp delete user/);
});

test('a site built without --install: the tools say so', () => {
  const p = project('authelia', false);
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1', DDEV_LOG: path.join(p.root, 'ddev.log') };
  const add = bash('set_authelia_users ; add_authelia_users', env);
  assert.notStrictEqual(add.status, 0);
  assert.match(add.stdout, /built without --install/);
});

test('the builder refuses a release that is not one, a bad name, and --add-users alone, before it changes anything', () => {
  const p = project('authelia');
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', DDEV_LOG: path.join(p.root, 'ddev.log') };
  const fn = 'trim_project_name() { : ; } ; drop_database() { echo dropped ; } ; ddev_nodejs_version() { echo 24 ; } ; ddev_up() { : ; } ;';
  const tag = bash(`${fn} authelia_build`, { ...env, PROJECT_NAME: 'site2', SERVER_VERSION: 'latest' });
  assert.notStrictEqual(tag.status, 0);
  assert.match(tag.stdout, /takes a release of the portal such as 4\.39\.28/);
  const name = bash(`${fn} authelia_build`, { ...env, PROJECT_NAME: 'My_Site' });
  assert.notStrictEqual(name.status, 0);
  assert.match(name.stdout, /must be small letters, digits and dashes/);
  const users = bash(`${fn} authelia_build`, { ...env, PROJECT_NAME: 'site3', ADD_USERS: 'yes', INSTALL: 'no' });
  assert.notStrictEqual(users.status, 0);
  assert.match(users.stdout, /--add-users needs --install/);
  for (const r of [tag, name, users]) assert.doesNotMatch(r.stdout, /dropped/, 'nothing was dropped');
});

test('the site files of the step pack become the app, the portal\'s configuration with the project\'s addresses, nginx\'s, the claim file and secrets of their owner only', () => {
  const p = project('authelia', false);
  const site = path.join(p.dir, '.ddev', 'authelia', 'site');
  for (const [f, body] of Object.entries({
    'app/index.php': '<?php echo "Home";',
    'authelia/configuration.yml': "authelia_url: '@PORTAL_URL@'\ndefault_redirection_url: '@APP_URL@'\ndomain: '@COOKIE_DOMAIN@'\n",
    'ddev/config.authelia.yaml': 'web_extra_daemons:\n  - name: portal\n',
    'ddev/nginx-site.conf': 'server_name @APP_HOST@;\nserver_name @PORTAL_HOST@;\n',
  })) {
    fs.mkdirSync(path.dirname(path.join(site, f)), { recursive: true });
    fs.writeFileSync(path.join(site, f), body);
  }
  const r = bash(`PROJECT_NAME=site1 authelia_write_site "${p.dir}"`);
  assert.strictEqual(r.status, 0, r.stderr);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'app', 'index.php'), 'utf8'), '<?php echo "Home";');
  assert.strictEqual(fs.readFileSync(path.join(p.dir, '.ddev', 'authelia', 'configuration.yml'), 'utf8'), "authelia_url: 'https://auth.site1.ddev.site'\ndefault_redirection_url: 'https://site1.ddev.site/'\ndomain: 'site1.ddev.site'\n");
  assert.strictEqual(fs.readFileSync(path.join(p.dir, '.ddev', 'nginx_full', 'nginx-site.conf'), 'utf8'), 'server_name site1.ddev.site;\nserver_name auth.site1.ddev.site;\n');
  assert.match(fs.readFileSync(path.join(p.dir, '.ddev', 'config.authelia.yaml'), 'utf8'), /- name: portal/);
  for (const secret of ['jwt', 'session', 'storage']) {
    const f = path.join(p.dir, '.ddev', 'authelia', 'secrets', secret);
    assert.match(fs.readFileSync(f, 'utf8'), /^[0-9a-f]{96}$/, `${secret}: 48 random bytes`);
    assert.strictEqual(fs.statSync(f).mode & 0o777, 0o600, `${secret} is its owner's only`);
  }
  assert.strictEqual(fs.statSync(path.join(p.dir, '.ddev', 'authelia', 'secrets')).mode & 0o777, 0o700);
  assert.match(fs.readFileSync(path.join(p.dir, '.ddev', 'docker-compose.authelia-memory.yaml'), 'utf8'), /mem_limit: 1g/);
});

test('the accounts of a users file are read at its first level, whatever the indent the portal wrote it with', () => {
  const p = project('authelia');
  fs.writeFileSync(path.join(p.dir, '.ddev', 'authelia', 'users.yml'), "users:\n    administrator:\n        displayname: Ada Admin\n        groups:\n            - admins\n    member:\n        displayname: Max Member\n");
  const r = bash(`authelia_accounts "${p.dir}"`);
  assert.strictEqual(r.stdout, 'administrator\nmember\n');
});

test('the testing hook adds the pack, the tags, the users registry with the code keys, the settings, the ignored lines and the address, once', () => {
  const p = project('authelia');
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' };
  const first = bash(`testing_configure_authelia "${p.dir}"`, env);
  assert.strictEqual(first.status, 0, first.stderr + first.stdout);
  const pkg = JSON.parse(fs.readFileSync(path.join(p.dir, 'package.json'), 'utf8'));
  assert.strictEqual(pkg.devDependencies['@webship-js/authelia-steps'], '^2.0.0');
  const cucumber = fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8');
  assert.match(cucumber, /'node_modules\/webship-js\/tests\/step-definitions\/\*\*\/\*\.js',.*\n\s+'node_modules\/@webship-js\/authelia-steps\/tests\/step-definitions\/\*\*\/\*\.js',/, 'the pack, after webship-js');
  assert.match(cucumber, /tags: process\.env\.CUCUMBER_TAGS \|\| 'not @wip and not @must-fail',/, 'the must-fail assertions are out of a normal run');
  assert.match(cucumber, /user: \{ username: 'user', password: process\.env\.SITE_PASSWORD \|\| 'dD\.123123ddd', name: 'Uma User', email: 'user@example\.com', otpSecret: 'WEBSHIPUSERACCOUNTONETIMECODEAAA' \},/, 'the users registry, with the key of the code');
  assert.match(cucumber, /member: \{ username: 'member', password: process\.env\.SITE_PASSWORD \|\| 'dD\.123123ddd', name: 'Max Member', email: 'member@example\.com' \},/);
  assert.match(cucumber, /portal: \{ url: process\.env\.PORTAL_URL \|\| null, mailUrl: process\.env\.MAIL_URL \|\| null, sessionCookie: 'authelia_session', rememberedAfter: 24, wait: 20, mailWait: 30 \},/, 'the settings of the pack');
  assert.match(cucumber, /process\.env\.LAUNCH_URL \|\| 'https:\/\/site1\.ddev\.site'/, 'the address of the site');
  assert.match(cucumber, /javascript: \{ mode: 'warn', levels: \['error'\], ignore: 'status of /, 'the console lines to ignore, in a javascript block of its own');
  const feature = fs.readFileSync(path.join(p.dir, 'tests', 'features', 'site.feature'), 'utf8');
  assert.match(feature, /When I enter the one-time code of "user"/, 'a first feature');
  const again = bash(`testing_configure_authelia "${p.dir}"`, env);
  assert.strictEqual(again.status, 0, again.stderr);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8'), cucumber, 'the second run changes nothing in cucumber.js');
});

test('the testing hook adds the console lines to ignore to a javascript block, as a regular expression that matches them', () => {
  const p = project('authelia');
  const src = SCAFFOLD.replace("launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',", "launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',\n      javascript: { mode: 'warn', levels: ['error'] },");
  fs.writeFileSync(path.join(p.dir, 'cucumber.js'), src);
  const r = bash(`testing_configure_authelia "${p.dir}"`, { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  const cucumber = fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8');
  const m = cucumber.match(/javascript: \{ ignore: '([^']+)',/);
  assert.ok(m, 'the ignore is in the javascript block');
  const re = new RegExp(m![1]);
  assert.ok(re.test('Failed to load resource: the server responded with a status of 401 (Unauthorized)'));
  assert.ok(re.test('AxiosError: Request failed with status code 401'));
  assert.ok(!re.test('Failed to load resource: the server responded with a status of 500 (Internal Server Error)'));
});

test('a site built without --install: the hook says its first feature needs the accounts', () => {
  const p = project('authelia', false);
  const r = bash(`testing_configure_authelia "${p.dir}"`, { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' });
  assert.strictEqual(r.status, 0, r.stderr);
  assert.match(r.stdout, /built without --install/);
});

test('the testing hook leaves a project of another platform alone', () => {
  const p = project('drupal');
  const r = bash(`testing_configure_authelia "${p.dir}"`, { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' });
  assert.strictEqual(r.status, 0, r.stderr);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8'), SCAFFOLD);
  assert.strictEqual(r.stdout, '');
});

test('cancel_authelia_users is found by the core\'s name (workspace#1154: the plugin\'s name has no dash)', () => {
  const r = bash('fn="authelia" ; declare -f "cancel_${fn//-/_}_users" > /dev/null && declare -f "cancel_authelia_users" > /dev/null && echo both');
  assert.strictEqual(r.stdout.trim(), 'both');
});
