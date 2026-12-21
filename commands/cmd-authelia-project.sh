#!/usr/bin/env bash

# workspace-name: Authelia (a sign-in portal with one-time codes, in front of a small app)

# Installed by the authelia plugin (plugins.sh --install authelia); __WORKSPACE__ is the workspace it was installed into.
#
# Build an Authelia site, the open-source sign-in portal, in containers: the official release, checked against the
# release's checksums, run in front of a small protected app (the step pack's) at https://<name>.ddev.site, the portal
# at https://auth.<name>.ddev.site, the file user backend and SQLite, its mail sent to the project's mail catcher. With
# --install the one-time code of the first account; with --add-users the accounts user, member and recovery.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

# Distribution.
distribution_name="authelia";
distribution_title="Authelia";
distribution_webroot="app";

ARGPARSE_DESCRIPTION="Build a ${distribution_title} project in __WORKSPACE__"
# The args file comes with the plugin: core/scripts/plugins/authelia/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/authelia/args/arg-authelia.sh || exit 1 ;

shift $#;

authelia_build ;
