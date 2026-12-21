#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The Authelia project in this workspace.')
parser.add_argument('-c', '--authelia',
                    default="_none_",
                    help='The portal\'s own command line, run in the web container with its configuration. A value that starts with a dash is joined to the flag with =. Example: --authelia "storage user totp export csv --file /dev/stdout"')
parser.add_argument('-r', '--restart',
                    action='store_true',
                    default=False,
                    help='Start the portal again.')
parser.add_argument('--logs',
                    action='store_true',
                    default=False,
                    help='Show the end of the web container\'s log.')
parser.add_argument('--counts',
                    action='store_true',
                    default=False,
                    help='Say what the site holds (the accounts, the one-time codes, the mails in the mail catcher), to compare test runs.')
ARGEOF
