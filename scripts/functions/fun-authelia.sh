#!/usr/bin/env bash

# Authelia for the Webship Workspace: run the open-source sign-in portal (its own release binary, checked against the
# release's checksums) in front of a small protected app, set it up the way its step pack was proven (the file user
# backend, SQLite, one-time codes, the mail to the project's mail catcher, accounts in groups), run its own command
# line, and wire its step pack into the testing setup.
#
# Placed by `plugins.sh --install authelia` in core/scripts/plugins/authelia/functions/, where bootstrap sources it
# after the core's own functions. Everything runs in the project's containers (DDEV by default), never on the host:
# the portal is .ddev/authelia/bin/authelia, run by the web container as a daemon on 127.0.0.1:9091 beside nginx, which
# serves the app at https://<name>.ddev.site (each request checked by the portal first) and the portal at
# https://auth.<name>.ddev.site. Its mail goes to the mail catcher every DDEV web container has (SMTP on
# 127.0.0.1:1025, the inbox at port 8026 of the project's address). The app, the portal's configuration and nginx's
# come from the step pack's site/ folder, so the Workspace's site is the one the pack was proven on.
#
# DDEV has no project type for the portal, so an Authelia project is recognised by a file (.ddev/config.authelia.yaml,
# written by the builder), and four names are the ones the core's tools look for:
#   set_authelia_users          the default accounts                 (cmd-tools-add-users.sh <project> authelia)
#   add_authelia_users          writes them into the users file      (the same tool, and --add-users of the builder)
#   cancel_authelia_users       removes user, member and recovery    (cmd-tools-cancel-users.sh <project> authelia)
#   testing_configure_authelia  the step pack in the testing stack   (cmd-tools-testing.sh <project>)

# The step pack an Authelia project is tested with, the release line it is required at, and where the site files come
# from: the pack's site/ folder, from npm, or from the tarball or folder AUTHELIA_STEPS_SOURCE names.
readonly AUTHELIA_STEPS_PACKAGE='@webship-js/authelia-steps';
readonly AUTHELIA_STEPS_VERSION='^2.0.0';

# The release of the portal a project is made with (the release the step pack was proven on).
readonly AUTHELIA_DEFAULT_RELEASE='4.39.28';

# The PHP of the protected app.
readonly AUTHELIA_PHP_VERSION='8.3';

# The default accounts, in the groups of the portal's access rules. administrator is the first account: every build
# has it (the portal does not start with no account). The password is the workspace's shared test password. Two
# accounts get a one-time code, set up with a known key (base32), the way an authenticator app holds one: the step
# pack works out their codes from it (otpSecret of the users registry).
function set_authelia_users() {
  users=(administrator user member recovery);
  local user ;
  for user in "${users[@]}" ; do
    printf -v "user_${user}_name" '%s' "${user}" ;
    printf -v "user_${user}_mail" '%s' "${user}@example.com" ;
    printf -v "user_${user}_password" '%s' 'dD.123123ddd' ;
    printf -v "user_${user}_otp" '%s' '' ;
  done
  user_administrator_display='Ada Admin' ;
  user_user_display='Uma User' ;
  user_member_display='Max Member' ;
  user_recovery_display='Rae Recovery' ;
  user_administrator_role='admins,users' ;
  user_user_role='users' ;
  user_member_role='users' ;
  user_recovery_role='users' ;
  user_administrator_otp='WEBSHIPADMINISTRATORONETIMECODEA' ;
  user_user_otp='WEBSHIPUSERACCOUNTONETIMECODEAAA' ;
}

# Is this folder an Authelia project? The builder leaves .ddev/config.authelia.yaml in it.
function authelia_is_project() {
  [ -f "${1}/.ddev/config.authelia.yaml" ] ;
}

# Was the portal set up the way the step pack needs (built with --install)?
function authelia_is_installed() {
  [ -f "${1:-.}/.ddev/authelia/installed" ] ;
}

