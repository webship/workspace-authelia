#!/usr/bin/env bash

# Installed by the authelia plugin (plugins.sh --install authelia); __WORKSPACE__ is the workspace it was installed into.
#
# The tools of an Authelia site of this workspace, in its container: what the site is, the portal's own command line
# (such as storage user totp export csv), a restart, the log, and what it holds.

# Bootstrap.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

distribution_name="authelia";

ARGPARSE_DESCRIPTION="The tools of an Authelia site of __WORKSPACE__: status, its command line, the restart, the log, the counts"
source ${WORKSPACE_SCRIPTS}/plugins/authelia/args/arg-authelia-cli.sh || exit 1 ;

shift $#;

authelia_cli_tool ;
