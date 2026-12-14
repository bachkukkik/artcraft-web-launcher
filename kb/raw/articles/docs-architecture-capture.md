---
source_path: docs/architecture.md
ingested: 2026-12-14
sha256: e2f00607cffbefcb2c1f898d935f6c71e3bd54cda50dae77370df716a2b18af8
---

# Capture: architecture and design decisions

Immutable capture of `docs/architecture.md` at commit `571b17b` (branch
`feat/agentic-scaffold`), ingest 2026-12-14. Quotes are exact in text; the
line breaks inside blockquotes are presentational (hard-wrapped at 76 columns).
Only the module inventory is labelled a normalization, because markdown table
cells cannot be wrapped.

## Components

The document opens with two tables (repository paths, and the modules of
`craft-host`) and then states the concurrency model:

> One process: the HTTP server runs on a Tokio runtime; the updater,
discovery, the heartbeat and admin actions run on their own threads and
never block serving. Discovered apps join the running configuration, which
is replaced as a whole, so each request works on one consistent snapshot.
>
> — `docs/architecture.md`, "Components"

The process therefore serves from a snapshot: a discovery or configuration
reload swaps the whole configuration rather than mutating it in place.

## Publication model

The document describes publication as one atomic rename inside `DATA_DIR`,
with a separate candidate listener that reuses the production serving code:

> - A release directory either does not exist or is complete: it appears
>   through one `rename(2)` inside `DATA_DIR`. The `current` pointer is
>   replaced with `rename(2)` of a new symlink and read on every request to
>   the stable path, so activation needs no restart or reload.
> - `/<app>/` serves the active release itself; `/<app>/<version>/` serves a
>   retained one. Versioned URLs are immutable and cached for a year; stable
>   URLs, entry pages, `sw.js` and manifests revalidate with release-scoped
>   entity tags.
> - The serving check uses the production file-serving code
>   (`serve::serve_dir`) on a loopback listener that serves only `.staging`,
>   so a candidate is tested exactly as it will be served without ever being
>   reachable from outside.
> - Only release files are served. Paths are percent-decoded and refused if
>   any segment is hidden (`.craft-release.json`, `.htaccess`, `..`) or
>   contains a backslash or NUL; the version segment must name a directory
>   with a release marker; `current` is never a valid version.
>
> — `docs/architecture.md`, "Publication model"

## Design decisions

The decisions record what the single-binary shape costs and buys:

> - **One Rust binary** serves, updates and administers, written in Rust like
>   the Craft apps. Consequences:
>   - the serving process can write releases and read the GitHub token and
>     admin secrets; the path checks above, a read-only root filesystem,
>     dropped capabilities and a non-root identity are the boundary;
>   - an updater fault cannot stop the server (the health check only probes
>     `/healthz`), but updating the binary restarts serving briefly;
>   - static serving, precompression and caching are implemented in the binary
>     (tower-http's `ServeDir`).
> - **Activation policy.** The server only observes requests, so `idle`
>   activation is a request-inactivity heuristic; immediate activation is the
>   default.
> - **Stable app URLs, one release by default.** `/<app>/` serves the active
>   release directly instead of redirecting to `/<app>/<version>/`. That gives
>   up the guarantee that an open tab keeps loading files of its own release;
>   the server narrows the gap by revalidating every response with
>   release-scoped entity tags and by serving files missing from the active
>   release from retained ones. Retention keeps only the active release by
>   default.
> - **One port, roles.** Launcher, apps, sign-in and `/admin` share one
>   listener. `[auth]` signs people in for the whole site; the admin role
>   manages updates, and `[auth] apps = "signed-in"` optionally limits the
>   apps to accounts with the user or admin role. `/admin` therefore shares
>   the apps' origin unless `[admin] host` gives it a host name of its own;
>   the trade-off (app code could use an administrator's session) is
>   documented in [admin.md](admin.md).
> - **Discovery reads only machine-readable data.** New apps come from the
>   release feed ArtCraft Launcher uses and from the app links on
>   getartcraft.com/apps (an app there counts only when `storytold/<id>` has a
>   stable release with a web archive); their presentation from the schema.org
>   data and `og:` tags of their pages, and only from URLs on that site. They
>   install through the same verified path as built-in apps.
> - **LightCraft exclusions.** The manifest's `exclude` list removes the Cargo
>   build directory that LightCraft ships inside its web archive. Native
>   executables anywhere else cause rejection. No application file is
>   modified; precompressed copies are added alongside.
> - **Separate origins** are a link-level option (`origin`), because the
>   server answers on any host name and all apps work under a path prefix.
> - **No document workspace or server-side storage.**
>
> — `docs/architecture.md`, "Design decisions"

## Module inventory

Normalized from the modules table in the same document: table layout replaced
by a list, wording unchanged.

- `server`, `serve` — HTTP routing, launcher, `/status.json`, health, app
  paths, static file serving.
- `login`, `auth`, `oidc`, `users`, `access` — sign-in (`/auth/`), roles, apps
  gate, sessions, throttling, CSRF, proxy identities, OIDC, accounts in SQLite.
- `admin` — `/admin` pages and API, background admin jobs.
- `assets`, `catalog`, `shots` — embedded launcher files, the vendored
  catalogue, the screenshot proxy and cache.
- `discovery` — new apps from the ArtCraft release feed and the site's app
  list, their page metadata and logos.
- `daemon`, `activity` — process start, updater, discovery and heartbeat
  threads, idle activation, request activity.
- `ops` — update lifecycle, activation policy, pins, rollback, retention.
- `github`, `archive`, `validate`, `precompress`, `candidate` — release lists
  and downloads, zip safety, content checks, `.br`/`.gz` copies, serving check.
- `layout`, `store`, `config`, `status`, `doctor` — data layout and
  reconciliation, state and lock, configuration, status, diagnostics.

## What this capture supports

The service is one process with a read-mostly serving path and background
writers; publication is atomic per release and activation needs no restart.
See [[service-architecture]] for the synthesis and
[[update-and-discovery-lifecycle]] for the update path that produces a release.
