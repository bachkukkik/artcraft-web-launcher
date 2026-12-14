---
title: Immediate vs idle activation
created: 2026-12-14
updated: 2026-12-14
type: comparison
tags: [comparison, update-flow, decision]
sources: [raw/articles/docs-update-discovery-capture.md]
confidence: high
---

# Immediate vs idle activation

`[updater] activation` (overridable per app) decides *when* an installed release
becomes the one new visitors get. It does not decide whether a release is
installed, verified or retained — only the moment of the pointer swap.

| Dimension | `immediate` | `idle` |
|---|---|---|
| Default | yes | no, opt-in |
| Swap moment | right after install | after `idle_after` quiet |
| Intermediate state | none | pending, visible |
| Open tab during swap | can mix releases | unlikely |
| Reacts to | nothing | last request time |
| Manual update | — | bypasses the wait |

## What each really means

**Immediate** is the default and the simplest contract: as soon as a release
passes verification, `current` points at it. A tab opened before the swap keeps
its entry page but its later requests — lazy scripts, workers, images — go to
the new release. Asset files that only a retained older release has are served
from it, but pages, directories, service workers and manifests never are.
With the default retention of one release, such a tab may simply need a
reload; apps that reuse file names across versions (EffectCraft, LightCraft)
can mix versions until that reload.

**Idle** waits until the app has received no requests for `idle_after`
(30 minutes by default). Until then the release is pending: visible in
`/admin`, `status` and the launcher, and applied by a check that runs every
minute. It avoids most mixing by switching while nobody is using the app.

The catch is stated plainly in the operations document: idle detection only
sees requests. The apps run in the browser and may make no requests for hours
while someone works in them, so "idle" means "nobody has opened or reloaded the
app recently", not "nobody has it open". After a restart idle time counts from
the start, a CLI `update` never assumes idleness, and a rollback or pin
discards a pending release.
^[raw/articles/docs-update-discovery-capture.md]

## Choosing

- **Immediate** suits apps used in short visits — the common case for a
  launcher that opens a tool, does one job and closes it. The only cost is a
  possible reload for a tab that is open at the wrong moment.
- **Idle** suits an app someone keeps open for a whole session, where a silent
  swap mid-edit is worse than a delayed update. It buys quiet at the cost of
  a release sitting pending indefinitely if the app is opened continuously.
- Either way, an operator who cares about open tabs should raise `keep_latest`
  to 2 (or set `keep_recently_used`), because with one retained release the
  older files that an open tab needs may already be gone.

## Verdict

Keep `immediate` as the default — it is predictable and its failure mode is a
reload. Set `idle` per app, not globally, for the long-session editors, and
pair it with retention that keeps the previous release on disk. Neither mode
is a correctness guarantee: both are heuristics over request activity, and the
release-scoped entity tags plus retained-asset fallback are what actually keep
a stale tab coherent.

## Related

- [[update-and-discovery-lifecycle]] — the pipeline that produces the pending
  or active release
- [[service-architecture]] — the symlink swap this choice sequences
- [[deployment-model]] — retention and disk budget the choice implies
