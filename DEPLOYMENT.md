# PlaceCal deployment: staging on `mybackyard.dev`

This documents how PlaceCal (percipient24 fork) is actually deployed on the homelab staging environment, so config stops being folklore and becomes versioned. Keep this file updated alongside deploy config changes.

State as of 2026-12-04: staging runs under `RAILS_ENV=staging` and serves `mybackyard.dev` end to end (apex + `admin` subdomain). Prod deployment is a placeholder. The repo changes that enabled this are in commit `f1c6d608` on `main`.

## Topology

```text
dev machine (LAN 192.168.1.x)
  └─ Cloudflare DNS, zone mybackyard.dev (DNS-only / grey-cloud records)
       ├─ mybackyard.dev            -> 10.0.21.20 (staging Caddy, macvlan)
       ├─ admin.mybackyard.dev      -> 10.0.21.20
       └─ *.mybackyard.dev          -> 10.0.21.20
  └─ caddy-staging container (10.0.21.20, staging VLAN, macvlan)
       └─ proxy-net (docker bridge) -> placecal-staging:3000
            ├─ placecal-db (postgres, bind mount ./placecal-staging-pgdata)
            └─ placecal-redis
```

Everything is plain HTTP on port 80. Staging has no TLS; see known issues. The target IP is RFC1918, so the grey-cloud records expose nothing to the internet — only LAN (and later VPN/Teleport) clients can reach it.

## Files

Server layout under `/srv/containers`:

- `placecal-staging.yml` — compose file. Project `name: placecal-staging`. Services: db (postgres:16-alpine), redis, placecal (built from the clone). App joins `proxy-net`; db/redis on `placecal-internal`.
- `placecal-staging.env` — env file. Required values:

  ```text
  # postgres (compose uses POSTGRES_* dialect; PGPASSWORD satisfies the app too)
  POSTGRES_PASSWORD=<see password manager>
  # app
  RAILS_ENV=staging
  POSTGRES_HOST=placecal-db
  PGPASSWORD=<same as POSTGRES_PASSWORD>
  SITE_DOMAIN=mybackyard.dev
  RAILS_SERVE_STATIC_FILES=true
  ```

  - `SITE_DOMAIN`: default_url_options host. Unset it and absolute URLs point at placecal-staging.org (the staging env default).
  - `RAILS_SERVE_STATIC_FILES=true`: staging has no nginx; without it Rails 404s its own precompiled CSS.

- Clone of this repo, same directory, on `main` at `f1c6d608` or later, working tree clean. The image is built from it; app root inside the image is `/rails`. **Pull before building** — see ops runbook.
- `placecal-staging-pgdata/` — postgres bind mount. Survives container removal and rebuilds. Back this up.

## App config in the repo

Staging runs under `RAILS_ENV=staging`, so `PlaceCal::ServedHosts` reads `config/deploy.staging.yml` (whitelist read at boot, from the copy baked into the image — not a live mount). A host not on the list is treated as an unmatched subdomain, and every request redirects to the apex with the subdomain stripped.

```yaml
proxy:
  hosts:
    - mybackyard.dev
    - "*.mybackyard.dev"
```

`deploy.production.yml` stays upstream-true. Any change to the host list requires `build placecal` + `up -d`, not just a restart. Under the staging env the app also gets the IP-whitelist `before_action` (`WHITELIST_MODE` / `WHITELISTED_IPS` env vars) and no Matomo analytics (production-gated).

## DNS rules (Cloudflare)

- Records are **DNS-only (grey cloud)** — staging origin is plain HTTP on a private IP; orange-cloud proxying is impossible against RFC1918 and would need TLS at the origin anyway. Set SSL/TLS mode to **Off**.
- Exact records beat wildcards, so `admin.mybackyard.dev` is covered by both the explicit record and `*.mybackyard.dev`.
- `admin.mybackyard.dev` hosts the admin UI: Rails matches `request.subdomain == 'admin'` (single label), and `admin` here is one label. Sign-in lives on the apex (`/users/sign_in`); admin content lives on the `admin` subdomain.
- **`.dev` is HSTS-preloaded**: browsers force `https://` for any `*.mybackyard.dev` URL, and staging has no TLS, so browsers fail with a connection error while `curl http://...` works. To click through in a browser later, put the domain behind Teleport/VPN (serves its own HTTPS) or switch to orange-cloud + Flexible SSL — the latter requires pointing DNS at the home public IP.

