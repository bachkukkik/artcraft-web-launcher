---
source_paths:
  - docs/admin.md
  - docs/permissions.md
  - SECURITY.md
  - docs/configuration.md
ingested: 2026-12-14
sha256: eb0517c6ab06cf92e4e4b67a119a661096ea28430acfc5a3f54f0e6df7f34bd3
---

# Capture: sign-in, trusted identities and hardening

Immutable capture of `docs/admin.md`, `docs/permissions.md`, `SECURITY.md`
and the `[server]`/`[auth]` rows of `docs/configuration.md` at commit
`571b17b` (branch `feat/agentic-scaffold`), ingest 2026-12-14. Quotes are
exact in text, hard-wrapped at 76 columns inside blockquotes; the sign-in
method table is normalized to a list and labelled.

## One port, four surfaces


> Everything is served on one port: the launcher, the apps, sign-in under
`/auth/` and the administration interface under `/admin/`.
>
> — `docs/admin.md`, "Sign-in, roles and the administration interface"

## The same-origin trade-off

> **Trust note.** On the apps' host name, `/admin` shares the apps' browser
origin. If a downloaded app release were malicious, its script could use a
signed-in administrator's session to run update actions. Admins who want to
rule that out give `/admin` its own host name on the same port, see [Same
origin as the apps](#same-origin-as-the-apps).
>
> — `docs/admin.md`, "Administration interface"

> `/admin` normally shares the apps' browser origin (same host name and port).
App code is downloaded from upstream; if a release were compromised, its
script runs on that origin and could use a signed-in administrator's session
to call the admin API (CSRF tokens and cookie paths do not stop same-origin
scripts). Users without the admin role are not affected: the server refuses
admin requests from their sessions.
>
> — `docs/admin.md`, "Same origin as the apps"

## What a signed-in state gates

> A page load without a session (local, OIDC) goes to the sign-in page and
returns to the requested page afterwards; other requests (scripts, images,
`status.json`) get 401, Basic asks the browser for credentials, and proxy
mode answers 403 without an identity. `/healthz`, `/readyz/…`, `/auth/…`,
the launcher's logos and fonts, and apps' `*.webmanifest` files stay
reachable. Browsers fetch manifests without cookies; they describe the app
(EffectCraft 0.6.0: name, short name, description, categories, icons,
colors, start URL, scope), so anyone who can reach the server can read
those.
>
> — `docs/admin.md`, "Roles and protected apps"

> Signing in controls what the server sends, not what a browser already has:
after sign-out or session expiry, tabs that are already open keep running,
and files the browser cached (release files are cached as immutable) or that
an app's service worker stored can still be used on that device. New
requests to the server need a fresh sign-in.
>
> — `docs/admin.md`, "Roles and protected apps"

## Accounts and sessions

> Accounts live in SQLite at `STATE_DIR/users.sqlite3` (mode 0660, readable by
the service's user and group only; back it up with `STATE_DIR`). Each has a
user name, an optional e-mail address, an optional password (Argon2id), a
role and an optional linked OpenID Connect identity (issuer and subject).
>
> — `docs/admin.md`, "Accounts"

> - Passwords need at least 8 characters. Failed sign-ins are logged and
>   delayed; after 10 failures within 15 minutes an address is refused for a
>   while.
> - Changes apply at once to existing sessions, also when made from the CLI: a
>   new role is used on the next request; a new password, a removed identity
>   or a deleted account ends that account's sessions.
>
> — `docs/admin.md`, "Accounts"

> Sessions are kept in memory: a restart signs everyone out.
>
> — `docs/admin.md`, "Accounts"

Normalized from the sign-in method table in `docs/admin.md` (method -> how it
works -> where roles come from):

- `[]` (default): nobody signs in; with `/admin` enabled every visitor is an
  administrator.
- `["local"]`: sign-in page with user name and password; roles from accounts.
- `["oidc"]`: OpenID Connect, page loads go straight to the provider; roles
  from accounts or the provider's groups.
- `["local", "oidc"]`: sign-in page offering both.
- `["basic"]`: HTTP Basic against the accounts; roles from accounts.
- `["proxy"]`: user and groups from headers set by a trusted reverse proxy,
  not stored as accounts; roles from the proxy's groups.

## Trusted proxy identity

> Roles follow the group rules above, per request; proxy identities are not
stored as accounts. Identity headers are believed **only** from peers in
`trusted_proxies`; a request from any other address gets 403 regardless of
its headers.
>
> — `docs/admin.md`, "Trusted proxy (forward auth)"

> IPv4/IPv6 addresses or CIDR networks whose forwarding and proxy-auth headers
are trusted. Bare addresses match one host; CIDR prefixes must fit the
address family. Only trusted peers' `X-Forwarded-Proto` (HTTPS/Secure-cookie
detection), `X-Forwarded-Host` and configured identity headers are honored.
Required nonempty for proxy sign-in. Set this to the actual proxy network,
not arbitrary clients.
>
> — `docs/configuration.md`, `[server] trusted_proxies`

> Allowed entries: `"local"` (password form), `"oidc"` (OpenID Connect),
`"basic"` (HTTP Basic against the account database), `"proxy"` (trusted
proxy identity). Empty means no sign-in: anyone reaching enabled `/admin` is
an administrator; only use behind external protection. `local` and `oidc`
can be combined; `basic` and `proxy` each must stand alone. OIDC needs
`[auth.oidc]`; proxy needs `[server] trusted_proxies`.
>
> — `docs/configuration.md`, `[auth] methods`

## Request protections

> - Every admin action, including account changes, is a `POST` that must carry
>   the `craft_csrf` cookie value in an `X-Craft-CSRF` header (double submit);
>   a browser `Origin` from another host is refused. This applies in every
>   method, including none, Basic and proxy, where browsers attach credentials
>   automatically. Sign-in and sign-out refuse a foreign `Origin`.
> - Password hashes never leave the server; the account list carries whether a
>   password is set.
> - The session cookie `craft_session` is `HttpOnly`, `SameSite=Lax` and
>   scoped to `/`, so links to an app from another site and the return from
>   the identity provider keep the session. The CSRF cookie is
>   `SameSite=Strict` and scoped to `/admin`. `cookie_secure = "auto"` marks
>   both `Secure` when the client used HTTPS according to `X-Forwarded-Proto`
>   from a trusted proxy; use `always` behind HTTPS proxies that are not
>   listed in `trusted_proxies`.
> - After sign-in the server only redirects to a path on this site (`next`
>   targets such as `//other.example` fall back to the launcher).
> - Admin and sign-in pages are sent with `X-Frame-Options: DENY` and
>   `Cache-Control: no-store`.
> - With no sign-in method and `/admin` enabled, a warning is logged at
>   startup and reported by `doctor`; `doctor` also fails when no
>   administrator can sign in with the configured methods.
>
> — `docs/admin.md`, "Request protections"

## Container and filesystem boundary

> - Every file is created with mode `0666 & ~umask` and every directory with
>   `0777 & ~umask`.
> - Archive ownership, setuid/setgid bits and executable bits are never
>   restored.
> - Published releases are made read-only (`a-w`) after publication; existing
>   setgid bits are kept. Precompressed copies for releases from older
>   versions are added by temporarily granting the owner write permission on
>   the release directories.
> - Directories inherit a parent's setgid bit (the kernel does this); the
>   server never clears it.
> - Ownership is never changed.
> - The root filesystem of the container is read-only; `/tmp` is a small
>   tmpfs.
> - Only the HTTP server is reachable from outside. It serves release files
>   read from `DATA_DIR/<release_dir>/<version>/` and never serves
>   configuration, state, cache, staging or hidden files.
>
> — `docs/permissions.md`, "Rules the server follows"

> - **Non-root numeric user.** The image's default user is numeric
>   `65532:65532`; `compose.yaml` runs it as `${RUN_UID}:${RUN_GID}` instead.
>   There is no shell, package manager or writable system path in the
>   distroless image, and no privilege escalation path through it
>   (`docs/permissions.md`).
> - **Read-only root filesystem** (`read_only: true`) with `init: true`. Only
>   the bind-mounted config, data, state, cache and work directories, plus a
>   `tmpfs`, are writable.
> - **All capabilities dropped** (`cap_drop: [ALL]`).
> - **`no-new-privileges:true`**, so setuid binaries inside the image gain
>   nothing.
> - **`tmpfs` for the temporary directory** — `/tmp`, mode `1777`, `16m` — so
>   scratch data is memory-backed and bounded, and never persists into the
>   image layer.
> - **No Docker socket, no privileged mode, no host networking.**
> - The config directory is mounted **read-only**; the service cannot rewrite
>   its own configuration.
>
> — `SECURITY.md`, "Hardening already in place"

## Downloaded artifacts

> Release artifacts are **verified before use**, and a failure stops the
release rather than publishing it:
> - Each archive is checked against the checksum published with its GitHub
>   release; a mismatch discards the download.
> - The archive is validated before it goes live: no traversal or absolute
>   member names, no links or FIFOs, bounded entry count, member size and
>   compression ratio, no case collisions, no exec or setuid bits, and the
>   packaged app must reference only files it ships.
> - Publication is atomic and versioned (`/<app>/<version>/`, with `/<app>/`
>   following the active one), so a half-written or rejected release never
>   becomes the served one.
>
> — `SECURITY.md`, "Downloaded artifacts"

> If you find a way to make an artifact pass those checks while still being
unsafe in a browser, that is in scope — say which check you bypassed.
>
> — `SECURITY.md`, "Downloaded artifacts"

## What this capture supports

Three trust facts drive the security page: only release files are reachable and
only after checksum plus archive plus content validation; identity headers are
believed only from peers named in `trusted_proxies`; and admin actions are
POST-only with a double-submit CSRF token because the apps may share their
origin. See [[security-boundary]], [[service-architecture]] and
[[deployment-model]].
