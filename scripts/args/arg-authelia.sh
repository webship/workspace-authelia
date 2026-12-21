#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The name of the project: its folder, its DDEV project and its host name (the portal answers at auth.<name>.ddev.site).')
parser.add_argument('-i', '--install',
                    action='store_true',
                    default=False,
                    help='Set the portal up the way the step pack needs: the one-time code of the first account (administrator, the workspace\'s shared test password) set up with its key. Without it administrator signs in with the password only.')
parser.add_argument('-a', '--add-users',
                    action='store_true',
                    default=False,
                    help='With --install, add the accounts user (with a one-time code), member and recovery in the group users.')
parser.add_argument('-v', '--server-version',
                    default="",
                    help='The release of the portal, 4.39.28 (the current one) by default. Example: --server-version 4.39.28')
parser.add_argument('-l', '--launch',
                    action='store_true',
                    default=False,
                    help='Open the app when it is ready.')
ARGEOF
