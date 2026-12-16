# PRD: Users and sign-in — NestJS + PostgreSQL rewrite

Status: draft. This records the decisions made so far; the proposed field details
and open questions still need discussion.

## Goal

Identify each user, support sign-in and personal account settings, and grant
business access through roles. People can register with Google or with email
and password. Yandex sign-in is outside the current scope. Passkeys are
postponed to a later version.

## User fields

| Field | Proposed type | Notes |
| --- | --- | --- |
| `id` | bigint identity | Internal key; never reused. |
| `code` | text | Generated US code under the [entity code standard](entity-codes-standard.md). |
| `name` | text | Required; person's displayed name. |
| `email` | text | Required; stored lowercase and unique regardless of capitalization. Contact address and possible login. |
| `email_verified_at` | timestamptz | Empty until the current email address is verified. |
| `phone` | text | Optional contact number. |
| `is_active` | boolean | Required. Defaults to true on registration. False means an administrator has blocked the account. Sign-in also requires a verified email. |
| `created_at` | timestamptz | Set on creation. |
| `updated_at` | timestamptz | Set on creation and refreshed on update. |

The field names follow the existing rewrite drafts: lowercase `snake_case`,
`id`, `name`, `created_at` and `updated_at`. The `is_active` field follows the shared
[activation convention](permissions-standard.md#activation-convention).

Warehouse staff receive the shared `warehouse` role through the usual user
role assignment. It applies across all [warehouses](warehouses-prd.md). Personal and
application-wide settings are stored separately in the database, with one
column per setting. Users may edit their own settings; administrators may edit
any user's settings and manage application-wide settings. See the
[settings PRD](settings-prd.md) for the agreed approach and open details.

## Sign-in data model

One row in `users` represents one Buy Modern account. Its ID owns the profile,
role assignments and personal settings. Each sign-in method points to that same ID.

![User account, optional password, external accounts emailed action links and sessions](images/user-sign-in-data-model.svg)

<details>
<summary>Editable relationship diagram and field types</summary>

```mermaid
erDiagram
    users ||--o| user_passwords : "has a password"
    users ||--o{ user_external_accounts : "links provider accounts"
    users ||--o{ user_action_tokens : "receives emailed links"
    users ||--o{ user_sessions : "has browser sessions"
    users {
        bigint id PK
        text code
        text name
        text email UK
        timestamptz email_verified_at
        text phone
        boolean is_active
        timestamptz created_at
        timestamptz updated_at
    }
    user_passwords {
        bigint user_id PK,FK
        text password_hash
        timestamptz password_changed_at
    }
    user_external_accounts {
        bigint user_id FK
        text provider
        text provider_user_id
        timestamptz linked_at
        jsonb provider_metadata "optional"
    }
    user_action_tokens {
        bigint id PK
        bigint user_id FK
        text purpose
        text email
        text token_hash UK
        timestamptz created_at
        timestamptz expires_at
        timestamptz used_at "optional"
    }
    user_sessions {
        bigint      id PK
        bigint      user_id FK
        text        token_hash UK
        text        device_label
        timestamptz created_at
        timestamptz last_seen_at
        timestamptz expires_at
        timestamptz revoked_at "optional"
    }
```

</details>

**How to read the diagram.** Each password or external link belongs to exactly
one user. A user has zero or one password row and zero or more external links.
Each emailed action link belongs to one user. A user can receive many links over time.
PK means primary key (identifies a row), FK means foreign key (points to a row
in another table), and UK means a unique value.

- `user_passwords.user_id` identifies the password row and references
  `users.id`. Email sign-in finds the user by verified email and checks the
  entered password against that user's stored hash. A Google-only account has
  no password row. `password_hash` stores an Argon2id hash, including a unique
  salt for that password. The minimum settings are 19 MiB of memory, 2
  iterations, and 1 thread, following the
  [OWASP Password Storage Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html).
  The plain password is never stored, and the first version adds no separate
  pepper. If those settings are raised later, the application replaces the
  stored hash the next time that person signs in with the correct password.
- `user_external_accounts` stores one row per link. The pair
  `(provider, provider_user_id)` must be unique. After the provider confirms
  sign-in, Buy Modern looks up that pair and follows `user_id` to the account.
  The pair `(user_id, provider)` must also be unique, allowing each user one
  account per provider. Link only after the user proves control. An email match
  alone is insufficient.
- `provider_metadata` is an optional JSON object for the linked account. Use
  SQL `NULL` when there is nothing to display. The only approved key is
  `display_name` (text), for example `{"display_name": "Ana K."}`. Account
  settings can show “Google · Ana K.” or simply “Google” when the name is
  absent. Keep the Buy Modern profile name in `users.name`. Use the provider
  and its account ID for sign-in. Exclude passwords, tokens and raw provider
  responses from metadata.
- Removing a sign-in method requires another usable method to remain. All
  methods share the user's account status and permissions.

**Example.** Ana is user 42. Her external link is `(42, google, G123)`.
If Buy Modern supports Yandex later, Ana can link `(42, yandex, Y456)` in
the same table. Both lookups return user 42. If she adds a password, its row
also uses `user_id = 42`. Google is the only external provider in the first release.

### Emailed action links

Use one `user_action_tokens` row per emailed link. Its `purpose` is either
`verify_email` or `reset_password`. The `email` field holds the address the
link was sent to. Store a unique one-way hash of the link secret in
`token_hash`. Record when the link was issued and when it expires.

Accept a link only for its stated purpose, before expiry and while `used_at`
is empty. Opening the link leaves it available. Completing the action and
setting `used_at` happen in one database operation, so a link can succeed
only once.

For example, when Ana requests an email change, the verification row holds
her proposed address. Her current address stays in `users.email` until she
confirms. On confirmation, update `users.email`, set `users.email_verified_at`
and mark the link used together.

The verification-link lifetime is an application-wide setting. See the
[settings PRD](settings-prd.md). A person cannot override it. The default is
1 hour (3,600 seconds). Sending another verification link for the same address
invalidates the previous unused link. The password reset link stays a fixed
15 minutes and is not that setting.

### Browser sessions

Each completed sign-in creates one `user_sessions` row for that browser. The
first version has no second factor, so the row is created when password or
Google sign-in succeeds. Every sign-in method uses this table. One user can
have several sessions. The row ID identifies the database record. Issue a
fresh, unpredictable session secret to the browser and store only its unique
one-way hash in `token_hash`.

`created_at` is the sign-in time. `expires_at` is the absolute end of the
session. It is set at sign-in, and later requests do not move it. `last_seen_at`
starts at sign-in. An accepted request moves it forward, and at most once every
3 minutes, so a busy screen does not write the row on every request. The idle
timeout is measured from `last_seen_at`. `revoked_at` stays empty until the
session ends. `device_label` is a short name taken from the browser at sign-in,
for example "Chrome on Windows", so a person can tell their sessions apart.
The client IP and a status column are not stored.

The absolute lifetime, the idle timeout, and the session-row retention period
are application-wide settings. See the [settings PRD](settings-prd.md). A person
cannot override them. The absolute lifetime defaults to 12 hours (43,200
seconds) and is written into `expires_at` at sign-in. The idle timeout defaults
to 8 hours (28,800 seconds). A person who returns within the idle timeout stays
signed in until the absolute end, so a work shift stays signed in and a terminal
left unused signs out the same day. A session row is kept for 30 days after it
becomes unusable, then deleted. It is unusable when `revoked_at` is set, when
`expires_at` has passed, or when `last_seen_at` is outside the idle timeout.

The browser sends the secret in an HTTPS-only cookie (`Secure`) that page
scripts cannot read (`HttpOnly`). Set an explicit `SameSite` policy compatible
with the external sign-in flow and protect requests that change data against
cross-site forgery. Keep the secret out of URLs and logs. On each authenticated
request the server accepts the session when the account is active, the current
time is before `expires_at`, the current time is within the idle timeout after
`last_seen_at`, and `revoked_at` is empty. This follows the
[OWASP session management guidance](https://cheatsheetseries.owasp.org/cheatsheets/Session_Management_Cheat_Sheet.html).

Ordinary sign-out sets `revoked_at` for the current session and clears its
browser cookie. For example, signing out on a laptop leaves a separate phone
session usable.

The signed-in person can see their own usable sessions: the device label, when
the session started, and when it was last used. They can end any of those
sessions. Ending one sets `revoked_at` on that row and leaves the others usable.
An administrator can see and end the usable sessions of any account. Ending a
session signs that device out. It does not block the account.

A completed password reset revokes all of the user's existing sessions as part
of the same operation. Only an administrator can block or unblock an account.
Blocking sets `is_active` to false and revokes every existing session
immediately, so every device is signed out. A blocked account cannot sign in.
Unblocking sets the flag to true and requires a fresh sign-in.

## Sign-in and security

- Support email and password and Google as sign-in methods. A user can link
  Google to an existing email-and-password account and use either method to
  sign in to that same account. Provider identifiers and password credentials
  use the separate tables above. Never store a
  plain-text password.
- For email-and-password registration, the person enters a name, email, and
  password. The application creates the account and sends a verification link.
  Sign-in waits until the address is confirmed. For Google registration,
  accept the address as verified only if Google confirms it is verified;
  otherwise require verification through this application before sign-in.
  When Google supplies a name, copy it into `users.name` once. The person can
  change `users.name` afterward. The Google account label stays in
  `provider_metadata`. When an email address is confirmed, or a Google
  registration arrives with an address Google has verified, write one audit
  notification that names the new account and includes no password.
  Registration does not wait for an administrator, and the first version sends
  no separate email. See the [audit log PRD](audit-log-prd.md).
- Verify a new email address before replacing the existing address. Verification
  is separate from the user's `is_active` flag.
- To link Google to an existing email-and-password account, the user first signs
  in to that account, chooses **Link Google account** in account settings, then
  signs in to Google and confirms the link. Afterward either method signs in to
  the same account. If an unlinked Google sign-in has an email matching an
  existing account, do not link automatically: ask the user to sign in to the
  existing account first and link Google from settings.
- A Google-only user can add email-and-password sign-in: sign in with Google,
  choose **Add a password** in account settings, verify control of the registered
  email address, and set a password. Either method can then be used to sign in.
  The user can unlink Google from account settings. The server rejects the
  request if the account lacks a usable email-and-password sign-in method.
- Second-factor authentication is outside the first version. A later version
  may require an extra proof after the password or Google sign-in and before
  creating the session row.
- Only an administrator can block or unblock an account. Blocking sets
  `is_active` to false and revokes every existing session immediately, so the
  person is signed out on every device. A blocked account cannot sign in.
  Unblocking sets the flag to true and requires a fresh sign-in. Ending one
  session from the device list signs out only that device and leaves the
  account active.

### Password recovery

1. The user selects **Forgot password?** and enters their email address.
2. The application shows the same confirmation whether or not that address has
   an account. It sends the reset link only when the address belongs to an
   account. The link expires 15 minutes after it is sent.
3. The user opens the link and sets a new password.
4. The application ends the user's existing sessions; other devices must sign
   in again.

## Permissions

Follow the [permissions standard](permissions-standard.md). Every signed-in user
automatically has the `authenticated` base role, including users with business
roles. It grants only these actions on the user's own account:

- View and update their own name and email.
- Change their own password when they have a password sign-in method.
- View their own usable sessions and end any of them.
- Add a password and link or unlink Google for their own account, subject to
  the sign-in rules above.

Only an administrator can block or unblock an account, and can view or end
another user's sessions. Other roles cannot.

The server enforces that these actions apply only to the signed-in user's own
account. The role grants no access to other users or business data, including
products, files, documents and financial information. Registration does not
automatically grant a business role. An administrator can assign one or more
additional roles; their permissions combine with the base role. A user without
a business role can sign in and manage their own account only.

For example, a newly registered user cannot list products or access another
user's account. After receiving the manager role, they gain its business
permissions while retaining their own-account access. Permission codes and the
mechanism for granting the automatic base role remain to be designed.

## Postponed

Passkeys are a later sign-in method. The first version stays email and password,
and Google, with no second factor. A passkey stores a public key for the user.
The private key stays on that person's phone or computer and is unlocked there
with a fingerprint, face, or device PIN. Sign-in asks the device to sign a
challenge for this site's address, the server checks the signature, and success
creates the same `user_sessions` row. The person adds a passkey from account
settings while already signed in. The 15-minute email reset remains a way back
in when every device that holds a passkey is lost. A shared warehouse terminal
keeps using a password or Google. The table shape and the registration details
remain open until that later version.

## Account retention

Keep blocked accounts so past business actions still identify the person who
performed them. Account deletion is postponed. See the
[audit log PRD](audit-log-prd.md) for the account events recorded in the first version.
