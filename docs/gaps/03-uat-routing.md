# 03 — UAT routing: a healthy container behind a proxy 404

**Layers:** `code ↔ deployment` — what the compose file declares against what
the public host serves
**Status:** resolved — labels declared, verified on the deployment at 02:54:45
**Opened:** 2026-12-14

[01-uat-deployment.md](../01-uat-deployment.md) carries the identifiers, the
delivery chain and the full verification surface. This record carries only the
divergence and what closed it.

## Observation

- **Declared:** the `artcraft-uat` compose app deploys
  `docker-compose.dokploy.yml` from `uat`; the `host` service listens on
  container port 8080 and publishes no host port, so Traefik must reach it over
  `dokploy-network`.
- **Observed:** `https://artcraft-uat.bachkukkik.com/` answered the reverse
  proxy's own 404 for roughly twenty minutes — body `404 page not found`,
  `content-type: text/plain`, `x-content-type-options: nosniff`.
- **Concurrent read:** at the same time
  `docker.getContainersByAppNameMatch` reported container
  `compose-override-haptic-system-w1vs9o-host-1` as `running`, `healthy`.
- **Read:** a `text/plain` 404 with that header set is Traefik's own body, not
  the launcher's. It means no router matched the Host. The app was up; the
  route was missing.

## Ruled out

| Hypothesis | What closed it |
| --- | --- |
| No domain record for the host | Two records existed, one `https`, one plain |
| Deploy before the record | 02:39:29 ran after both records existed |
| Bad compose command override | Command cleared; the 404 persisted |
| Labels are org convention | Sibling app routes with no labels at all |

## Resolution

The route is declared explicitly as ten container labels on the `host` service
in `docker-compose.dokploy.yml`, which Traefik's docker provider reads off the
container. Two routers share the Host on purpose — `web` for the Cloudflare-
fronted plain request, `websecure` with `tls: "true"` for a direct origin TLS
request — both pointing at service `artcraft-uat` on port 8080. No
`tls.certresolver` is set: an empty resolver makes a compose label router
TLS-only on `web`, where it never matches.

Verified after the deployment at 02:54:45: `/` returned 200 titled
`ArtCraft Web Launcher`, `/healthz` returned 200 `ok`, `/photocraft/` returned
200, and a plain-HTTP request returned 301 to `https`.

## Closing

Closed by a code change — the labels live in the tracked compose file, so the
route survives a redeploy and a fresh clone rather than depending on a
control-plane record. If the host 404s again while the container is healthy,
the labels are not being read: check `traefik.enable`, `dokploy-network`
membership and the container's own labels, not a domain record.
