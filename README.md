# satyyam-analytics

Self-hosted [Umami](https://umami.is) — one privacy-friendly, cookieless
analytics dashboard for all of my websites.

Runs as two containers (Umami + Postgres) on a single small Graviton EC2
instance, fronted by Caddy for automatic HTTPS. No cookies, so no consent
banner. "Unique visitors" are approximate and per-day: Umami hashes
IP + user-agent with a daily-rotating salt and stores no personal data.

## Architecture

```
EC2 t4g.micro (Ubuntu 24.04 arm64, 20 GB gp3) + 2 GB swap
  Caddy :443  ──►  umami :3000 (Docker)  ──►  postgres :5432 (Docker, named volume)
  stats.satyyam.me                              /srv/umami
```

## Layout

| Path | Purpose |
| --- | --- |
| `provision/create.sh` | Create the EC2 instance, Elastic IP, and security group |
| `provision/destroy.sh` | Tear all of that down again |
| `deploy/bootstrap.sh` | One-time server setup: Docker, Caddy, swap, secrets, start |
| `deploy/deploy.sh` | Push stack files and roll containers (also upgrades images) |
| `deploy/compose.yaml` | Umami + Postgres, tuned for a 1 GB box |
| `deploy/Caddyfile` | Reverse proxy + automatic TLS |
| `backups/backup.sh` | Nightly `pg_dump`, 30-day rotation (cron-installed) |
| `sites.md` | The tracked sites and their `data-website-id`s |

## First-time setup

```bash
./provision/create.sh          # prints the Elastic IP
# add a DNS A record:  stats.satyyam.me -> <EIP>
./deploy/bootstrap.sh          # installs + starts everything
```

Then open `https://stats.satyyam.me/`, log in with **admin / umami**, and
**change the password immediately**. Add each website under **Settings →
Websites**; record the ids in `sites.md`.

## Day-to-day

```bash
./deploy/deploy.sh             # push config + pull latest images + restart
```

Upgrading Umami or Postgres is just `./deploy/deploy.sh` — it pulls new images.
The database lives in the `umami-db` Docker volume, so containers can be
recreated freely.

## Backups & restore

`backup.sh` runs nightly at 03:17 via `/etc/cron.d/umami-backup`, writing
`/var/backups/umami/umami-YYYY-MM-DD-HHMM.sql.gz` and pruning older than 30
days. Set `BACKUP_S3=s3://bucket/prefix` in the cron line to ship dumps to S3.

Restore:

```bash
gunzip -c umami-2026-01-01-0317.sql.gz | \
  docker exec -i umami-db psql -U umami -d umami
```

## Security notes

- Postgres has no published ports; Umami binds to `127.0.0.1:3000` only.
- SSH (22) is restricted to the admin IP in the security group; 80/443 are open.
- Secrets live in `/srv/umami/.env` (mode 600) and are never committed.

## Teardown

```bash
./provision/destroy.sh         # instance + EIP + security group
```
