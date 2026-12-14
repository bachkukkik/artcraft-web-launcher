# ArtCraft Web Launcher

Run the [Craft browser apps](https://getartcraft.com) on your own server. One container serves a
launcher and every app of the suite, installs their official releases from GitHub and keeps them
up to date.

![The launcher](docs/images/launcher.webp)

The apps run in the browser. The server only serves their files: it stores no documents, and the
apps cannot open folders on the server.

## Features

- **The whole suite**: PhotoCraft, VectorCraft, FilmCraft, LightCraft, PdfCraft, EffectCraft,
  DesignCraft, WordCraft, DeckCraft, GridCraft, CADCraft, SoundCraft, FigCraft and Craft
  Anything, plus the community app SolidCraft from ArtCraft Launcher's catalogue. Apps released
  later are discovered from the ArtCraft release feed and the app list on getartcraft.com, and
  installed automatically.
- **Launcher** at `/`, styled after ArtCraft Launcher: grid and table views, app pages with
  screenshots, and the launcher's translations.
- **Verified updates**: every release is checked against its checksum and validated before it
  goes live, at once or when the app is idle. Releases can be pinned and rolled back.
- **Stable URLs**: `/photocraft/` serves the active release; `/photocraft/<version>/` serves a
  retained one.
- **Optional sign-in** with local accounts, OpenID Connect, HTTP Basic or a trusted reverse
  proxy, and `user` and `admin` roles.
- **Administration** at `/admin/`: check, update, pin, roll back, enable and disable apps, and
  manage accounts.
- **Small and locked down**: one static binary in a distroless image for `linux/amd64` and
  `linux/arm64`, running as a non-root user on a read-only filesystem. No Docker socket,
  database or GPU needed.

## Quick start

With Docker and Compose v2:

```sh
git clone https://github.com/AurelioB/artcraft-web-launcher.git
cd artcraft-web-launcher
cp .env.example .env    # user and group IDs, host directories, port
```

Create the directories named in `.env`, owned by its `RUN_UID` and `RUN_GID` (the example values
are shown), add the configuration and start:

```sh
sudo install -d -o 1000 -g 10000 -m 2775 /srv/craft-apps/{config,data,state,cache,work}
sudo install -m 0640 -o 1000 -g 10000 config.example.toml /srv/craft-apps/config/config.toml
docker compose pull && docker compose up -d
```

Open `http://<server>:8080/`. On first start the apps download in the background and appear as
they finish; `docker compose logs -f host` shows progress.

Over plain HTTP from another machine, browsers turn off WebGPU, file storage and the clipboard for
the apps. Put an HTTPS reverse proxy in front for regular use; see
[HTTPS and the reverse proxy](docs/install.md#https-and-the-reverse-proxy).

Other ways to run it: [Unraid](docs/install.md#unraid), [`docker run`](docs/install.md#docker-run)
and [a standalone binary](docs/install.md#without-docker).

## Configuration

Settings live in `config.toml` in the config directory. Every setting is optional;
[`config.example.toml`](config.example.toml) lists them all with their defaults. Restart after a
change (`docker compose restart host`).

| Section | Controls |
| --- | --- |
| `[updater]` | Check interval, GitHub token, immediate or idle activation |
| `[auth]` | Sign-in methods; whether the apps need sign-in |
| `[admin]` | `/admin/` on or off, optional separate host name |
| `[retention]` | Releases kept per app, archive cache size |
| `[discovery]` | Finding newly released apps |
| `[apps.<id>]` | Per app: enable, pin, channel, URL path, own origin; additional apps |

Without a token, update checks share GitHub's limit of 60 API requests per hour per IP address:
scheduled checks then use at most half of it and pause when 10 or fewer are left. A read-only
token raises the limit to 5000; see [GitHub token](docs/install.md#github-token).

The full list is in the [configuration reference](docs/configuration.md).

## Sign-in and administration

`/admin/` is off by default. To turn it on with local accounts, set these in `config.toml`:

```toml
[auth]
methods = ["local"]

[admin]
enabled = true
```

Then restart and add an administrator:

```sh
docker compose restart host
docker compose exec -T host craft-host user add alice --role admin <<<'a long passphrase'
```

With `[auth] apps = "signed-in"`, the launcher and apps also require an account. OpenID Connect,
reverse-proxy sign-in and roles are covered in [sign-in and administration](docs/admin.md).

## Updates

Apps update themselves: each app is checked hourly, and the ArtCraft feed and site are read daily
for new apps. To update the launcher itself:

```sh
docker compose pull && docker compose up -d
```

This repository publishes its own image at
`ghcr.io/bachkukkik/artcraft-web-launcher`, with the tags `latest`, `X.Y`
(newest patch of a minor version, e.g. `0.4`) and `X.Y.Z`; `edge` follows the
main branch. The upstream project's image stays the default `IMAGE` value in
`compose.yaml`, for anyone who does not build locally. Set `IMAGE` in `.env`
to pin one. Releases, state and accounts are kept across updates; see
[operations](docs/operations.md) for backups.

## Command line

The binary is `craft-host`. With Compose, run it as `docker compose exec host craft-host <command>`.

| Command | Purpose |
| --- | --- |
| `status` | Installed, active and latest versions, pins and errors |
| `doctor` | Check configuration, permissions, disk space and connectivity |
| `check [APP]`, `update [APP]` | Look for, or install, the newest release |
| `pin APP VERSION`, `unpin APP` | Hold an app on a release, or follow releases again |
| `rollback APP [VERSION]` | Go back to a retained release |
| `user …` | Manage accounts (passwords are read from standard input) |

`craft-host --help` lists every command.

## Documentation

- [Installation](docs/install.md): directories, Unraid, `docker run`,
  standalone binary, HTTPS, [sign-in gate](docs/install.md#sign-in-gate)
- [Configuration reference](docs/configuration.md)
- [Sign-in and administration](docs/admin.md)
- [Users, groups and permissions](docs/permissions.md)
- [Operations](docs/operations.md): updates, retention, backup and recovery
- [Apps and browser storage](docs/apps.md)
- [Architecture](docs/architecture.md)
- [Verification record](docs/verification.md)
- [Changelog](CHANGELOG.md)

## Development

The Rust sources are in [`host/`](host):

```sh
cd host
cargo test                                          # unit, lifecycle and HTTP tests
cargo test --test compose -- --ignored --nocapture  # Docker Compose end-to-end test
```

`docker compose build` in the repository root builds the image locally.

## Repository Structure

```
.
├── AGENTS.md              # agent instruction entry point — read first
├── CLAUDE.md              # symlink → AGENTS.md
├── PRD.md                 # intent index; topic PRDs in docs/prd/
├── README.md              # this file
├── compose.yaml           # the `host` service
├── compose.logs.yaml      # optional log mount
├── compose.gate.yaml      # optional sign-in gate (oauth2-proxy)
├── .env.example           # deployment variables: IDs, directories, port
├── config.example.toml    # annotated configuration, every setting
├── host/                  # Rust crate `craft-host` and its image
│   ├── Cargo.toml
│   ├── Dockerfile
│   ├── src/               # server, updater, admin, CLI
│   ├── assets/            # launcher, admin and sign-in pages, compiled in
│   └── tests/             # unit, lifecycle, HTTP and Compose suites
├── docs/                  # product guides, verified records, gap records
│   ├── README.md          # documentation map and verdict catalog
│   ├── gaps/              # observed divergences, transient by design
│   └── images/            # screenshots the guides embed
├── kb/                    # knowledge base; sources in kb/raw/, catalog in
│                          # kb/index.md
├── tests/
│   └── run.sh             # the test tiers (--with-e2e adds the stack)
├── scripts/               # audit-chars.py, audit-size.py, audit_pyramid.py,
│                          # sync-craft-launcher.py
├── .agents/               # canonical skills and plugins for this repo
│   ├── skills/
│   └── plugins/
├── .claude/               # skills/ and plugins/ → symlinks into .agents/
├── unraid/                # Unraid container template
├── .github/
│   ├── copilot-instructions.md   # symlink → ../AGENTS.md
│   └── workflows/         # ci, release, smoke, sources-readonly
└── scratchpads/           # agent scratch space, gitignored
```

Some entries describe where a file belongs rather than what a given commit
contains: `AGENTS.md`, `PRD.md`, `kb/` and `.agents/` are part of the layout
this branch introduces. A path in this tree is a rule about the repository, not
a snapshot of the last checkout.

## Harness Support

`AGENTS.md` is the one instruction file. Every other harness entry point is a
symlink to it, so adding a harness never forks the instructions and two agents
working in the same clone cannot read different rules:

| Harness | Entry point |
| --- | --- |
| Hermes | `AGENTS.md`, read natively |
| Claude Code | `CLAUDE.md`, a symlink to `AGENTS.md` |
| Copilot | `.github/copilot-instructions.md`, a symlink |
| Anything else | `AGENTS.md` itself |

Repo-scoped skills live in `.agents/skills/`; `.claude/skills` is a symlink to
it, and a harness with no skill mechanism pastes the skill's `SKILL.md` into
the prompt instead.

Adding a harness is two links, never a copy:

```sh
ln -s AGENTS.md <entry-file>
ln -s ../.agents/skills <vendor-dir>/skills
```

**Windows:** run `git config core.symlinks true` before cloning. Without it the
entry points land as small text files holding a path instead of a link, and
every harness reads a one-line file where the instructions should be.

A copied entry point is a defect, not a variant: it drifts from `AGENTS.md` and
nothing notices. The `doctrine` job in `ci.yml` checks that each entry point
resolves and that `.gitignore` hides none of `AGENTS.md`, `docs/`, `kb/` or
`.github/` — an ignore rule for any of them empties the layout for the next
agent working from a fresh clone.

## Testing

One entry point runs the tiers:

```sh
bash tests/run.sh              # Rust gates (fmt, clippy, test) + audits
bash tests/run.sh --with-e2e   # also builds the compose stack and smokes it
```

| Tier | Runs | Fails when |
| --- | --- | --- |
| rust | `cargo fmt --check`, `clippy`, `test` | any fails, or cargo is absent |
| audit | the three audit scripts | a gate wired strict fails |
| e2e | builds and smokes the stack | the stack fails; no Docker: skipped |

An absent toolchain is a FAIL, not a SKIP: a tier that claims to verify Rust
and could not run has verified nothing. Only the e2e tier is skipped when its
prerequisite is missing, because a missing container runtime says nothing about
the code. The three machine gates also run standalone:

```sh
python3 scripts/audit-chars.py         # 80-column prose width
python3 scripts/audit-size.py          # 20 KB per tracked file
python3 scripts/audit_pyramid.py       # codebase, static analysis, verification
```

All three report findings on this repository today. `audit-chars.py` is wired
advisory, and `audit-size.py` and `audit_pyramid.py` are wired off; the
measured numbers, the reason and the Resolution for each are in
[the documentation map](docs/README.md#verdict-catalog) and
[gap 02](docs/gaps/02-scaffold-adoption.md). The Rust suites are also runnable
directly from the crate — see [Development](#development).

## Documentation Layers

Three layers coexist, each with one index:

| Layer | Where | Index |
| --- | --- | --- |
| Intent — what we plan | `PRD.md`, `docs/prd/` | `PRD.md` |
| Knowledge — sourced facts | `kb/`, `kb/raw/` | `kb/index.md` |
| Reality — measured | `docs/`, `docs/gaps/` | [this catalog](docs/README.md) |

The eight guides listed under [Documentation](#documentation) remain the product
documentation: they are normative for behaviour, they keep their names, and a
new verified record is added beside them as `docs/NN-slug.md` with a row in
[docs/README.md](docs/README.md). Gaps between intent and reality live in
`docs/gaps/` and are transient — each one names its Resolution and closes when
that Resolution lands.

If a piece of writing fits none of the three layers, it belongs in a GitHub
issue, not in a new file at the root.

## License

Apache License 2.0 — see [LICENSE](LICENSE).