# Go to the project a tool was asked about, or say why not.
function authelia_enter_project() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}";
  if [ ! -d "${project_path}" ] ; then
    echo "No project ${PROJECT_NAME} in ${WORKSPACE_ROOT}/${doc_name}." ;
    return 1 ;
  fi
  if ! authelia_is_project "${project_path}" ; then
    echo "${doc_name}/${PROJECT_NAME} is not an Authelia project (it has no .ddev/config.authelia.yaml)." ;
    return 1 ;
  fi
  cd "${project_path}" || return 1 ;
}

# A command in the web container, with stdin closed: an open stdin pipe keeps some tools waiting for input when a
# builder runs in the background.
function authelia_exec() {
  ddev exec "$*" < /dev/null ;
}

# The portal's own command line in the web container, with its configuration.
function authelia_portal() {
  authelia_exec "cd /var/www/html && .ddev/authelia/bin/authelia $* --config .ddev/authelia/configuration.yml" ;
}

# The release of the portal in the project.
function authelia_release() {
  authelia_exec 'cd /var/www/html && .ddev/authelia/bin/authelia --version 2>&1 | head -n 1' 2>/dev/null | sed -n 's/.*version \(v\{0,1\}[0-9][0-9.]*\).*/\1/p' | tr -d '\r' ;
}

# Start the portal again.
function authelia_restart() {
  ddev exec "supervisorctl restart webextradaemons:portal >/dev/null 2>&1; true" < /dev/null ;
}

# Wait until the portal answers its health check: curl asks again every two seconds until it answers, for up to
# plugin_authelia_wait seconds (core/config/plugin.authelia.settings.yml, 120 by default).
function authelia_wait() {
  local limit="${plugin_authelia_wait:-120}" ;
  [[ "${limit}" =~ ^[1-9][0-9]*$ ]] || limit=120 ;
  if ddev exec "curl -fsS --retry ${limit} --retry-delay 2 --retry-all-errors --retry-max-time ${limit} --max-time 10 http://127.0.0.1:9091/api/health 2>/dev/null | grep -q OK" < /dev/null > /dev/null 2>&1 ; then
    return 0 ;
  fi
  echo "The portal did not answer within ${limit} s; the last lines of the web container:" ;
  ddev logs -s web --tail 40 < /dev/null 2>&1 | tail -40 ;
  return 1 ;
}

# The site files of the step pack (site/: the app, the portal's configuration, nginx's, the accounts) into
# .ddev/authelia/site of the project: from the tarball or folder AUTHELIA_STEPS_SOURCE names, else from npm at the
# release line of this plugin (npm runs in the web container).
function authelia_fetch_site_files() {
  local project_path="$1" dir="$1/.ddev/authelia/site" ;
  rm -rf "${dir}" && mkdir -p "${dir}" || return 1 ;
  if [ -n "${AUTHELIA_STEPS_SOURCE:-}" ] && [ -d "${AUTHELIA_STEPS_SOURCE}/site" ] ; then
    cp -a "${AUTHELIA_STEPS_SOURCE}/site/." "${dir}/" || return 1 ;
  elif [ -n "${AUTHELIA_STEPS_SOURCE:-}" ] && [ -f "${AUTHELIA_STEPS_SOURCE}" ] ; then
    tar -xzf "${AUTHELIA_STEPS_SOURCE}" -C "${dir}" --strip-components=2 package/site || return 1 ;
  else
    ddev exec "cd /tmp && rm -f webship-js-authelia-steps-*.tgz && npm pack --silent '${AUTHELIA_STEPS_PACKAGE}@${AUTHELIA_STEPS_VERSION}' > /dev/null && tar -xzf webship-js-authelia-steps-*.tgz -C /var/www/html/.ddev/authelia/site --strip-components=2 package/site && rm -f webship-js-authelia-steps-*.tgz" < /dev/null || return 1 ;
  fi
  local file ;
  for file in app/index.php authelia/configuration.yml ddev/config.authelia.yaml ddev/nginx-site.conf ; do
    [ -f "${dir}/${file}" ] || { echo "The site files of ${AUTHELIA_STEPS_PACKAGE} (site/${file}) are missing." ; return 1 ; } ;
  done
}

