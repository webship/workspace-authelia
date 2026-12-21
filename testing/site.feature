Feature: The site behind the sign-in portal
  A first feature for a site built with cmd-authelia-project.sh <site> --install --add-users, placed by
  cmd-tools-testing.sh: the app sends a visitor to the portal and back, the reports ask for the one-time code, the
  access rules refuse the administration to an account outside the admins group, and the portal signs out.
  It only reads the site: it creates no account and sends no mail.

  Scenario: A visitor is sent to the portal and back to the page asked for
    When I open the protected page "/"
    Then I should be sent to the sign-in portal
    When I sign in as "member"
    Then I should be on the protected page "/"
    And I should see "Signed in as Max Member"
    And I should be signed in as "member"

  Scenario: The reports ask for the one-time code
    When I open the protected page "/secure/"
    Then I should be sent to the sign-in portal
    When I sign in as "user"
    Then I should be asked for a one-time code
    When I enter the one-time code of "user"
    Then I should be on the protected page "/secure/"
    And I should be signed in as "user" with two factors

  Scenario: A wrong password is refused
    Given I am on the sign-in portal
    When I sign in with the username "member" and the password "not-the-password"
    Then the sign-in should be refused with "Incorrect username or password"
    And I should not be signed in

  Scenario: The administration is refused to an account outside the admins group
    Given I am signed in as "user" with a one-time code
    Then the page "/secure/" should be open to me
    And the page "/admin/" should be refused to me
    And the page "/public/" should be open to every visitor

  Scenario: Sign out on the portal
    Given I am signed in as "member"
    When I sign out
    Then I should not be signed in
    And the page "/" should send visitors to the sign-in portal
