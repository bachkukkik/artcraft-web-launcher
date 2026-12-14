---
title: Security boundary — archive safety, identity and request protections
created: 2026-12-14
updated: 2026-12-14
type: concept
tags: [security, auth, archive-validation]
sources:
  - raw/articles/docs-sign-in-hardening-capture.md
  - raw/articles/docs-update-discovery-capture.md
confidence: high
---

# Security boundary

The service is a network-facing HTTP server that also downloads code and
publishes it to disk. Its own security policy states the consequence: the
verification path is part of the attack surface, not just the HTTP handlers.
^[raw/articles/docs-sign-in-hardening-capture.md]

Three gates do the work:

1. **What is reachable** — only release files, under path rules.
2. **What is published** — checksum, archive and content validation before a
   release becomes visible.
3. **Who is believed** — session cookies, CSRF tokens, and identity headers
   only from configured proxy peers.

## Gate 1 — what is reachable

Only the HTTP server is reachable from outside. It serves files read from
`DATA_DIR/<release_dir>/<version>/` and never serves configuration, state,
cache, staging or hidden files.

Paths are percent-decoded and refused if any segment is hidden
(`.craft-release.json`, `.htaccess`, `..`) or contains a backslash or NUL. The
version segment must name a directory carrying a release marker, and `current`
is never accepted as a version. The launcher's own asset paths get the same
treatment: unknown paths and `..` answer 404.

## Gate 2 — what is published

The security policy states it as three bullets:

> - Each archive is checked against the checksum published with its GitHub
>   release; a mismatch discards the download.
> - The archive is validated before it goes live: no traversal or absolute
>   member names, no links or FIFOs, bounded entry count, member size and
>   compression ratio, no case collisions, no exec or setuid bits, and the
>   packaged app must reference only files it ships.
> - Publication is atomic and versioned (`/<app>/<version>/`, with `/<app>/`
>   following the active one), so a half-written or rejected release never
>   becomes the served one.

^[raw/articles/docs-sign-in-hardening-capture.md]

The pipeline detail behind that summary: the SHA-256 must match
`SHA256SUMS.txt` and the GitHub asset digest, whichever of the two exist; the
zip inspection refuses devices and encrypted entries as well as traversal; the
content validator rejects root-absolute URLs and native executables, checks the
WebAssembly magic number, and verifies precompressed copies decompress to their
originals; the serving check then fetches the candidate through the production
serving code on a loopback listener that only sees `.staging`. See
[[update-and-discovery-lifecycle]].

Two honest limits: a checksum proves the bytes match what upstream published,
not that upstream is safe; and the validator's static reference scan is a
heuristic — a literal used only as a string-comparison argument is not checked,
while a root-absolute literal used any other way still fails.

## Gate 3 — who is believed

Accounts and roles (`user`, `admin`) live in SQLite at
`STATE_DIR/users.sqlite3`; the file is created with mode `0660` and `doctor`
rejects access by users outside its owner and group. Passwords are Argon2id;
password hashes never leave the server. Sign-in methods:

- `local` — password form; `basic` — HTTP Basic against the accounts;
  `oidc` — OpenID Connect; `proxy` — identity headers from a trusted proxy.
  `local` and `oidc` combine; `basic` and `proxy` must stand alone; empty means
  no sign-in at all (only acceptable behind external protection).
- Sessions live in memory, so a restart signs everyone out. A password change,
  a removed identity or a deleted account ends that account's sessions on the
  next request.
- Failed sign-ins are logged and delayed; after 10 failures in 15 minutes an
  address is refused for a while. The last administrator cannot be demoted or
  deleted — except by provider-supplied roles, by design.

**Proxy identity** is the sharpest edge. Identity headers
(`user_header`, `groups_header`, `Remote-User`/`Remote-Groups` by default) are
honoured only from peers listed in `[server] trusted_proxies`; a request from
any other address gets 403 regardless of its headers. `X-Forwarded-Proto` and
`X-Forwarded-Host` follow the same rule, which is what makes `cookie_secure =
"auto"` and `[admin] host` matching trustworthy behind a proxy. The operator
must make the proxy overwrite those headers and must not leave the port
reachable around it.

**CSRF and origin.** Every admin action, including account changes, is a POST
that must carry the `craft_csrf` cookie value in an `X-Craft-CSRF` header
(double submit), and a browser `Origin` from another host is refused. This
applies in every sign-in mode, including none, Basic and proxy — precisely the
modes where browsers attach credentials automatically. The session cookie
`craft_session` is `HttpOnly`, `SameSite=Lax`, `Path=/`; the CSRF cookie is
`SameSite=Strict` and scoped to `/admin`. Post-sign-in redirects only target
paths on this site, and admin and sign-in pages are sent with
`X-Frame-Options: DENY` and `Cache-Control: no-store`.

**The same-origin trade-off.** `/admin` normally shares the apps' browser
origin, so a compromised app release could use an administrator's session to
call the admin API — CSRF tokens and cookie paths do not stop same-origin
scripts. Giving `/admin` its own host name (`[admin] host`) keeps it out of
that origin on the same port, at the cost of a separate session per host name
and incompatibility with OIDC sign-in, whose single callback host cannot
establish a session on the admin host. Users without the admin role are
unaffected either way: the server refuses admin requests from their sessions.

## Container and filesystem boundary

- Non-root numeric user, read-only root filesystem, `cap_drop: [ALL]`,
  `no-new-privileges`, a 16 MiB `tmpfs` for `/tmp`; no Docker socket,
  privileged mode or host networking.
- `CONFIG_DIR` is mounted read-only, so the service cannot rewrite its own
  configuration. Secrets are files there — the GitHub token file named by
  `[updater] github_token_file`, the OIDC secret named by
  `[auth.oidc] client_secret_file` — and are never logged, printed or served.
- Files are created `0666 & ~umask`, directories `0777 & ~umask`; archive
  ownership, setuid/setgid and executable bits are never restored, and
  published releases are made read-only. Ownership is never changed.

## What this design does not do

- No TLS: over plain HTTP, passwords and session cookies cross the network
  readable. Terminating TLS in a proxy is a deployment decision
  ([[deployment-model]]).
- Signing in controls what the server sends, not what a browser already has:
  after sign-out, cached release files and service-worker content stay usable
  on that device.
- The apps share one origin by default, so browser storage is shared unless an
  app is given its own `origin`.

## Related

- [[service-architecture]] — the process that holds these responsibilities
- [[update-and-discovery-lifecycle]] — the pipeline whose checks Gate 2 is
- [[deployment-model]] — where TLS, proxies and directories are decided