# The portal's files from the site files: the app, its configuration with the project's addresses, nginx in front of
# the app (each request checked by the portal first), the daemon and the claim file, the secrets (random, read by the
# portal only) and the memory cap of the web container.
function authelia_write_site() {
  local project_path="$1" app_host="${PROJECT_NAME}.ddev.site" ;
  local portal_host="auth.${app_host}" site="$1/.ddev/authelia/site" ;
  rm -rf "${project_path}/app" && cp -R "${site}/app" "${project_path}/app" || return 1 ;
  mkdir -p "${project_path}/.ddev/nginx_full" "${project_path}/.ddev/authelia/data" "${project_path}/.ddev/authelia/secrets" || return 1 ;
  sed -e "s#@APP_HOST@#${app_host}#g" -e "s#@PORTAL_HOST@#${portal_host}#g" "${site}/ddev/nginx-site.conf" > "${project_path}/.ddev/nginx_full/nginx-site.conf" || return 1 ;
  sed -e "s#@PORTAL_URL@#https://${portal_host}#g" -e "s#@APP_URL@#https://${app_host}/#g" -e "s#@COOKIE_DOMAIN@#${app_host}#g" \
    "${site}/authelia/configuration.yml" > "${project_path}/.ddev/authelia/configuration.yml" || return 1 ;
  cp "${site}/ddev/config.authelia.yaml" "${project_path}/.ddev/config.authelia.yaml" || return 1 ;
  local secret ;
  for secret in jwt session storage ; do
    [ -s "${project_path}/.ddev/authelia/secrets/${secret}" ] && continue ;
    ( umask 077 ; od -An -tx1 -N48 /dev/urandom | tr -d ' \n' > "${project_path}/.ddev/authelia/secrets/${secret}" ) || return 1 ;
  done
  chmod 700 "${project_path}/.ddev/authelia/secrets" ;
  cat > "${project_path}/.ddev/docker-compose.authelia-memory.yaml" <<'YAMLEOF'
# The memory cap of the web container (the app, nginx, the mail catcher and the portal), so a build on a shared machine
# never takes more than its share. Written by the Authelia builder of the workspace.
services:
  web:
    mem_limit: 1g
YAMLEOF
}

# The release for the container's architecture, checked against the release's own checksums: only the portal's
# binary is kept.
function authelia_fetch_binary() {
  local release="$1" ;
  authelia_exec "set -e; mkdir -p /var/www/html/.ddev/authelia/bin; cd /var/www/html/.ddev/authelia/bin; case \"\$(uname -m)\" in x86_64) arch=amd64 ;; aarch64) arch=arm64 ;; *) echo \"No release for \$(uname -m)\" >&2; exit 1 ;; esac; \
tgz=authelia-v${release}-linux-\${arch}.tar.gz; base=https://github.com/authelia/authelia/releases/download/v${release}; \
curl -fsSL --retry 5 -o \"\$tgz\" \"\$base/\$tgz\"; curl -fsSL --retry 5 -o checksums.sha256 \"\$base/checksums.sha256\"; \
grep \" \$tgz\$\" checksums.sha256 | sha256sum -c - >/dev/null; tar -xzf \"\$tgz\"; rm -f \"\$tgz\" checksums.sha256 *.service *.conf config.template.yml; chmod +x authelia" ;
}

