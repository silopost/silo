# Migrating from Silopost

Marshmail was called **Silopost** (short "Silo") up to release 0.11.1. Release 0.12.0 (`marshmail`
0.12.0, `marshmail-server` 0.12.0, `marshmail-web` 0.10.0) renames everything as a clean cut,
without aliases: the variables, images, Compose services and project, the Postgres role and
database of the Compose stack, HTTP headers and cookies. An existing Silopost instance therefore
does not upgrade with the usual `git pull && docker compose up -d`; it moves once to a new stack,
as described here.

This guide is for the administrator of a Silopost instance run with the Compose files of the `silo`
repository (variant `caddy`, `http` or `nginx`). It keeps all data: users, accounts, labels,
snoozes, filters, contacts, drafts, scheduled messages and the mail cache. The mail itself stays on
your IMAP server and is not touched.

## Contents

- [What changed](#what-changed)
- [Before you start](#before-you-start)
- [Recommended path: full backup and restore](#recommended-path-full-backup-and-restore)
- [Shorter path: metadata backup and resync](#shorter-path-metadata-backup-and-resync)
- [What happens automatically](#what-happens-automatically)
- [What is still recognised from Silopost](#what-is-still-recognised-from-silopost)
- [Going back](#going-back)
- [Clean-up](#clean-up)

## What changed

| What | Silopost (≤ 0.11.1) | Marshmail (≥ 0.12.0) |
|---|---|---|
| Repositories | `github.com/silopost/silo`, `silo-server`, `silo-web`, `silo-mobile` | `github.com/marshmail/marshmail`, `marshmail-server`, `marshmail-web`, `marshmail-mobile` |
| Images | `ghcr.io/silopost/silo-server`, `ghcr.io/silopost/silo-web` | `ghcr.io/marshmail/marshmail-server`, `ghcr.io/marshmail/marshmail-web` |
| Server variables | `SILO_*` (e.g. `SILO_SECRET_KEY`, `SILO_PUBLIC_URL`, `SILO_DEFAULT_IMAP_HOST`) | `MARSHMAIL_*` (e.g. `MARSHMAIL_SECRET_KEY`, `MARSHMAIL_PUBLIC_URL`, `MARSHMAIL_DEFAULT_IMAP_HOST`) – the same names after the prefix |
| Compose variables | `SILO_DOMAIN`, `SILO_POSTGRES_PASSWORD`, `SILO_SERVER_TAG`, `SILO_WEB_TAG`, `SILO_SERVER_IMAGE`, `SILO_WEB_IMAGE`, `SILO_HTTP_PORT`, `SILO_HTTPS_PORT`, `SILO_NETWORK_SUBNET`, `SILO_PROXY_NETWORK`, `SILO_ENV_FILE`, `SILO_SITE_ADDRESS` | `MARSHMAIL_DOMAIN`, `MARSHMAIL_POSTGRES_PASSWORD`, `MARSHMAIL_SERVER_TAG`, … (same names after the prefix) |
| Script variables | `SILO_COMPOSE_FILE`, `SILO_BACKUP_WAIT`, `SILO_TAR_IMAGE`, `SILO_BLOBS_VOLUME`, `SILO_SEED_PASSWORD` | `MARSHMAIL_COMPOSE_FILE`, `MARSHMAIL_BACKUP_WAIT`, `MARSHMAIL_TAR_IMAGE`, `MARSHMAIL_BLOBS_VOLUME`, `MARSHMAIL_SEED_PASSWORD` |
| Compose services | `silo-server`, `silo-web` (`postgres`, `blobs-init`, `caddy` unchanged) | `marshmail-server`, `marshmail-web` |
| Compose project and volumes | `silo-prod`: `silo-prod_pgdata`, `silo-prod_blobs`, `silo-prod_caddy-data`, `silo-prod_caddy-config` | `marshmail-prod`: `marshmail-prod_pgdata`, `marshmail-prod_blobs`, `marshmail-prod_caddy-data`, `marshmail-prod_caddy-config` |
| Postgres role and database (Compose stack) | `silo` / `silo` | `marshmail` / `marshmail` |
| Server binary in the image | `/silo-server` (e.g. `/silo-server migrate version`) | `/marshmail-server` |
| nginx server block | `deploy/nginx/silo.conf`, upstreams `silo-server:8080`, `silo-web:80` | `deploy/nginx/marshmail.conf`, upstreams `marshmail-server:8080`, `marshmail-web:80` |
| Backup files | `silo-metadata-<ts>.json`, `silo-db-<ts>.dump`, `silo-blobs-<ts>.tar.gz` | `marshmail-metadata-<ts>.json`, `marshmail-db-<ts>.dump`, `marshmail-blobs-<ts>.tar.gz` |
| Metadata export format | `silo-metadata` | `marshmail-metadata` |
| HTTP headers | `X-Silo-Client`, `X-Silo-CSRF` | `X-Marshmail-Client`, `X-Marshmail-CSRF` |
| Cookies | `silo_session`, `silo_oauth_state` | `marshmail_session`, `marshmail_oauth_state` |
| API error types | `https://silo.dev/errors/...` | `https://marshmail.dev/errors/...` |
| IMAP keyword of snoozed messages | `$SiloSnoozed` | `$MarshmailSnoozed` |
| Drafts header and HTML classes | `X-Silo-Draft-Id`; `silo_quote`, `silo-signature` | `X-Marshmail-Draft-Id`; `marshmail_quote`, `marshmail-signature` |
| Android app | package `dev.silopost.mobile`, URL scheme `silopost` | package `dev.marshmail.mobile`, URL scheme `marshmail` |
| Dev mail domain (contributors) | `silo.test` | `marshmail.test` |

Every server command refuses to start while a `SILO_*` variable is set whose `MARSHMAIL_*`
counterpart is a setting and is not set; the error names the variables and links to this guide.

## Before you start

- Run Silopost **0.11.1** (`silo` 0.11.1: `silo-server` 0.11.1, `silo-web` 0.9.2). From an older
  release, upgrade to 0.11.1 first as an ordinary upgrade (README of that release, "Upgrades").
  Steps 1–7 of the recommended path and the shorter path were tested from 0.11.1 with the `http`
  variant; the proxy steps of the `caddy` and `nginx` variants (step 8) were not.
- Have the value of **`SILO_SECRET_KEY`** at hand. It becomes `MARSHMAIL_SECRET_KEY` and must keep
  **exactly the same value**: mailbox passwords, OAuth2 tokens and TOTP secrets are encrypted with
  it. The same applies to `SILO_SECRET_KEY_PREVIOUS`, if you use it.
- Plan a short downtime: from the backup to the start of the new stack nobody can use the
  instance. Mail keeps arriving at your IMAP server in the meantime.
- Enough disk for a second copy of the database and the blob volume (the old volumes are kept
  until you remove them).

The examples assume the old installation in `/opt/silo`, the default project `silo-prod`, and the
new installation in `/opt/marshmail`. Use your paths and add the `-f` files of your variant
wherever you do not use `COMPOSE_FILE` in `.env`.

## Recommended path: full backup and restore

The old stack and its volumes stay untouched; the new stack gets its own volumes, restored from a
full backup made with the old scripts. Going back is then a matter of starting the old stack again.

1. **Full backup with the old scripts, on the old release.** Make a metadata backup too; it is
   small and allows the [shorter path](#shorter-path-metadata-backup-and-resync) if needed.

   ```sh
   cd /opt/silo
   scripts/backup.sh full --out /var/backups/silo
   scripts/backup.sh metadata --out /var/backups/silo
   ```

   With `SILO_BLOB_BACKEND=s3` the blob volume is empty: the bucket stays where it is and the new
   instance uses it with the same `MARSHMAIL_BLOB_S3_*` settings.

2. **Stop the old stack**, without removing its volumes (no `-v`):

   ```sh
   docker compose down
   ```

3. **Check out the new repository** next to the old one:

   ```sh
   git clone --branch v0.12.0 https://github.com/marshmail/marshmail.git /opt/marshmail
   cd /opt/marshmail
   ```

4. **Create `.env` from the old one**, renaming the prefix:

   ```sh
   sed 's/^SILO_/MARSHMAIL_/' /opt/silo/.env > .env
   chmod 600 .env
   ```

   Then review `.env`:
   - `MARSHMAIL_SECRET_KEY` has the old value of `SILO_SECRET_KEY`.
   - Remove image overrides that still point at the old images: `MARSHMAIL_SERVER_IMAGE`,
     `MARSHMAIL_WEB_IMAGE` with `ghcr.io/silopost/...`, and `MARSHMAIL_SERVER_TAG`,
     `MARSHMAIL_WEB_TAG` with Silopost versions (`0.11.1`, `0.9.2`). Without them the defaults of
     this release apply.
   - `COMPOSE_FILE` keeps its value (the variant files have the same paths). If you set
     `COMPOSE_PROJECT_NAME`, give it a new name (for example `marshmail-prod`), so that the new
     stack does not reuse the old volumes.
   - Variables that Silopost read from another file (`SILO_ENV_FILE`, Portainer's `stack.env`)
     need the same rename there.
   - `MARSHMAIL_POSTGRES_PASSWORD` may keep the old value; it is the password of the new Postgres
     role `marshmail`, set when the new database is created.

5. **Start the new Postgres** (an empty database with role and database `marshmail`):

   ```sh
   docker compose up -d postgres
   ```

6. **Restore the full backup with the new script.** It takes the old file names as they are:

   ```sh
   scripts/restore.sh full /var/backups/silo/silo-db-<ts>.dump /var/backups/silo/silo-blobs-<ts>.tar.gz --yes
   ```

   `restore.sh` restores with `pg_restore --no-owner`, so the tables of the old role `silo` end
   up owned by the new role `marshmail`; no role named `silo` is needed. It then starts
   `marshmail-server`, which applies migration `000055` (see
   [What happens automatically](#what-happens-automatically)).

7. **Start the rest of the stack and check it:**

   ```sh
   docker compose up -d
   docker compose exec marshmail-server /marshmail-server migrate version   # version=55 dirty=false
   docker compose logs marshmail-server | tail
   curl -fsS https://<your domain>/healthz                                   # {"status":"ok"}
   ```

   Sign in: the users, accounts, labels, snoozes and filters are there, and the accounts continue
   their sync from where Silopost stopped.

8. **Proxy and host configuration:**
   - Variant `caddy`: the new project has a new certificate volume, so Caddy obtains a new
     certificate on first start (ports 80/443 must be reachable, as for the first installation).
     If you changed the `Caddyfile`, carry your changes over: it now proxies to
     `marshmail-server:8080` and `marshmail-web:80`.
   - Variant `nginx`: replace your copy of `silo.conf` with
     [`deploy/nginx/marshmail.conf`](../deploy/nginx/marshmail.conf) (or rename the upstream
     hosts in your copy to `marshmail-server` and `marshmail-web`), then `nginx -t` and reload.
     `MARSHMAIL_PROXY_NETWORK` and `MARSHMAIL_TRUSTED_PROXIES` keep their values. In Portainer,
     create a new stack from the `marshmail` repository with the renamed variables.
   - Cron jobs and scripts: the new directory, `scripts/backup.sh` writes `marshmail-*` files
     (adjust clean-up patterns such as `find ... -name 'silo-*'`), `docker compose exec
     marshmail-server /marshmail-server ...` instead of `silo-server`. A fail2ban jail set up from the
     [admin guide](admin/README.md#hardening) keeps working (it reads the logs of all
     containers, and the log lines are unchanged); only the example file names are now
     `marshmail.conf` and `marshmail.local`.

9. **Clients:** every browser user signs in again (the session cookie has a new name). The Android
   app is a new app (`dev.marshmail.mobile`): install it and sign in; the old app can be removed.

## Shorter path: metadata backup and resync

Instead of the full database you can carry over only the metadata, the data that exists only in
Marshmail, and let the new instance download the mail cache again from IMAP. The backup is small,
but the initial sync of every account takes as long as for a new account and loads the IMAP
server.

Steps 1–4 are as above (the metadata backup is enough in step 1). Then, in `/opt/marshmail`:

```sh
docker compose up -d        # an empty database; marshmail-server runs the migrations
# in mode imap: do NOT sign in before the import (signing in creates the user)
scripts/restore.sh metadata /var/backups/silo/silo-metadata-<ts>.json
```

`marshmail-server import-metadata` reads exports in the `silo-metadata` format. Accounts start an
initial sync; user labels and snoozes come back as synchronization finds the messages (job
`metadata_restore`), scheduled messages go back to the queue. Not carried over: sessions (every
client, including the mobile app, signs in again), the mail cache (downloaded again), and
operations of the undo window that had not reached the IMAP server. Internal ids of labels may
differ from Silopost's. Details: [docs/admin/backup.md](admin/backup.md).

Continue with steps 8 and 9 above.

## What happens automatically

- **Migration `000055`** runs when `marshmail-server` 0.12.0 starts on the restored database: it
  renames the column `drafts.silo_draft_id` to `marshmail_draft_id` (with its unique constraint)
  and the `NOTIFY` channels `silo_jobs`/`silo_events` to `marshmail_jobs`/`marshmail_events`.
- **No mixed versions.** A Silopost server does not start on the migrated database (`migrate: no
  migration found for version 55`), and Marshmail refuses the `SILO_*` variables. Never point the
  old and the new server at the same database; on the recommended path they have separate
  databases anyway.
- **Sessions.** Browser sessions of Silopost end, because the cookie is now `marshmail_session`:
  users sign in again. Bearer tokens of native clients stay valid on the recommended path (they
  are in the restored database), but the Android app under its new package id signs in anew.
- **The web app** starts with default local preferences in the browser: its local storage keys and
  its offline API cache have new names.

## What is still recognised from Silopost

Data written under the old name in mailboxes and backups keeps working:

- Messages snoozed by Silopost carry the IMAP keyword `$SiloSnoozed`; Marshmail treats it as the
  snooze keyword (never as a label) and removes it on wake together with `$MarshmailSnoozed`.
- Drafts that Silopost saved to the Drafts folder with `X-Silo-Draft-Id` are adopted and replaced
  by copies with `X-Marshmail-Draft-Id`.
- Quotes and signatures with the classes `silo_quote` and `silo-signature` in existing messages and
  drafts are recognised by `marshmail-web`.
- Metadata exports in the `silo-metadata` format import with `restore.sh metadata`, and
  `restore.sh` takes backup files with the old `silo-*` names.

## Going back

Before you remove anything of the old installation, going back is:

```sh
cd /opt/marshmail && docker compose down     # keep the new volumes until you have decided
cd /opt/silo && docker compose up -d         # the old stack on its untouched volumes
```

Restore your old proxy configuration and cron jobs as well. Changes made in Marshmail since the
migration (labels, filters, drafts, settings) are lost; what reached the IMAP server (moves, flags,
sent mail) stays there and Silopost picks it up on its next sync.

If the old volumes are gone, check out `v0.11.1` of the old repository, start its stack, and run
its `scripts/restore.sh full` with the backup from step 1 of the recommended path.

## Clean-up

When Marshmail has run for a while and you no longer need to go back, remove the old stack with its
volumes, and the old images:

```sh
cd /opt/silo && docker compose down -v
docker image rm ghcr.io/silopost/silo-server:0.11.1 ghcr.io/silopost/silo-web:0.9.2
```

Keep the backups from step 1 according to your retention policy; `restore.sh` of Marshmail can
still read them.
