---
title: ArtCraft (upstream app publisher)
created: 2026-12-14
updated: 2026-12-14
type: entity
tags: [external-dependency, integration]
sources:
  - raw/articles/docs-update-discovery-capture.md
  - raw/articles/docs-architecture-capture.md
confidence: high
---

# ArtCraft

ArtCraft publishes the Craft browser apps and the ArtCraft Launcher catalogue
this repo serves. It is the project's external dependency in the strong sense:
`craft-host` ships no app code, so every byte it serves comes from an ArtCraft
release or one of ArtCraft's surfaces. The project occupies the
*external-dependency* role — upstream that the service consumes, verifies and
cannot replace.

## Surfaces this repo reads

- **GitHub releases.** Official apps live under the `storytold` GitHub account
  as `storytold/<id>` (SolidCraft, a community app, is
  `tangency-labs/solidcraft`). Each app publishes desktop packages plus a web
  archive and `SHA256SUMS.txt` in the same release.
- **The ArtCraft release feed** at
  `https://api.storyteller.ai/v1/craft_apps/release_info`, the service ArtCraft
  Launcher itself reads. It is one of the two discovery sources.
- **The site's app list** at `https://getartcraft.com/apps`, plus one page per
  app at `<metadata_url>/<id>` carrying schema.org `SoftwareApplication` data
  and `og:` tags used for name, description, logo and screenshots.
- **The Launcher catalogue**, vendored at
  `host/assets/vendor/craft-launcher/` (catalogue JSON, translations, logos,
  licences) by `scripts/sync-craft-launcher.py`. Names, taglines, brand colours
  and suite order come from there, not from the manifest.
- **Screenshots**, fetched from the pinned tag of
  `storytold/craft-launcher-assets` and cached in `CACHE_DIR/shots`; browsers
  never contact the source.

^[raw/articles/docs-update-discovery-capture.md]

## The artifact contract

Every suite app is assumed to follow one layout, and the manifest encodes it:

- One asset per release matching `<id>-web-{version}.zip`, plus
  `SHA256SUMS.txt`; the GitHub API also reports a SHA-256 digest per asset.
- One top-level directory `<artifact>-web-<version>/` holding `index.html`,
  wasm-bindgen glue, one WebAssembly module, and usually `HOSTING.md`,
  `_headers` and `.htaccess`.
- `index.html` uses relative URLs only, which is what lets every app work under
  a path prefix such as `/photocraft/`.
- Upstream `HOSTING.md` and `_headers` require `.wasm` as `application/wasm`,
  `.js` as `text/javascript`, gzip or Brotli, and HTTPS (or localhost) for
  WebGPU, clipboard and storage. No cross-origin isolation headers.
- Pre-release suffixes count as pre-releases even when GitHub's own flag says
  otherwise (PhotoCraft `v0.1.1-rc.5`).

Renames are handled by listing several artifact patterns: PdfCraft was
`printcraft` through v0.2.1, and the repository redirects.

## Where the dependency leaks

- **Catalogue lag.** Craft Anything entered the catalogue at Launcher 0.12.0
  and SolidCraft at 0.10.0, but the release feed listed neither at the time of
  writing, so both are built in rather than discovered. The feed listed only
  the first twelve apps as of November 2026.
- **Archive contents are upstream's choice.** LightCraft ships an unused Cargo
  target directory (425 of 452 entries in 0.6.0); without the manifest
  `exclude` list the release is rejected for containing native executables.
  The exclusion is documented configuration, not patching.
- **Old releases disappear.** Retention decisions and rollback ability depend
  on upstream keeping archives reachable, which is why `DATA_DIR` backups are
  recommended despite releases being re-downloadable.
- **New apps are assumed to conform.** Discovery installs an app it has never
  seen on the strength of the naming convention and the same checksum, archive
  and serving checks; a non-conforming community app is rejected rather than
  accommodated.

## Related

- [[update-and-discovery-lifecycle]] — how these surfaces are polled and what
  is done with the results
- [[security-boundary]] — why the artifact contract is verified rather than
  trusted
- [[service-architecture]] — where the catalogue and screenshots are cached
