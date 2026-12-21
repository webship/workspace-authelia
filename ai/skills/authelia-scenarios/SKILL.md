---
name: authelia-scenarios
description: Write webship-js scenarios for an Authelia site in the Webship Workspace from phrases that exist — the sign-in portal step pack's steps by area (the sign-in form and its refusals, a field left empty, Remember me, who is signed in and with how many factors; the one-time code worked out from the account's key, a wrong code, an account asked to register a device; the app's pages sent to the portal, open, refused by the access rules, asking for a second factor, open to every visitor; sign-out and Switch User; the reset password mail in the mail catcher and its link), the traps found on a real site, and three features that pass on a site built with the default accounts. Use when writing or fixing a scenario for a site behind a sign-in portal, choosing a step for the second factor or an access rule, or turning a manual check into a feature.
---

# authelia-scenarios

Scenarios for a site built with the Authelia plugin (`bash cmd-authelia-project.sh <site> --install --add-users`) in
a container-based workspace (DDEV by default), tested with webship-js and `@webship-js/authelia-steps` once
`bash cmd-tools-testing.sh <site>` set the project up. Every phrase below exists in the pack or in webship-js; a
scenario names no platform.

## Accounts and what a scenario leaves

The accounts come from the build: `administrator` (groups admins and users, a one-time code), `user` (users, a
one-time code), `member` (users, the password only) and `recovery` (users, the account of the reset password
scenarios). Never create or delete an account in a suite. A reset sets the account's own password again
(`When I set the new password of "recovery"`), and the mails a scenario asked for are removed at its end. Mail goes
only to the project's mail catcher.

## The sign-in portal

```gherkin
Given I am on the sign-in portal
When I sign in as "member"
When I sign in as "member" and ask to be remembered
When I sign in with the username "member" and the password "not-the-password"
Then the sign-in should be refused with "Incorrect username or password"
When I sign in with the username "member" and the password ""
Then the field "Password" of the sign-in form should be marked as missing
Then I should see the sign-in form
Then I should not see the sign-in form
Then I should be signed in as "member"
Then I should be signed in as "user" with two factors
Then I should not be signed in
Then the portal should greet "Uma User"
Then the portal should say "Password has been reset"
Then my session should be remembered
Then my session should not be remembered
Given I am signed in as "member"
```

## The second factor

```gherkin
Then I should be asked for a one-time code
When I enter the one-time code of "user"
When I enter the one-time code "000000"
Then the one-time code should be refused with "The One-Time Password might be wrong"
Then I should be asked to register a device for the second factor
Given I am signed in as "user" with a one-time code
```

## The app behind the portal

```gherkin
When I open the protected page "/secure/"
Then I should be sent to the sign-in portal
Then I should be on the protected page "/secure/"
Then the page "/secure/" should be open to me
Then the page "/admin/" should be refused to me
Then the page "/secure/" should ask me for a second factor
Then the page "/public/" should be open to every visitor
Then the page "/" should send visitors to the sign-in portal
Then I should see "Signed in as Max Member"
```

## Sign-out

```gherkin
When I sign out
When I follow the sign-out link "Sign out"
When I switch user
```

## The reset password mail

```gherkin
When I ask to reset the password of "recovery"
Then a mail "Reset your password" should come to "recovery"
When I open the reset link of the mail to "recovery"
When I set the new password of "recovery"
Then the password should be reset
When I open the same reset link again
When I set the new password "Long.Password1" repeated as "Long.Password2"
Then the new password should be refused with "Passwords do not match"
```

## Traps found on a real site

- The portal answers a wrong username and a wrong password with the same message.
- The portal takes each one-time code once: a scenario that needs both factors again reuses the session of
  `Given I am signed in as "user" with a one-time code`.
- A session without "Remember me" still has a cookie with an end: the session's hour.
- The browser refuses an empty sign-in field itself: the portal is never asked.
- The reset mail comes a moment after the request; the link works once.
- A page the rules refuse answers 403, which the browser logs: `@js-off` on a scenario that opens it.

## Whole features

- [`examples/session.feature`](examples/session.feature): sent to the portal and back, Remember me, refusals, sign-out.
- [`examples/two-factor.feature`](examples/two-factor.feature): the one-time code, a wrong code, the groups.
- [`examples/password-reset.feature`](examples/password-reset.feature): the mail, its link, the policy, a mismatch.

## The book

For any automated functional testing in this work (a Gherkin feature, a step definition, choosing a
step, a test run and its failures), read the book *Automated Functional Testing Recipes* first.

- **Where.** Use the first that exists: `.claude/automated-functional-testing-recipes/` in the project,
  `~/.claude/automated-functional-testing-recipes/` (installed by webship/webship-js-ai-agent,
  webship/webship-js-skills or webship/ai-agents), or
  https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes
- **How.** Its `README.md` first, then the chapter that matches the task (one file per chapter,
  named by its subject), not the single complete file.
- **Which wins.** The installed webship-js package and the step pack are the source of truth for
  step phrasing. When they differ from the book, follow them and say so.
- **For authelia.** Start with `ch10-authentication-authorization.md` (signing in, the refusals, the password reset,
  Remember me, the pages each account may open), `ch07-waiting-dynamic-content.md` (waiting on the site's own signals,
  never on the clock) and `ch27-testing-spa.md` (a single-page app).
