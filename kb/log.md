# KB Action Log

> Append-only. One entry per ingest, page create/update, query filing or archive
> action, newest last. Format: `## [YYYY-MM-DD] action | subject`, followed by
> what changed. Rotate past 500 entries.

## [2026-12-14] create | Knowledge base created from the existing repository

- Scope: the ArtCraft Web Launcher repo on branch `feat/agentic-scaffold`,
  commit `571b17b` (`craft-host` 0.6.1).
- Structure created: `SCHEMA.md`, `index.md`, `log.md`, `raw/{articles,papers,
  transcripts,assets}`, `concepts/`, `entities/`, `comparisons/`, `queries/`,
  `_archive/` (each directory carries a `.gitkeep`).
- Layer 1 seeded with five captures taken from the repository's own verified
  documentation; `docs/` itself was read only and left untouched.
- Layer 2 seeded with four concepts, one entity and one comparison, all
  grounded in those captures; `index.md` lists all six.
- No secret value was written: only variable, key and secret-file names appear
  (`github_token_file`, `client_secret_file`, `CONFIG_DIR`). Nothing under
  `raw/` is to be edited from here on — additions only.
- Not done by design: `docs/` is not rewritten from the KB, and no path outside
  `kb/` was modified.

## [2026-12-14] ingest | docs/architecture.md

- Captured to `raw/articles/docs-architecture-capture.md`: the one-process
  concurrency paragraph, the four publication-model bullets, the design
  decisions, and the module inventory (normalized from a table, labelled).
- Body sha256 `e2f00607cffbefcb…` (64 hex digits recorded in the file).
- Synthesis: `concepts/service-architecture.md`.

## [2026-12-14] ingest | host/Cargo.toml

- Captured to `raw/articles/cargo-manifest-capture.md`: the package block
  verbatim and the dependency list normalized to name and version (some
  registry lines exceed 80 columns; features are noted where they matter).
- Establishes the crate identity (`craft-host` 0.6.1, edition 2024) that
  `concepts/service-architecture.md` states, and the dependency shape behind
  the serving/update split.
- Body sha256 `b1e032631a704865…` (recomputed in the file).

## [2026-12-14] ingest | docs/install.md, docs/operations.md, compose.yaml

- Captured to `raw/articles/docs-install-operations-capture.md`: the directory
  contract and its rules, the `create_host_path` warning, the exact opening of
  `compose.yaml`, the GitHub-token note (no value), the doctor commands, the
  health and backup tables (normalized), recovery, HTTPS guidance and the
  upgrade path.
- Body sha256 `3e6765cf2e4ac928…`.
- Synthesis: `concepts/deployment-model.md`.

## [2026-12-14] ingest | docs/operations.md, docs/apps.md, docs/configuration.md

- Captured to `raw/articles/docs-update-discovery-capture.md`: the eleven-step
  update pipeline verbatim, activation and idle semantics, pins, rollback,
  retention, the `[limits]`/`[retention]` defaults (normalized), the
  `[discovery]` rules, the upstream artifact contract, the service-worker
  validator heuristic and selected failure rows.
- Body sha256 `c91da92e757ecbb0…`.
- Synthesis: `concepts/update-and-discovery-lifecycle.md`,
  `comparisons/immediate-vs-idle-activation.md`,
  `entities/artcraft-upstream.md`.

## [2026-12-14] ingest | docs/admin.md, docs/permissions.md, SECURITY.md

- Captured to `raw/articles/docs-sign-in-hardening-capture.md`: one-port
  surface, the same-origin trust note, what sign-in gates, accounts and
  sessions, the sign-in method table (normalized), proxy identity and
  `trusted_proxies`, the request-protection bullets, filesystem rules, container
  hardening and downloaded-artifact checks.
- Body sha256 `eb0517c6ab06cf92…`.
- Synthesis: `concepts/security-boundary.md`.

## [2026-12-14] create | concepts

- `concepts/service-architecture.md`
- `concepts/update-and-discovery-lifecycle.md`
- `concepts/security-boundary.md`
- `concepts/deployment-model.md`
- Each page links to at least two sibling pages and carries `^[...]`
  provenance markers back to its raw capture.
- Operator fact flagged on `deployment-model`: the Dokploy `uat`/`production`
  environments are not recorded in `docs/`; the page says so explicitly.

## [2026-12-14] create | entities and comparisons

- `entities/artcraft-upstream.md` — the external-dependency role: ArtCraft as
  publisher, the surfaces read, the artifact contract and where it leaks.
- `comparisons/immediate-vs-idle-activation.md` — six-dimension comparison and
  a verdict grounded in the activation section of `docs/operations.md`.

## [2026-12-14] update | index.md

- Catalog written with all six layer-2 pages and all four raw sources; stats
  block matches the tree (6 pages, 4 raw, 0 archived, 0 queries).