## Caddy staging blocks

```text
http://mybackyard.dev        { reverse_proxy placecal-staging:3000 }
http://admin.mybackyard.dev  { reverse_proxy placecal-staging:3000 }
http://*.mybackyard.dev      { reverse_proxy placecal-staging:3000 }
```

Gotcha: with `auto_https off` globally, site addresses **without** an `http://` prefix leave Caddy listening on 443 only (connection refused on :80). Always prefix.

Edit the host-mounted Caddyfile (find it via `docker inspect caddy-staging` mounts; inside the container it is `/etc/caddy/Caddyfile`), then reload inside the container:

```sh
docker exec caddy-staging caddy fmt --overwrite /etc/caddy/Caddyfile
docker exec caddy-staging caddy reload --config /etc/caddy/Caddyfile
```

## Bootstrap data (one-time, staging env)

`db/seeds.rb` gates demo data off in production **and staging**; only infrastructure seeds load. Run via compose `run --rm placecal`:

1. `bin/rails db:seed` — loads the Scottsville geography rows only; without them every address fails geocoding.
2. Root user: `bin/rails runner "User.create!(email: ..., password: ..., role: :root)"`
3. Site row — must be created from the CLI first; the unmatched-subdomain redirect fires on every request including `/admin`, so the admin UI is unreachable until it exists:

   ```ruby
   Site.create!(name: 'MyBackyard Staging',
                slug: 'mybackyard-staging',
                domain: 'mybackyard.dev',
                is_published: true)
   ```

   The `domain` must equal the request host exactly. Site lookup order: whitelist-gated domain match, else slug by subdomain, else nil → apex redirect.

## Ops runbook

```sh
cd <clone> && git pull            # land f1c6d608+; keep the tree clean —
                                  # local edits to config/deploy.*.yml are how the
                                  # old production-env hack worked, don't repeat it
cd /srv/containers
# rebuild + recreate after changing repo files (deploy.staging.yml, app code) or the env file
docker compose --env-file placecal-staging.env -f placecal-staging.yml build placecal
docker compose --env-file placecal-staging.env -f placecal-staging.yml up -d
# one-off rails commands
docker compose --env-file placecal-staging.env -f placecal-staging.yml run --rm placecal bin/rails <task>
# check what the running container actually has
docker compose --env-file placecal-staging.env -f placecal-staging.yml exec placecal sh -c 'echo $RAILS_ENV; grep -A4 "^proxy:" /rails/config/deploy.$RAILS_ENV.yml'
```

- Live patches (`docker cp` into the container) are **forgotten on recreate**. Edit the clone, rebuild. Layer cache makes rebuilds cheap.
- Postgres data is in the bind mount; recreating/removing db containers is non-destructive. Migrations survive rebuilds.
- Never seed demo data in this environment.
- Server clone's `origin` must be the SSH URL (`git@github.com:Percipient24/PlaceCal.git`); GitHub rejects password auth over HTTPS.
- Known cosmetic risk: `staging.rb` (like `production.rb`) bakes `protocol: 'https'` into URL helpers, so some generated URLs may stall on plain-HTTP staging. If it bites: add a 443→80 redirect block in the staging Caddyfile, or front with TLS.

## Prod launch checklist (future)

1. DNS: flip `mybackyard.dev` and `admin.mybackyard.dev` → prod (10.0.20.20). Staging keeps the domain forever.
2. Prod Caddy: real auto-HTTPS blocks (public hosts, real certificates). Upstream expects PlaceCal sites to be HTTPS.
3. Prod `config/deploy.production.yml` hosts: `mybackyard.dev`, `admin.mybackyard.dev` (+ any custom site domains).
4. Prod env: `SITE_DOMAIN=mybackyard.dev`, its own postgres password, a real `RAILS_SERVE_STATIC_FILES` decision (or a static-file tier).
5. Fresh prod database: seed + root user + Site rows, same CLI-first flow.
6. Phase 6 before or at launch: back up `/srv/containers` (compose files, env files, Caddyfiles, pgdata bind mount).

## Retired: `dev.mybackyard.today`

Staging previously ran as `RAILS_ENV=production` with staging hosts hacked into `deploy.production.yml` and DNS in UCGF. That setup (including `admin.dev.mybackyard.today`, which could never host the admin UI since `admin.dev` is two labels) is retired; remove its DNS and Caddy entries when confident.
