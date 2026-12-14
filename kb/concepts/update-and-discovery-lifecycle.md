---
title: Update and discovery lifecycle
created: 2026-12-14
updated: 2026-12-14
type: concept
tags: [update-flow, discovery, operations]
sources:
  - raw/articles/docs-update-discovery-capture.md
  - raw/articles/docs-install-operations-capture.md
confidence: high
---

# Update and discovery lifecycle

Two clocks drive the service: a per-app update check (`check_interval`, one
hour by default) and a daily read of the upstream sources for apps that do not
exist locally yet. Both are persisted, so restarting the container does not
re-check anything that is not yet due.

## The check

- Each enabled app is due `check_interval` after its last successful check. A
  failed check waits for its retry deadline (backoff or GitHub's reset time)
  without re-checking the other apps.
- One conditional GitHub API request per app per check, with the last `ETag`.
  A token raises the budget from 60 to 5000 requests per hour and makes
  unchanged lists free; without one the interval is stretched so scheduled
  checks use at most 30 of the 60 requests an IP address gets.
- Selection is newest release that is not a draft, not a pre-release — the
  GitHub flag *or* a semver suffix such as `-rc.5` counts — and that has
  exactly one asset matching the app's artifact patterns.
- A release is skipped when it is not newer than the active one, is blocked by
  a rollback, or the app is pinned or has `auto_update = false`.
^[raw/articles/docs-update-discovery-capture.md]

## Verification chain

The pipeline verifies in layers, and each layer can reject the release:

1. **Checksum.** SHA-256 against `SHA256SUMS.txt` from the release *and* the
   digest GitHub reports for the asset. Both, if present, must agree; at least
   one must exist or the release is skipped.
2. **Archive safety.** No traversal, absolute paths, links, devices or
   encrypted entries; entry count, expanded size and compression ratio within
   limits; `index.html` present. Manifest exclusions drop known non-web content
   (LightCraft's Cargo build directory).
3. **Content.** Entry page present, every referenced file exists, no
   root-absolute URLs (path-prefix compatibility), WebAssembly magic, no native
   executables, shipped `.gz`/`.br` copies identical to their originals.
4. **Precompression.** Missing `.br` and `.gz` copies are written for
   compressible files of 1 KiB or more, so large modules are never compressed
   per request.
5. **Serving check.** The candidate is fetched over HTTP through the production
   serving code on a loopback listener restricted to `.staging`: entry page as
   `text/html`, `.wasm` as `application/wasm` and compressed, `.js` as
   `text/javascript`, references reachable.

Publication is one `rename(2)` into `releases/<app>/<version>`, then the
directory is made read-only. The documented limit of the chain is explicit:

> Checksum verification detects corrupted or substituted downloads. It does
> not prove that upstream code is secure or bug-free.

^[raw/articles/docs-update-discovery-capture.md]

## Activation

- `immediate` (default): a new release is what new visitors get as soon as it
  is installed.
- `idle`: the release stays **pending** — shown in `/admin`, `status` and the
  launcher — until the app has received no requests for `idle_after` (30
  minutes by default). A one-minute check applies it later.

Idle detection observes requests only, so "idle" means nobody opened or
reloaded the app recently, not that nobody has it open. After a restart the
idle timer starts again, and a command-line `update` never assumes idleness.

An open tab keeps the page it loaded, but its later requests go to the new
release. Files only a retained older release has are served from it — never
pages, directories, service workers or manifests. With the default retention
of one release, a tab opened before an update may need a reload; apps that
reuse file names (EffectCraft, LightCraft) can mix versions until reloaded.
See [[immediate-vs-idle-activation]] for the trade-off.

## Retention, pins and rollback

- Retention keeps the active and pending release, a pinned release, the
  `keep_latest` most recently installed (1 by default, counting the active
  one), releases installed within `keep_days`, and — when
  `keep_recently_used` is set — a replaced release that served requests
  recently, known only since the last restart.
- A pin installs the version if needed, activates it and stops updates. A
  CLI or `/admin` pin takes precedence over `pinned_version` in
  `config.toml`, and an installed pin activates even while GitHub is
  unreachable.
- Rollback activates a retained older release and blocks the one that was
  active, so the next update does not reinstall it; `allow` releases the
  block. With `keep_latest = 1` there is nothing on disk to roll back to, and
  pinning an older version downloads it again.
- Rolling back hosted files does not roll back browser storage: a newer
  version may have migrated data the older one cannot read.

## Discovery

Once per `interval` (daily) the server reads two sources, and an app found
this way installs through the same pipeline as a built-in one:

- The **ArtCraft release feed**. An entry becomes an app when its repository is
  a GitHub `owner/name` and its latest release carries a
  `<id>-web-<version>.zip` web archive; the launcher itself, desktop-only apps
  and malformed entries are ignored.
- The **site's app list** at `metadata_url`. A link to `<metadata_url>/<id>` on
  the site's own origin becomes an app when `storytold/<id>` has a stable
  release with a web archive among its recent ones. Each read costs one API
  request per listed app that is not already known.

Presentation comes from the app's page on the site: schema.org
`SoftwareApplication` data for name, description, logo and screenshots, plus
`og:title` and `og:description`. Only URLs on the site's own origin are used,
also across redirects, and every download is bounded.

Guard rails: a discovered app keeps the repository it was first found with and
cannot be moved later; built-in and `config.toml` apps always win; a path or
release-directory collision is logged and the app left out, so discovery never
makes the configuration invalid; records live in
`STATE_DIR/discovered/apps.json` and survive restarts and outages. An
administrator can disable the app, or use **Refresh app info** to re-read both
sources and every discovered page and logo at once.
^[raw/articles/docs-update-discovery-capture.md]

Discovery is not a replacement for the catalogue: the feed still listed only
the first twelve apps in November 2026, and Craft Anything and SolidCraft are
therefore built in — see [[artcraft-upstream]].

## Failure handling

Failures are typed rather than generic: `discover`, `checksum`, `archive`,
`validate`, `serve-check`, `space`, `download` and `state`. A failed release
stays listed until a later release installs successfully; GitHub being
unreachable never stops the apps from being served, and a stalled updater never
fails the health check.

## Related

- [[service-architecture]] — where these threads run and how publication is
  made atomic
- [[security-boundary]] — why verification, not trust, is the boundary
- [[artcraft-upstream]] — the publisher whose release layout is assumed