# The users file of the portal: the accounts named (handles of set_authelia_users), with password hashes made in the
# web container from a file only its owner reads, deleted afterwards (never a command line). The portal watches the
# file and takes it again by itself.
function authelia_write_users() {
  local project_path="$1" ; shift ;
  local list="${project_path}/.ddev/authelia/accounts.list" user v_name v_display v_mail v_role ;
  : > "${list}" || return 1 ;
  for user in "$@" ; do
    v_name="user_${user}_name"; v_display="user_${user}_display"; v_mail="user_${user}_mail"; v_role="user_${user}_role";
    printf '%s|%s|%s|%s\n' "${!v_name}" "${!v_display}" "${!v_mail}" "${!v_role}" >> "${list}" ;
  done
  ( umask 077 ; printf '%s\n' "${user_administrator_password}" > "${project_path}/.ddev/authelia/.site-password" ) || return 1 ;
  cat > "${project_path}/.ddev/authelia/write-users.sh" <<'SHEOF'
#!/usr/bin/env bash
# Writes the users file of the portal from accounts.list. Written by the Authelia builder of the workspace.
set -eu
cd /var/www/html/.ddev/authelia
{
  echo '# The accounts of the site, written by the workspace. The portal rewrites a password here when it is reset.'
  echo 'users:'
  while IFS='|' read -r username name email groups; do
    [ -n "$username" ] || continue
    hash="$(openssl passwd -6 -stdin < .site-password)"
    echo "  ${username}:"
    echo "    disabled: false"
    echo "    displayname: '${name}'"
    echo "    password: '${hash}'"
    echo "    email: '${email}'"
    echo "    groups:"
    for group in ${groups//,/ }; do echo "      - '${group}'"; done
  done < accounts.list
} > users.yml.new
mv users.yml.new users.yml
rm -f .site-password accounts.list
SHEOF
  local status=0 ;
  authelia_exec 'bash /var/www/html/.ddev/authelia/write-users.sh' || status=1 ;
  rm -f "${project_path}/.ddev/authelia/.site-password" "${list}" "${project_path}/.ddev/authelia/write-users.sh" ;
  return ${status} ;
}

# The accounts the users file holds now.
function authelia_accounts() {
  awk '/^users:/ { inside = 1; next } inside && /^[^ #]/ { inside = 0 }
       inside && match($0, /^ +[A-Za-z0-9_.@-]+:[ ]*$/) { n = $0; sub(/[^ ].*/, "", n); d = length(n);
         if (!indent) indent = d; if (d == indent) { k = $0; gsub(/[ :]/, "", k); print k } }' "${1:-.}/.ddev/authelia/users.yml" 2>/dev/null ;
}

# The one-time codes of the accounts named that have a key: set up again with that key, with the portal's own command
# line (in its SQLite storage). An account named without a key loses its code.
function authelia_write_codes() {
  local user v_otp ;
  for user in "$@" ; do
    v_otp="user_${user}_otp" ;
    authelia_portal storage user totp delete "${user}" > /dev/null 2>&1 || true ;
    [ -z "${!v_otp}" ] && continue ;
    authelia_portal storage user totp generate "${user}" --secret "${!v_otp}" --issuer "'Webship test portal'" > /dev/null || return 1 ;
    echo "  ${user}: a one-time code is set up" ;
  done
}

# What the site holds, to compare test runs: the accounts, the one-time codes, the mails in the mail catcher.
function authelia_counts() {
  echo "accounts: $(authelia_accounts . | tr '\n' ' ')" ;
  echo "one-time codes: $(authelia_portal storage user totp export csv --file /dev/stdout 2>/dev/null | tail -n +2 | grep -v '^Successfully' | cut -d, -f2 | sort | tr '\n' ' ')" ;
  echo "mails in the catcher: $(authelia_exec 'curl -fsS http://127.0.0.1:8025/api/v1/messages?limit=1' 2>/dev/null | sed -n 's/.*"messages_count":\([0-9]*\).*/\1/p')" ;
}

# Build an Authelia project from nothing: the containers, the app and the portal's files from the step pack, the
# release, the first account; with --install the first account's one-time code (the setup the step pack needs); with
# --add-users the other accounts.
function authelia_build() {
  trim_project_name ;
  local release="${SERVER_VERSION:-${AUTHELIA_DEFAULT_RELEASE}}" ;
  if ! [[ "${release}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ; then
    echo "--server-version takes a release of the portal such as ${AUTHELIA_DEFAULT_RELEASE}, not \"${release}\"." ;
    exit 1 ;
  fi
  if ! [[ "${PROJECT_NAME}" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?$ ]] ; then
    echo "The project name \"${PROJECT_NAME}\" must be small letters, digits and dashes: it is the host name of the site." ;
    exit 1 ;
  fi
  if [ "${ADD_USERS}" == 'yes' ] && [ "${INSTALL}" != 'yes' ] ; then
    echo "--add-users needs --install: the accounts are set up the way the step pack needs them." ;
    exit 1 ;
  fi
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;

  cd ${WORKSPACE_ROOT}/${doc_name} || exit 1 ;

  authelia_ddev_locked drop_database ;
  rm -rf "${PROJECT_NAME}" ;
  mkdir -p "${PROJECT_NAME}/app" ;
  cd "${project_path}" || exit 1 ;

  # nginx and PHP for the app, no database container: the portal keeps its data in SQLite. The portal answers at
  # auth.<name>.ddev.site, the app at <name>.ddev.site.
  authelia_ddev_locked ddev config --project-type=php --docroot=app --project-name=${PROJECT_NAME} --php-version=${AUTHELIA_PHP_VERSION} \
    --webserver-type=nginx-fpm --omit-containers=db --additional-hostnames="auth.${PROJECT_NAME}" \
    --nodejs-version=$(ddev_nodejs_version) < /dev/null || exit 1 ;
  mkdir -p .ddev/authelia ;
  authelia_ddev_locked ddev_up start -y || exit 1 ;

  echo "Fetching the site files of ${AUTHELIA_STEPS_PACKAGE} (the app and the portal's configuration)." ;
  authelia_fetch_site_files "${project_path}" || exit 1 ;
  authelia_write_site "${project_path}" || exit 1 ;
  echo "Fetching the portal's release ${release} (checked against the release's checksums)." ;
  authelia_fetch_binary "${release}" || { echo "The release ${release} could not be fetched." ; exit 1 ; } ;

  set_authelia_users ;
  local accounts=(administrator) ;
  [ "${ADD_USERS}" == 'yes' ] && accounts=("${users[@]}") ;
  authelia_write_users "${project_path}" "${accounts[@]}" || exit 1 ;
  # The daemon, nginx's server blocks and the memory cap are read when the project starts.
  authelia_ddev_locked ddev_up restart || exit 1 ;
  authelia_wait || exit 1 ;

  if [ "${INSTALL}" == 'yes' ] ; then
    authelia_write_codes "${accounts[@]}" || exit 1 ;
    touch .ddev/authelia/installed ;
    echo "${doc_name} ${PROJECT_NAME} has been built and is served: the portal $(authelia_release) in front of the app, the accounts $(authelia_accounts . | tr '\n' ' ')with the workspace's shared test password." ;
  else
    echo "${doc_name} ${PROJECT_NAME} has been built and is served: the portal $(authelia_release) in front of the app, the account administrator (the password only, no one-time code yet)." ;
  fi
  echo "Go to https://${PROJECT_NAME}.ddev.site (the portal: https://auth.${PROJECT_NAME}.ddev.site, its mail: https://${PROJECT_NAME}.ddev.site:8026)" ;

  if [ "${LAUNCH}" == 'yes' ] ; then
    ddev launch ;
  fi

  cd ${WORKSPACE_ROOT}/${doc_name};
}

# Write the default accounts into the users file of the portal (all of them: an account that is there already gets the
# shared password again) and set up their one-time codes with their keys.
function add_authelia_users() {
  authelia_enter_project || return 1 ;
  if ! authelia_is_installed . ; then
    echo "${PROJECT_NAME} was built without --install: build it again with --install." ;
    cd ${WORKSPACE_ROOT}/${doc_name}; return 1 ;
  fi
  local user v_name v_mail v_role v_otp ;
  for user in "${users[@]}" ; do
    v_name="user_${user}_name"; v_mail="user_${user}_mail"; v_role="user_${user}_role"; v_otp="user_${user}_otp";
    echo " ---------------------------------------------------------------- ";
    echo "      User name: ${!v_name}";
    echo "      User mail: ${!v_mail}";
    echo "  User password: the workspace's shared test password";
    echo "    User groups: ${!v_role}";
    echo "  One-time code: $([ -n "${!v_otp}" ] && echo 'set up with its key' || echo 'none')";
    echo " ================================================================= ";
  done
  local status=0 ;
  if ! ddev describe -j 2>/dev/null | grep -q '"status":"running"' ; then
    authelia_ddev_locked ddev start -y < /dev/null || status=1 ;
  fi
  { authelia_write_users "$(pwd)" "${users[@]}" && authelia_wait > /dev/null && authelia_write_codes "${users[@]}" ; } || status=1 ;
  cd ${WORKSPACE_ROOT}/${doc_name};
  return ${status} ;
}

# Remove the default accounts user, member and recovery from the users file, and their one-time codes; the first
# account stays.
function cancel_authelia_users() {
  authelia_enter_project || return 1 ;
  if ! authelia_is_installed . ; then
    echo "${PROJECT_NAME} was built without --install." ;
    cd ${WORKSPACE_ROOT}/${doc_name}; return 1 ;
  fi
  local user v_name others=() ;
  for user in "${users[@]}" ; do
    [ "${user}" == 'administrator' ] && continue ;
    others+=("${user}") ;
    v_name="user_${user}_name";
    echo " ---------------------------------------------------------------- ";
    echo "      User name: ${!v_name}";
    echo " ================================================================= ";
  done
  local status=0 ;
  authelia_write_users "$(pwd)" administrator || status=1 ;
  for user in "${others[@]}" ; do
    authelia_portal storage user totp delete "${user}" > /dev/null 2>&1 || true ;
  done
  cd ${WORKSPACE_ROOT}/${doc_name};
  return ${status} ;
}

# What cmd-tools-authelia-cli.sh does: the first of --authelia, --restart, --logs, --counts that was asked for; with
# none of them, what the site is.
function authelia_cli_tool() {
  trim_project_name ;
  authelia_enter_project || exit 1 ;

  if ! ddev describe -j 2>/dev/null | grep -q '"status":"running"' ; then
    authelia_ddev_locked ddev start -y < /dev/null || exit 1 ;
  fi

  if [ ! "${AUTHELIA}" == '_none_' ] ; then
    # Unquoted on purpose: --authelia "storage user totp export csv" is the portal's own command line.
    authelia_portal ${AUTHELIA} ;
    exit $? ;
  fi

  if [ "${RESTART}" == 'yes' ] ; then
    authelia_restart ;
    authelia_wait || exit 1 ;
    echo "The portal $(authelia_release): served again at https://auth.${PROJECT_NAME}.ddev.site" ;
  elif [ "${LOGS}" == 'yes' ] ; then
    ddev logs -s web --tail 100 < /dev/null ;
  elif [ "${COUNTS}" == 'yes' ] ; then
    authelia_counts ;
  else
    echo "${doc_name}/${PROJECT_NAME}: the portal $(authelia_release) at https://auth.${PROJECT_NAME}.ddev.site, in front of https://${PROJECT_NAME}.ddev.site" ;
    echo "" ;
    echo "Mail: the project's mail catcher, https://${PROJECT_NAME}.ddev.site:8026" ;
    echo "Served: $(ddev exec "curl -fsS http://127.0.0.1:9091/api/health 2>/dev/null | grep -q OK" < /dev/null > /dev/null 2>&1 && echo 'yes' || echo 'no: serve it again with --restart')" ;
    authelia_counts ;
  fi
  cd ${WORKSPACE_ROOT}/${doc_name};
}

# The step pack in the testing stack of an Authelia project. The core's testing_configure calls this in the project
# folder once webship-js is scaffolded and before the dependencies are installed; for a project that is not Authelia
# it changes nothing.
#
# It adds the pack to package.json, lists its step definitions in cucumber.js after webship-js's own, gives cucumber.js
# the tags that keep the pack's assertions that must fail out of a normal run, the users registry of the default
# accounts (with the keys of their one-time codes), the pack's settings block, the console lines to ignore and the
# site's address, and writes a first feature when the project has none of its own. Every part is skipped when it is
# already there, so a second run adds what the first missed and never resets a suite.
function testing_configure_authelia() {
  local project_path="$1";
  authelia_is_project "${project_path}" || return 0 ;
  if [ ! -f "${project_path}/cucumber.js" ] || [ ! -f "${project_path}/package.json" ] ; then
    echo "  authelia: cucumber.js is not here yet — run the testing setup again once webship-js is scaffolded." ;
    return 1 ;
  fi

  echo "Adding the Authelia step pack (${AUTHELIA_STEPS_PACKAGE} ${AUTHELIA_STEPS_VERSION}).";
  set_authelia_users ;
  local site_name rows="" user v_display v_mail v_otp ;
  site_name="$(sed -n 's/^name:[[:space:]]*"\{0,1\}\([A-Za-z0-9._-]*\)"\{0,1\}[[:space:]]*$/\1/p' "${project_path}/.ddev/config.yaml" | head -n 1)" ;
  for user in "${users[@]}" ; do
    v_display="user_${user}_display"; v_mail="user_${user}_mail"; v_otp="user_${user}_otp" ;
    rows="${rows}${user}|${!v_display}|${!v_mail}|${!v_otp}"$'\n' ;
  done

  python3 - "${project_path}" "${AUTHELIA_STEPS_PACKAGE}" "${AUTHELIA_STEPS_VERSION}" "https://${site_name:-${PROJECT_NAME}}.ddev.site" "${rows}" <<'PYEOF' || return 1
import json, os, re, sys

project, pack, version, address, rows = sys.argv[1:6]

# package.json: the pack as a dev dependency, at the release line this plugin was proven on.
pkg_file = project + '/package.json'
pkg = json.load(open(pkg_file))
if pack not in pkg.get('dependencies', {}) and pack not in pkg.get('devDependencies', {}):
    pkg.setdefault('devDependencies', {})[pack] = version
    open(pkg_file, 'w').write(json.dumps(pkg, indent=2) + '\n')
    print('  package.json: %s %s' % (pack, version))

cucumber_file = project + '/cucumber.js'
src = open(cucumber_file).read()
before = src

if ('node_modules/%s/' % pack) not in src:
    line = "'node_modules/%s/tests/step-definitions/**/*.js'," % pack
    last = None
    for m in re.finditer(r"^([ \t]*)'node_modules/(?:webship-js|@webship-js/[^/']+)/tests/step-definitions/[^']*',.*$", src, re.M):
        last = m
    opening = re.search(r"^([ \t]*)require:[ \t]*\[[ \t]*$", src, re.M)
    if last:
        src = src[:last.end()] + '\n' + last.group(1) + line + src[last.end():]
    elif opening:
        src = src[:opening.end()] + '\n' + opening.group(1) + '  ' + line + src[opening.end():]
    else:
        sys.exit("  cucumber.js has no require list this can add to. Add this line to it:\n    " + line)
    print('  %s: the step definitions of %s' % (os.path.basename(cucumber_file), pack))

default = re.search(r"^([ \t]*)default:[ \t]*\{[ \t]*$", src, re.M)
if not re.search(r"^[ \t]*tags:", src, re.M) and default:
    pad = default.group(1) + '  '
    block = [
        pad + "// The pack's assertions that must fail are no part of a normal run.",
        pad + "tags: process.env.CUCUMBER_TAGS || 'not @wip and not @must-fail',",
    ]
    src = src[:default.end()] + '\n' + '\n'.join(block) + src[default.end():]
    print('  %s: the tags that keep the assertions that must fail out of a normal run' % os.path.basename(cucumber_file))

world = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)
if not world:
    sys.exit("  cucumber.js has no worldParameters block to add the users registry to.")
pad = world.group(1) + '  '
added = []
if not re.search(r"^[ \t]*users:[ \t]*\{", src, re.M):
    lines = [pad + "// The users registry: the default accounts of the portal (cmd-tools-add-users.sh <project> authelia),",
             pad + "// with the workspace's shared test password (SITE_PASSWORD overrides it) and the keys of their one-time codes.",
             pad + "users: {"]
    for row in [r for r in rows.split('\n') if r]:
        handle, name, mail, otp = row.split('|')
        secret = ", otpSecret: '%s'" % otp if otp else ""
        lines.append(pad + "  %s: { username: '%s', password: process.env.SITE_PASSWORD || 'dD.123123ddd', name: '%s', email: '%s'%s }," % (handle, handle, name, mail, secret))
    lines.append(pad + "},")
    added.append('\n'.join(lines))
    print('  %s: the users registry (administrator, user, member, recovery)' % os.path.basename(cucumber_file))
if not re.search(r"^[ \t]*portal:[ \t]*\{", src, re.M):
    added.append(pad + "// The step pack's settings: the portal at auth.<the site's address>, the mail catcher at port 8026, the waits in seconds.\n"
                 + pad + "portal: { url: process.env.PORTAL_URL || null, mailUrl: process.env.MAIL_URL || null, sessionCookie: 'authelia_session', rememberedAfter: 24, wait: 20, mailWait: 30 },")
    print('  %s: the settings of the step pack (portal)' % os.path.basename(cucumber_file))
if added:
    src = src[:world.end()] + '\n' + '\n'.join(added) + src[world.end():]

# The console lines that are not the test's fault: the browser logs an error status of a page (a refused page, a 401
# of the portal's API after a refused password), and the portal's page logs the refusal of its own request.
ignore = "status of (401|403|404)|AxiosError: Request failed with status code (400|401|403)"
if 'AxiosError' not in src:
    js = re.search(r"^([ \t]*)javascript:[ \t]*\{", src, re.M)
    if js:
        src = src[:js.end()] + " ignore: '%s'," % ignore + src[js.end():]
    else:
        world = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)
        pad = world.group(1) + '  '
        src = src[:world.end()] + '\n' + pad + "javascript: { mode: 'warn', levels: ['error'], ignore: '%s' }," % ignore + src[world.end():]
    print('  %s: the console lines to ignore (refused pages and requests)' % os.path.basename(cucumber_file))

placeholder = "process.env.LAUNCH_URL || 'http://localhost:8080'"
if placeholder in src:
    src = src.replace(placeholder, "process.env.LAUNCH_URL || '%s'" % address)
    print('  %s: the address of the site (%s)' % (os.path.basename(cucumber_file), address))

if src != before:
    open(cucumber_file, 'w').write(src)
PYEOF

  # A first feature, when the project has none for the site yet.
  local feature="${WORKSPACE_SCRIPTS}/plugins/authelia/site.feature" ;
  if [ -f "${feature}" ] && [ ! -f "${project_path}/tests/features/site.feature" ] ; then
    mkdir -p "${project_path}/tests/features" && cp "${feature}" "${project_path}/tests/features/site.feature" \
      && echo "  tests/features/site.feature: a first feature for the sign-in, the one-time code, a refused page and the sign-out" ;
  fi
  if ! authelia_is_installed "${project_path}" ; then
    echo "  the site was built without --install: only administrator is there, with no one-time code; site.feature needs the accounts of --install --add-users" ;
  fi
}

# One ddev config, start, restart or delete at a time on this machine: each one can recreate DDEV's shared router,
# and two at once can leave it removed, taking every *.ddev.site address down. The lock is the one the dashboard and
# the core's ddev wrapper hold (WORKSPACE_DDEV_LOCK names another file); a caller that holds it already says so with
# DDEV_ROUTER_LOCK_HELD, and then it is not taken again. The wait for it is plugin_authelia_lock_wait seconds
# (core/config/plugin.authelia.settings.yml, 1800 by default). With no flock on the machine the command runs as before.
function authelia_ddev_locked() {
  local lock="${WORKSPACE_DDEV_LOCK:-${WORKSPACE_ROOT}/.ddev-router.lock}" wait="${plugin_authelia_lock_wait:-1800}" fd rc ;
  [[ "${wait}" =~ ^[0-9]+$ ]] || wait=1800 ;
  if [ -n "${DDEV_ROUTER_LOCK_HELD:-}" ] || ! command -v flock > /dev/null 2>&1 || ! { exec {fd}>> "${lock}" ; } 2> /dev/null ; then
    "$@" ;
    return $? ;
  fi
  if ! flock -x -n "${fd}" ; then
    echo "Waiting for another ddev config or start on this machine to finish (${lock})." ;
    if ! flock -x -w "${wait}" "${fd}" ; then
      exec {fd}>&- ;
      echo "The ddev lock ${lock} was not free after ${wait} s." ;
      return 1 ;
    fi
  fi
  ( exec {fd}>&- ; export DDEV_ROUTER_LOCK_HELD=1 ; "$@" ) ;
  rc=$? ;
  exec {fd}>&- ;
  return ${rc} ;
}
