# Changelog

## 1.0.1 (2026-12-27)

- #3 Take the network lock and wait without a sleep loop: `ddev config`, `ddev start` and the delete before a build
  hold the machine's ddev lock (the one the dashboard and the core's ddev wrapper hold), and the wait for the portal
  is curl asking again; `wait` and `lock_wait` in `core/config/plugin.authelia.settings.yml`.

## 1.0.0 (2026-12-21)

- First release: the Authelia builder (`cmd-authelia-project.sh`, the sign-in portal 4.39.28 from its official
  release, checked against the release's checksums, in front of the small protected app of `@webship-js/authelia-steps`
  in a DDEV project of type php with no database container: the file user backend, SQLite, the project's mail catcher,
  the default accounts and their one-time codes), the tool for the portal's command line
  (`cmd-tools-authelia-cli.sh`), the four user functions the core calls, the testing hook that wires the step pack in,
  and the AI items: the agents `authelia-site-builder` and `authelia-tester`, the skill `authelia-scenarios`, the
  command `/authelia-test` and two prompts.
