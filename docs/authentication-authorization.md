# Authentication and authorization

Custom session-based authentication, without Devise or JWT: BCrypt passwords, sessions in the database, a signed cookie and `Current`.

## How a request is authenticated

The `Authentication` concern adds `before_action :require_authentication` to a controller. Use `allow_unauthenticated_access` to open specific actions.

1. `Session.find_active_by_token` looks up the signed `session_token` cookie. It returns a session only if it has not expired and its user is not banned.
2. The session is stored in `Current.session`. Controllers and views read the user through `current_user`.
3. Without a valid session, the visitor goes to `/session/new` and returns to the original page after login.

WebSocket connections use the same cookie and checks (`app/channels/application_cable/connection.rb`) and are rejected if they fail.

## Sessions and cookie

Each login creates a `Session` row with a 256-bit random token, the IP address, the user agent and an expiry two weeks ahead. The cookie is signed, `HttpOnly`, `SameSite=Lax`, and `Secure` in production. The expiry is checked in the database on every request, not just in the cookie.

**All of a user's sessions are destroyed** when the password is changed or reset, when the role changes, and when the user is banned. Logging out destroys only the current one.

`SessionCleanupWorker` deletes expired sessions daily at 3:00 (`config/schedule.yml`).

## Flows

| Flow                                      | Behavior                                                                                               | Rate limit                                  |
| ----------------------------------------- | ------------------------------------------------------------------------------------------------------ | ------------------------------------------- |
| Login `POST /session`                     | Resets the Rails session, then redirects to the original page, the dashboard (admins) or the homepage  | 10 per 3 min, per IP and per email          |
| Request reset `POST /password_resets`     | Emails a signed, expiring link if the user exists. The response is the same either way                 | 5 per 15 min per IP, 3 per 15 min per email |
| Reset `PATCH /password_resets/:token`     | Sets the password and destroys all sessions. An invalid or expired token goes back to the request form | 10 per 15 min per IP                        |
| Change email `PATCH /account/profile`     | Requires the current password                                                                          | none                                        |
| Change password `PATCH /account/password` | Requires the current password, destroys all sessions and returns to login                              | 5 per 15 min per IP                         |

Per-IP limits depend on `request.remote_ip`, which needs [the Cloudflare setup](../.agent-docs/operations.md#client-ip-behind-cloudflare) in production.

**Security details to preserve:**

- Login runs a dummy BCrypt hash when the email is unknown, so response time does not reveal which emails exist. Unknown, wrong-password and banned logins show the same error.
- A reset checks the token again under a row lock. Changing the password invalidates the token, so two simultaneous requests cannot both use it.
- Passwords need at least 12 characters. Emails are stripped and lowercased.

## Admin authorization

Users have a role: `user` (default) or `admin`. Admin controllers inherit from `Admin::BaseController`, which requires login and then `current_user.admin?`. Other users are redirected to the homepage.

`/admin/sidekiq` is not behind a controller. A constraint in `config/routes.rb` checks the session cookie and admin role instead.

### Managing users

Admins can search, view, ban and unban users at `/admin/users`, but cannot ban themselves. Banning records a reason and destroys the user's sessions in one transaction. Bans and unbans are recorded in `AuditLog` with the actor, target, action and details; viewing is not.

### Creating the first admin

`sh scripts.sh dev seed` creates an admin from `ADMIN_EMAIL` and `ADMIN_PASSWORD` in `.env` if none exists. Seeds do nothing in production.

## Key files

- `app/controllers/concerns/authentication.rb`
- `app/controllers/{sessions,password_resets}_controller.rb`, `app/controllers/account/`
- `app/controllers/admin/base_controller.rb`, `app/controllers/admin/users_controller.rb`
- `app/models/{user,session,current,audit_log}.rb`
