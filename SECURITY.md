# Security Policy

## What this software is

ArtCraft Web Launcher ships one service: `craft-host`, a single static binary in a distroless
image. It is a **network-facing HTTP server** (port 8080 by default, bound to the address given in
`.env`) that serves the Craft browser apps under `/<app>/`, an optional administration UI under
`/admin/`, and — in the background — **downloads release artifacts from GitHub** and publishes them
to disk. It takes no database, no GPU and no Docker socket.

Two consequences matter for reports:

- The listener is reachable by anything that can route to the published port, and it terminates no
  TLS itself. Placing it behind an HTTPS reverse proxy is a deployment decision, described in
  `docs/install.md`.
- The background updater is an outbound client of `api.github.com` and GitHub release assets, and
  it writes what it downloads into the work directory. Its verification path is part of the
  attack surface, not just the HTTP handlers.

## Reporting a vulnerability

Use **GitHub private vulnerability reporting** for this repository:
<https://github.com/AurelioB/artcraft-web-launcher/security/advisories/new>
(Security → Advisories → *Report a vulnerability*). Do not open a public issue for a suspected
vulnerability, and do not paste a working secret or a live payload into one.

Please include the affected version or commit, the configuration that matters (`[auth]` method,
whether `/admin` is enabled, deployment in front of a proxy or not), a reproduction, and the impact
you believe it has. Expect an acknowledgement within a few days — this is a single-maintainer
project with no bug bounty.

## Supported versions

Only the latest release receives fixes. The project is pre-1.0: the configuration schema is stable
enough to upgrade in place, but security fixes are not backported to older lines.

| Version | Supported |
| --- | --- |
| Latest release on `main` (`0.6.x` at the time of writing) | Yes |
| Older `0.x` releases and pinned images | No — upgrade first |
| Builds from a fork or a patched local `host/` | No |

When you report against an image tag such as `latest` or a minor pin like `0.4`, state the digest
or the exact release that is running — `/admin` shows it, and the public `/status.json` lists it
without authentication.

## Hardening already in place

These are the defaults `compose.yaml` enforces; a report that depends on them being absent is a
deployment bug, not a vulnerability:

- **Non-root numeric user.** The image's default user is numeric `65532:65532`; `compose.yaml`
  runs it as `${RUN_UID}:${RUN_GID}` instead. There is no shell, package manager or writable
  system path in the distroless image, and no privilege escalation path through it
  (`docs/permissions.md`).
- **Read-only root filesystem** (`read_only: true`) with `init: true`. Only the bind-mounted
  config, data, state, cache and work directories, plus a `tmpfs`, are writable.
- **All capabilities dropped** (`cap_drop: [ALL]`).
- **`no-new-privileges:true`**, so setuid binaries inside the image gain nothing.
- **`tmpfs` for the temporary directory** — `/tmp`, mode `1777`, `16m` — so scratch data is
  memory-backed and bounded, and never persists into the image layer.
- **No Docker socket, no privileged mode, no host networking.**
- The config directory is mounted **read-only**; the service cannot rewrite its own configuration.

## Secrets and credentials

- **No live secret is ever committed.** `.env` is gitignored, as is `.credentials/`; only example
  shapes are tracked (`.env.example`, `.credentials/*.example`). Key material (`*.pem`, `*.key`,
  `*.p12`) is ignored too.
- If a secret did land in the tree, report it privately as above. Deletion is not enough: a value
  that reached a commit, a release asset or the add-only `kb/raw/` directory requires **rotation**,
  because history keeps it readable.
- **No live secret value may appear in `kb/` or `docs/`.** Both directories are tracked and
  published; `kb/raw/` is add-only, so anything written there stays. Notes and transcripts belong
  there only with credentials, tokens, cookies and account identifiers redacted to their
  `.example` shape.
- Reports about a secret exposed by a *deployment* (a published `.env`, a world-readable config
  directory, a token in the container environment) are welcome, but the fix is on the operator's
  side unless the project itself logged, printed or served the value.

## Downloaded artifacts

Release artifacts are **verified before use**, and a failure stops the release rather than
publishing it:

- Each archive is checked against the checksum published with its GitHub release; a mismatch
  discards the download.
- The archive is validated before it goes live: no traversal or absolute member names, no links or
  FIFOs, bounded entry count, member size and compression ratio, no case collisions, no
  exec or setuid bits, and the packaged app must reference only files it ships.
- Publication is atomic and versioned (`/<app>/<version>/`, with `/<app>/` following the active
  one), so a half-written or rejected release never becomes the served one.

If you find a way to make an artifact pass those checks while still being unsafe in a browser, that
is in scope — say which check you bypassed.

## Out of scope

- The behaviour of the Craft apps themselves after they load, and anything in their own release
  archives. Report those upstream to the app's repository.
- Missing TLS, an open port or a permissive firewall in someone's deployment.
- Rate limiting or availability of `api.github.com`.
- Findings that require an already-compromised host, a writable work directory handed to the
  attacker, or an operator who has published their own credentials.
