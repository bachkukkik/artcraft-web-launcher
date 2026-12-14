---
source_paths:
  - docs/operations.md
  - docs/apps.md
  - docs/configuration.md
ingested: 2026-12-14
sha256: c91da92e757ecbb07bd2a43590703e9cd58e0bdc4444fbb2125e26280a66cd87
---

# Capture: update and discovery model

Immutable capture of `docs/operations.md`, `docs/apps.md` and
`docs/configuration.md` at commit `571b17b` (branch `feat/agentic-scaffold`),
ingest 2026-12-14. Quotes are exact in text, hard-wrapped at 76 columns inside
blockquotes. The defaults tables are normalized to lists and labelled; nothing
else is summarized without saying so.

## The scheduled check

> The background updater checks each enabled app every `check_interval`
(default 1 hour), counted from that app's last successful check; the
schedule carries over restarts, so restarting the container does not check
again. An app whose check failed waits for its retry deadline (backoff, or
GitHub's rate-limit reset) without re-checking the others.
>
> — `docs/operations.md`, "How updates work"

> 1. Lists recent releases: one GitHub API request per app (conditional, with
>    the last `ETag`). Without a token every request counts against GitHub's
>    60 per hour per public IP address, shared with anything else on that
>    address; with a token, unchanged lists (`304`) are free.
> 2. Picks the newest release that is not a draft, not a pre-release (GitHub
>    flag *or* a semver suffix such as `-rc.5`), and has exactly one asset
>    matching the app's artifact patterns.
> 3. Skips it if it is not newer than the active release, is blocked by a
>    rollback, or the app is pinned or has `auto_update = false`.
> 4. Checks the download against `max_download` and free space in `WORK_DIR`,
>    downloads with timeouts and bounded retries, and compares the SHA-256
>    with `SHA256SUMS.txt` from the release and the digest GitHub reports for
>    the asset. Both, if present, must agree; at least one must exist or the
>    release is skipped.
> 5. Inspects the zip: no traversal, absolute paths, links, devices or
>    encrypted entries; entry count, expanded size and compression ratio
>    within limits; `index.html` present. Manifest exclusions drop known
>    non-web content (LightCraft's Cargo build directory).
> 6. Extracts into `DATA_DIR/.staging`, then validates: entry page, every
>    referenced file exists, no root-absolute URLs (path-prefix
>    compatibility), WebAssembly magic, no native executables, shipped
>    `.gz`/`.br` copies identical to their originals.
> 7. Writes missing `.br` and `.gz` copies of compressible files (≥ 1 KiB), so
>    large WebAssembly modules are never compressed per request.
> 8. Fetches the candidate over HTTP through the same serving code, on a
>    private loopback listener: entry page as `text/html`, `.wasm` as
>    `application/wasm` and compressed, `.js` as `text/javascript`, references
>    reachable.
> 9. Writes a release marker, renames the directory into
>    `<release_dir>/<version>` (one atomic rename) and makes it read-only.
> 10. Activates it (atomically replaces the `current` symlink) or leaves it
>     **pending**, see below.
> 11. Records the result and applies retention.
>
> — `docs/operations.md`, "How updates work"

> Each app is processed independently. After a failure the app waits (1, 2, 4
… minutes, at most `check_interval`) or until GitHub's rate-limit reset;
manual updates bypass the wait.
> Checksum verification detects corrupted or substituted downloads. It does
not prove that upstream code is secure or bug-free.
>
> — `docs/operations.md`, "How updates work"

## Activation: immediate or idle

> - `immediate` (default): as soon as it is installed.
> - `idle`: once the app has received **no requests for `idle_after`**
>   (default 30 minutes). Until then the release is *pending*: shown in
>   `/admin`, `status` and the launcher, and activated by a check that runs
>   every minute.
>
> — `docs/operations.md`, "Activation: immediate or idle"

> Idle detection only sees requests. The apps run in the browser and may make
no requests for hours while someone works in them, so "idle" means "nobody
has opened or reloaded the app recently", not "nobody has it open". After a
restart, idle time counts from the start. Manual updates, pins and "Apply"
activate immediately; a rollback or pin discards a pending release. A
command-line `update` without the server's request data never assumes an app
is idle.
>
> — `docs/operations.md`, "Activation: immediate or idle"

## Pins, rollback and retention

> Pin in `/admin` or with `craft-host pin photocraft 0.3.0` (installs 0.3.0 if
needed, activates it, stops updates); `unpin` returns to the newest eligible
release. A pin can also be set in `config.toml` (`pinned_version`); an
interface/CLI pin takes precedence, and `unpin` reports when a configuration
pin remains. An installed pin is activated even while GitHub is unreachable.
>
> — `docs/operations.md`, "Pins"

> Roll back in `/admin` or with `craft-host rollback photocraft [VERSION]`
(default: the newest retained release older than the active one). This needs
an older release on disk: set `keep_latest = 2` or more (globally or per
app); with the default of 1 there is nothing to roll back to, and pinning an
older version downloads it again. The release that was active is blocked, so
updates do not reinstall it, until you allow it (`allow`; the next update
reactivates it without downloading) or a newer eligible release is
published. A pending release is discarded.
>
> — `docs/operations.md`, "Rollback and blocked releases"

> By default each app keeps one release: the active one. Per app the updater
keeps the active and pending releases, a pinned release, the `keep_latest`
most recently installed releases (default 1, counting the active one; set 2
or more to be able to roll back), every release installed within `keep_days`
(default 0: none), and, with `keep_recently_used` (default 0: off, e.g.
`"1h"`), a replaced release that served requests within that time, known
only since the last restart — that is, while tabs opened before the update
still load files that only it has. Retention runs after each update and with
every scheduled check; a release that cannot be removed yet (published by
another user id) is retried. Removal moves the directory into `.staging`
first, then deletes it.
>
> — `docs/operations.md`, "Retention"

Normalized from the `[retention]` and `[limits]` tables in
`docs/configuration.md` (key and default only):

- `[retention] keep_latest` = 1, counting the active release first; 2 or more
  keeps an older release for rollback.
- `[retention] keep_days` = 0; `keep_recently_used` = 0; `cache_max_size` =
  2 GiB.
- `[limits] max_download` = 512 MiB; `max_extracted` = 1 GiB; `max_files` =
  5000; `max_compression_ratio` = 200; `min_free_space` = 256 MiB.

> Interval for scheduled checks; at least 60s. Without `github_token_file` it
is stretched, if needed, to 2 minutes per enabled app, so scheduled checks
need at most 30 of the 60 API requests per hour GitHub allows an IP address
without a token (45 apps: every 90 minutes).
>
> — `docs/configuration.md`, `[updater] check_interval`

## Discovery of new apps

> A Craft app published after this version of `craft-host` is discovered at
run time: the server reads the ArtCraft release feed and the app list on
getartcraft.com once a day (`[discovery] interval`, kept across restarts),
then installs the new app like the built-in ones and shows it in the
launcher with the name, description, logo and screenshots of its page on
getartcraft.com, each fetched once. The log reports `<id>: discovered in the
ArtCraft feed` or `<id>: discovered on the ArtCraft site`; disable it in
`/admin` if it is not wanted. **Refresh app info** in `/admin` reads both
sources at once and the discovered apps' pages, logos and screenshots again.
See [`[discovery]`](configuration.md#discovery) for the rules and for
turning it off.
>
> — `docs/operations.md`, "Enabling, disabling and adding apps"

> New apps are found at run time, so a Craft app released after this version
of `craft-host` appears without an upgrade or a config change. Once per
`interval` (daily by default), the server reads two sources: the ArtCraft
release feed (the service ArtCraft Launcher reads) and the ArtCraft site's
app list at `metadata_url`. The time of the last successful read is kept, so
restarts cost no request; a read that fails for both sources is tried again
an hour later (or at the next start), and one source failing does not stop
the other.
>
> — `docs/configuration.md`, "`[discovery]`"

> - A **feed** entry becomes an app when its repository is a GitHub
>   `owner/name`, under ArtCraft's `storytold` account or a community
>   publisher's, and its latest release has a `<id>-web-<version>.zip` web
>   archive; the launcher itself, desktop-only apps and malformed entries are
>   ignored. As of November 2026 the feed still lists only the first twelve
>   apps and the launcher.
> - An app the **site's list** links to as `<metadata_url>/<id>` (on the
>   site's own origin) becomes an app when its repository `storytold/<id>` has
>   a stable (not pre-release) release among its recent ones with a
>   `<id>-web-<version>.zip`. Each read costs one GitHub API request per
>   listed app that is not already known; an app with no web release yet is
>   looked at again at the next read. The launcher's own page, links elsewhere
>   and IDs that are not valid app IDs are ignored.
>
> — `docs/configuration.md`, "`[discovery]`"

> Discovered apps are kept in `STATE_DIR/discovered/apps.json`, so they
survive restarts and outages; CLI commands (`status`, `update`, …) see them
too.
>
> — `docs/configuration.md`, "`[discovery]`"

## The upstream artifact contract

> - Each release also publishes desktop packages and `SHA256SUMS.txt`; the
>   GitHub API reports a SHA-256 digest for every asset. The web archives of
>   the versions above matched their `SHA256SUMS.txt`.
> - The archive holds one top-level directory `<artifact>-web-<version>/` with
>   `index.html`, wasm-bindgen glue and one WebAssembly module, plus
>   `HOSTING.md`, `_headers` and `.htaccess`. None ships native executables
>   outside LightCraft's excluded Cargo target directory.
> - `index.html` uses relative URLs only, so every app works under a path
>   prefix such as `/photocraft/` (stable URL) or `/photocraft/0.5.0/` (a
>   retained release).
> - Requirements from upstream `HOSTING.md` (read for WordCraft and
>   SoundCraft; the first seven were read on 8 October) and `_headers` (the
>   twelve apps of 12 October): `.wasm` as `application/wasm`, `.js` as
>   `text/javascript`, gzip or Brotli compression, HTTPS (or localhost) for
>   WebGPU, clipboard and storage. No cross-origin isolation headers are
>   needed.
> - Some releases reuse the same asset names across versions (EffectCraft,
>   LightCraft). At the stable URL every response is revalidated, and entity
>   tags carry the release, so a browser never keeps a file from the previous
>   release; date validators are ignored because two releases can ship a file
>   with the same size and time. Versioned URLs are cached as immutable,
>   except entry pages, `sw.js` and manifests.
> - Tag `v0.1.1-rc.5` of PhotoCraft is not flagged as a pre-release on GitHub;
>   the updater treats semver pre-release suffixes as pre-releases regardless
>   of the flag.
>
> — `docs/apps.md`, "Applications"

LightCraft is the documented exception: its archive carries an unused Cargo
target directory, which the manifest `exclude` list drops before validation
because native executables elsewhere cause rejection.

## The serving check and service workers

> The validator checks every quoted asset path in `index.html` and `sw.js` (it
must be relative and exist in the release). A literal that is only the
argument of a string comparison (`endsWith`, `startsWith`, `includes`,
`indexOf`, `lastIndexOf`) is not a request and is not checked: EffectCraft
0.19.0's `sw.js` uses `url.pathname.endsWith("/effectcraft-config.json")` to
leave its optional startup config alone. The page fetches that file relative
to itself (`/effectcraft/effectcraft-config.json`); the release does not
ship one, so EffectCraft opens with its default startup project. This is a
heuristic: a root-absolute literal used in any other way still fails
validation.
>
> — `docs/apps.md`, "Service workers"

## Failure handling

Normalized from the failure table in `docs/operations.md` (selected rows):

- GitHub unreachable or HTTP 5xx: bounded retries, then backoff; apps keep
  serving.
- Rate limit (403/429): scheduled checks wait for GitHub's reset; with no
  token they already pause at 10 requests left.
- Checksum mismatch or missing: release skipped and retried later, recorded as
  a `checksum` error with `failed_versions`.
- Unsafe archive or unexpected layout: release rejected, `archive` or
  `validate` error.
- Serving check fails: release rejected, `serve-check` error.
- Not enough disk space: checked before download and extraction, `space`
  error.

> Failed releases stay listed until a later release installs successfully.
>
> — `docs/operations.md`, "Failure handling"

## What this capture supports

The update path is a fixed eleven-step pipeline whose only irreversible acts
are one directory rename and one symlink swap; discovery feeds new apps into
that same pipeline instead of a second install path. See
[[update-and-discovery-lifecycle]], [[security-boundary]] and
[[artcraft-upstream]].
