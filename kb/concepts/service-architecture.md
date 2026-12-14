---
title: Service architecture and module map
created: 2026-12-14
updated: 2026-12-14
type: concept
tags: [architecture, runtime]
sources:
  - raw/articles/docs-architecture-capture.md
  - raw/articles/cargo-manifest-capture.md
confidence: high
---

# Service architecture and module map

`craft-host` is one Rust binary (crate in `host/`, edition 2024) that serves,
updates and administers the Craft browser apps. It is not a sidecar orchestra:
the HTTP server, the updater, discovery, the heartbeat and admin jobs are
threads of one process, so the same process that answers requests also holds
write access to the release tree and reads the GitHub token.
^[raw/articles/docs-architecture-capture.md]

The crate is `craft-host` 0.6.1, edition 2024. Its dependency list already
predicts the shape: Axum 0.8 on a multi-thread Tokio runtime, `tower-http`
with the `fs` feature for static files, `ureq` with rustls as the outbound
HTTPS client, `rusqlite` for accounts, and `zip`/`flate2`/`brotli` for archives
and precompression.
^[raw/articles/cargo-manifest-capture.md]

## Process shape

- The HTTP server runs on a Tokio runtime (Axum). Updater, discovery, heartbeat
  and admin actions run on their own threads and never block serving.
- Discovered apps and configuration changes replace the running configuration
  as a whole; each request therefore works on one consistent snapshot rather
  than on a structure being mutated under it.
- A single listener carries the launcher, every app, `/auth/` and `/admin/`.
  There is no second port to firewall, and no separate admin service to
  protect differently.

## Module map

The crate is organised by concern, not by layer. Reading the module names as a
map of responsibilities:

- **Serving** (`server`, `serve`) — routing, launcher, `/status.json`,
  health, app paths, static file serving.
- **Identity** (`login`, `auth`, `oidc`, `users`, `access`) — sign-in under
  `/auth/`, roles, the apps gate, sessions, throttling, CSRF, proxy identities,
  OIDC, accounts in SQLite.
- **Administration** (`admin`) — `/admin` pages and API, background admin jobs.
- **Content** (`assets`, `catalog`, `shots`) — embedded launcher files, the
  vendored catalogue, the screenshot proxy and cache.
- **Acquisition** (`github`, `archive`, `validate`, `precompress`,
  `candidate`) — release lists and downloads, zip safety, content checks,
  `.br`/`.gz` copies, the serving check.
- **Lifecycle** (`daemon`, `ops`, `activity`) — start-up threads, update
  lifecycle, activation policy, pins, rollback, retention, request activity.
- **Growth** (`discovery`) — new apps from the ArtCraft feed and the site's app
  list, their page metadata and logos.
- **Foundation** (`layout`, `store`, `config`, `status`, `doctor`) — data
  layout and reconciliation, state and lock, configuration, status, diagnostics.

Every module in the document's inventory appears exactly once; the grouping is
this page's, the wording of each role is the document's.

## Publication is atomic, activation is a pointer

A release moves through `.staging` and becomes visible by a single `rename(2)`
inside `DATA_DIR`:

1. Extract to `DATA_DIR/.staging/<app>-<v>-<rand>/site`, validate, add
   precompressed copies.
2. Fetch the candidate over HTTP on a loopback listener that serves only
   `.staging`, through the production serving code.
3. Write the release marker and rename the directory into
   `releases/<app>/<version>`.
4. Activate by renaming a new symlink over `current` — or leave it pending.

A release directory therefore either does not exist or is complete, and
`/<app>/` can serve `current` without a restart or a reload.
^[raw/articles/docs-architecture-capture.md]

## URL surface

- `/<app>/` serves whichever release is active; `/<app>/<version>/` serves a
  retained one.
- Versioned URLs are immutable and cached for a year. Stable URLs, entry
  pages, `sw.js` and manifests revalidate with release-scoped entity tags, so a
  browser never keeps a file from the previous release.
- Only release files are served. Percent-decoded paths are refused if any
  segment is hidden (`.craft-release.json`, `.htaccess`, `..`) or contains a
  backslash or NUL; the version segment must name a directory with a release
  marker, and `current` is never a valid version.

## What the shape costs

The design decisions record the trade-offs rather than hiding them: the
serving process can write releases, so the boundary is path checking plus a
read-only root filesystem, dropped capabilities and a non-root identity; an
updater fault cannot stop the server, but updating the binary restarts serving
briefly; and because `/<app>/` never redirects to a version, an open tab can
mix files from two releases until it reloads. The server narrows that gap with
release-scoped validators and by serving missing asset files from retained
releases — never pages, directories, service workers or manifests.
^[raw/articles/docs-architecture-capture.md]

There is no document workspace and no server-side storage: the apps run in the
browser and the server only ships their files.

## Related

- [[update-and-discovery-lifecycle]] — what produces a release and when it
  becomes active
- [[security-boundary]] — the checks that stand in for a second process
- [[deployment-model]] — how the binary is packaged and mounted
