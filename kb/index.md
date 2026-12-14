# Knowledge Base Index

> Content catalog: every layer-2 page with a one-line summary, then the layer-1
> sources behind them. Maintained by the `llm-wiki` skill — regenerate after any
> `kb/raw/` change. Entries alphabetical within each section; archived pages are
> removed from here. Last updated: 2026-12-14 | Total pages: 6.

## Concepts

- [[deployment-model]] — Compose project `craft-apps`, the five host
  directories, the three configuration layers, health signals and recovery
  (`concepts/deployment-model.md`, high)
- [[security-boundary]] — what is reachable, what is published, who is
  believed: path rules, artifact validation, sign-in, CSRF, proxy identity
  (`concepts/security-boundary.md`, high)
- [[service-architecture]] — one process with background threads, the module
  map, atomic publication and the URL surface
  (`concepts/service-architecture.md`, high)
- [[update-and-discovery-lifecycle]] — scheduled checks, the verification
  chain, activation, retention, pins, rollback and runtime discovery
  (`concepts/update-and-discovery-lifecycle.md`, high)

## Entities

- [[artcraft-upstream]] — ArtCraft, the publisher of the apps: the `storytold`
  repositories, the release feed, the site app list, the vendored catalogue and
  the artifact contract this repo assumes (`entities/artcraft-upstream.md`,
  high)

## Comparisons

- [[immediate-vs-idle-activation]] — the two activation policies on six
  dimensions, with the verdict: immediate by default, idle per app, retention
  raised when open tabs matter (`comparisons/immediate-vs-idle-activation.md`,
  high)

## Queries

- None filed yet.

## Raw Sources

- `raw/articles/cargo-manifest-capture.md` — `host/Cargo.toml`: crate identity
  (0.6.1, edition 2024) and the normalized dependency list (2026-12-14)
- `raw/articles/docs-architecture-capture.md` — `docs/architecture.md`:
  components, publication model, design decisions, module inventory
  (2026-12-14)
- `raw/articles/docs-install-operations-capture.md` — `docs/install.md`,
  `docs/operations.md`, `compose.yaml`, `.env.example`: directories, Compose
  contract, health, backup, recovery, proxy (2026-12-14)
- `raw/articles/docs-sign-in-hardening-capture.md` — `docs/admin.md`,
  `docs/permissions.md`, `SECURITY.md`, `docs/configuration.md`: sign-in,
  sessions, CSRF, proxy identity, container hardening, artifact checks
  (2026-12-14)
- `raw/articles/docs-update-discovery-capture.md` — `docs/operations.md`,
  `docs/apps.md`, `docs/configuration.md`: the update pipeline, activation,
  retention, discovery, the upstream artifact contract (2026-12-14)

## Stats

- Concepts: 4
- Entities: 1
- Comparisons: 1
- Queries: 0
- Raw sources: 5
- Archived: 0
- Total layer-2 pages: 6
