---
source_path: host/Cargo.toml
ingested: 2026-12-14
sha256: b1e032631a70486537cd8d41e72de78c53ab65f7ae6e216d922b34b2fcde638b
---

# Capture: the crate manifest

Immutable capture of `host/Cargo.toml` at commit `571b17b` (branch
`feat/agentic-scaffold`), ingest 2026-12-14. The package block is quoted
exactly; the dependency list is normalized to name and version because several
registry lines are longer than 80 columns and feature lists would be lost to
re-wrapping. The inference drawn at the end is labelled as one.

```toml
[package]
name = "craft-host"
version = "0.6.1"
edition = "2024"
```

Dependency list, normalized (names and pinned versions exactly as written;
feature lists omitted except where they carry the point):

- `anyhow` 1.0.104, `log` 0.4.34 — error type and logging.
- `axum` 0.8.9, `tower` 0.5.3, `tower-http` 0.7.1 with the `fs` feature,
  `tokio` 1.53.2 with `rt-multi-thread`, `net`, `fs`, `signal`, `time`.
- `ureq` 3.4.2, `default-features = false`, `rustls` — outbound HTTPS client.
- `rusqlite` 0.40.2 (`bundled`), `argon2` 0.6.0, `base64` 0.23.1 — accounts.
- `zip` 8.6.0 (`deflate`), `flate2` 1.1.10, `brotli` 9.0.0 — archives and
  precompression.
- `serde` 1.0.229, `serde_json` 1.0.151, `toml` 1.1.7 — config and state.
- `sha2` 0.11.0, `semver` 1.0.28, `regex` 1.13.1, `libc` 0.2.190,
  `parking_lot` 0.12.5, `clap` 4.6.7 — verification, parsing, CLI.

## What it establishes

- Package identity: `craft-host` 0.6.1, edition 2024 — the crate the container
  runs, and the version the release tags and image tags track.
- Reading the dependency names (an inference, not a quote): Axum 0.8 on a
  multi-thread Tokio runtime serves HTTP; `tower`/`tower-http` with `fs`
  provide static-file serving; `ureq` with rustls is the blocking outbound
  client used for GitHub release queries and archive downloads; `rusqlite`
  (bundled, so no system SQLite) holds accounts; `argon2` hashes passwords;
  `zip`, `flate2` and `brotli` handle archive inspection and `.gz`/`.br`
  copies; `sha2` verifies checksums; `semver` orders releases.

Nothing in the manifest names a database server, a container runtime or a
message broker: the service's only state is the filesystem, the SQLite file and
in-memory sessions, which is why a backup is described as directories plus one
database.

## What this capture supports

[[service-architecture]] takes the crate identity and the dependency shape from
here; [[deployment-model]] relies on the same single-binary fact.
