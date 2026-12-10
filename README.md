# Marshmail

**The open-source, self-hosted Gmail alternative without Gmail's limits.** A modern webmail and
Android client with the Gmail experience (threads, labels, snooze, undo send, fast search,
keyboard shortcuts, real-time updates) that runs on your server against any IMAP/SMTP mailbox.

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Release](https://img.shields.io/badge/release-v0.12.0-informational.svg)](https://github.com/marshmail/marshmail/releases)
[![CI](https://github.com/marshmail/marshmail/actions/workflows/ci.yml/badge.svg)](https://github.com/marshmail/marshmail/actions/workflows/ci.yml)

This repository (`marshmail`) is the entry point of the project: the Docker Compose stacks for
production (Caddy with TLS, plain HTTP, or behind nginx) and development, the proxy
configurations, operational scripts (backup, restore, mail seed, smoke tests) and the project
documentation. The application code lives in
[`marshmail-server`](https://github.com/marshmail/marshmail-server), [`marshmail-web`](https://github.com/marshmail/marshmail-web)
and [`marshmail-mobile`](https://github.com/marshmail/marshmail-mobile).

> Marshmail was called **Silopost** up to release 0.11.1. Running a Silopost instance? Follow
> [docs/migrating-from-silopost.md](docs/migrating-from-silopost.md) once: the variables, images, services
> and the Compose project have new names.

## Contents

- [What is Marshmail?](#what-is-marshmail)
- [Why: Gmail without its limits](#why-gmail-without-its-limits)
- [Features](#features)
- [Repositories](#repositories)
- [Requirements](#requirements)
- [Quick start: production](#quick-start-production)
- [Quick start: development](#quick-start-development)
- [Configuration](#configuration)
- [Running in production](#running-in-production)
- [Development](#development)
- [Testing](#testing)
- [Project structure](#project-structure)
- [Status and roadmap](#status-and-roadmap)
- [Documentation](#documentation)
- [Contributing](#contributing)
- [License](#license)

## What is Marshmail?

Marshmail gives you what people like about Gmail – conversation threads, several
labels per message, archive instead of folders, snooze, scheduled send, undo send, Gmail-style
search operators, filters, keyboard shortcuts and a UI that updates live – on infrastructure you
control.

Marshmail is a **mail client, not a mail server.** Like Roundcube or Thunderbird, it connects to an
existing mailbox over IMAP and sends through SMTP submission: your own
[docker-mailserver](https://github.com/docker-mailserver/docker-mailserver) or Dovecot/Postfix,
a hosting provider, or even Gmail and Microsoft 365. The IMAP server stays the source of truth for
your mail ([ADR 0005](docs/adr/0005-imap-source-of-truth.md)); Marshmail keeps a fast local mirror in
Postgres plus the data that only Marshmail has (labels, snoozes, filters, drafts, settings).

## Why: Gmail without its limits

Gmail is a great product with limits you cannot negotiate. Marshmail keeps the experience and
removes the limits that come from someone else owning the service:

| | Gmail (free tier) | Marshmail |
|---|---|---|
| Storage | 15 GB, shared with Google Drive and Google Photos | No Marshmail quota: limited only by the disk of your IMAP server (for example docker-mailserver/Dovecot) and of the Marshmail host |
| Mailboxes | Google mailboxes; other providers only through limited import/forwarding | Any IMAP/SMTP provider; several mailboxes per user side by side (the admin sets the cap, default 5) and as many users as your host can serve |
| Ads and content processing | Ads in the free tier; mail is stored and processed by Google | No ads, no tracking; mail travels only between your browser, your Marshmail host and your mail servers |
| Data ownership | Google's data centres, Google's terms | Your server, your Postgres, your backups (`scripts/backup.sh`) |
| Account lockout | A suspended Google account takes the mailbox (and every other Google service) with it | Nobody else can lock you out of your own instance |
| Multiple providers | One provider | Your own domain, a hosting mailbox and a Gmail or Microsoft 365 account in one UI |
| Self-hosting and offline | SaaS only | Docker Compose on your hardware; installable PWA with offline reading of cached lists and messages |
| Source code | Proprietary | Open source (MIT orchestration, AGPL-3.0 server and clients) |

The fine print:

- Marshmail does not receive mail for your domain. To get rid of the 15 GB limit you need an IMAP
  server whose storage you control (docker-mailserver, Dovecot or a provider with the quota you
  want). A Gmail mailbox connected to Marshmail still has Gmail's quota.
- Marshmail mirrors messages into Postgres and a blob store on its own host, so that host needs disk too
  (`MARSHMAIL_MIRROR_MAX_MESSAGE_BYTES` and `MARSHMAIL_MIRROR_QUOTA_PER_ACCOUNT` cap the mirror).
- By default "Add account" asks Mozilla's Thunderbird ISPDB for server settings
  (`MARSHMAIL_AUTOCONFIG_ISPDB_URL=off` disables it), and OAuth2 sign-in talks to Google or Microsoft
  once you enable it.

## Features

- **Gmail-style UI** (marshmail-web): conversation threads, multiple labels, archive, star, important,
  spam, trash, hover actions, virtualised lists (5000 threads scroll without long tasks), undo for
  every action, sync and offline banners.
- **Compose**: several compose windows, TipTap editor, address suggestions, attachments with
  progress, inline images (`cid:`), server-side autosave with exactly one copy in the Drafts
  folder, reply / reply all / forward with the original attachments, **undo send** and
  **scheduled send**.
- **Search** with Gmail syntax parsed on the server (`from:`, `to:`, `subject:`,
  `has:attachment`, `is:`, `label:`, `in:`, dates, sizes, `OR`, `-`, brackets), suggestions
  (history, contacts, labels, operators), chips and an advanced search form.
- **Snooze** (a real `Snoozed` folder on the IMAP server, so other clients do not show snoozed mail
  in their inbox), **filters** (create from a search, apply to existing mail, forwarding),
  **user labels stored as IMAP keywords** (Thunderbird shows them as tags), nested and coloured
  labels.
- **Multiple accounts** per user with an account switcher, unread counters, `g 1`…`g 9`, a
  "From" picker and **Add account** with autoconfiguration (ISPDB, autoconfig, DNS SRV, verified
  guesses) and a connection test.
- **OAuth2 / XOAUTH2** for Gmail and Microsoft 365 ([ADR 0013](docs/adr/0013-oauth2-xoauth2.md)).
- **Two authentication modes**: `imap` (sign in with mailbox credentials) and `local` (Marshmail users
  with argon2id passwords, **TOTP** with backup codes, an **admin panel**)
  ([ADR 0011](docs/adr/0011-local-auth-mode-and-totp.md)).
- **Real-time updates** over Server-Sent Events with a polling fallback; changes made in other
  IMAP clients show up within seconds (IDLE).
- **PWA**: installable, offline reading of cached lists and messages, update banner.
- **Backup and restore** of the Marshmail-only metadata or of the whole database
  ([ADR 0014](docs/adr/0014-metadata-backup-format.md)); blobs on the filesystem or in **S3**
  ([ADR 0012](docs/adr/0012-s3-blobstore.md)).
- **Hardening**: per-IP rate limits, security headers and CSP, trusted proxies, a security log
  for fail2ban, anti-SSRF checks on every outbound connection ([threat model](docs/threat-model.md)).
- **Android app** (marshmail-mobile, unreleased): Gmail-for-Android look and mail feature parity with
  marshmail-web 0.3.0 – see [Status and roadmap](#status-and-roadmap).
- marshmail-web UI in **English** by default, **Polish** selectable in Settings.

## Repositories

| Repository | License | Contents | Artefact |
|---|---|---|---|
| [`marshmail`](https://github.com/marshmail/marshmail) (this one) | MIT | Orchestration (Compose, Caddy, scripts), documentation, ADRs, smoke and backup tests | release tag + Compose file with pinned images |
| [`marshmail-server`](https://github.com/marshmail/marshmail-server) | AGPL-3.0 | Go backend: REST API (OpenAPI), SSE, IMAP sync, SMTP sending, background workers | `ghcr.io/marshmail/marshmail-server` |
| [`marshmail-web`](https://github.com/marshmail/marshmail-web) | AGPL-3.0 | React/TypeScript single-page app and PWA, consumer of the OpenAPI contract | `ghcr.io/marshmail/marshmail-web` |
| [`marshmail-mobile`](https://github.com/marshmail/marshmail-mobile) | AGPL-3.0 | React Native/Expo app (Android; iOS later), thin client of the same API with bearer sign-in | `expo export` bundle in CI; APK via `expo prebuild` + Gradle (distribution not set up yet) |

Current versions: `marshmail` 0.12.0, `marshmail-server` 0.12.0, `marshmail-web` 0.10.0, `marshmail-mobile` 0.1.0
(unreleased). Which versions work together: [compatibility matrix](docs/compat-matrix.md).

## Requirements

Production:

- Linux host with Docker Engine and Docker Compose v2 (2.24 or newer).
- Depending on the [variant](#choose-a-variant): for `caddy`, a DNS record (A/AAAA) for the
  instance domain pointing to the host and ports 80 and 443 open (Caddy obtains the certificate via
  ACME); for `http`, a free port 8080 and a trusted network; for `nginx`, your nginx with a
  certificate for the domain.
- Outbound access to your mail servers (IMAP 993/143, SMTP 587/465) and to HTTPS (ISPDB, OAuth2
  providers).
- An IMAP/SMTP server to connect to. It is not part of this stack.
- Memory: `marshmail-server` stays within a few hundred MB (200,000-message test: 77 MiB peak RSS). Disk
  for Postgres and blobs grows with the mirrored mailboxes.

Development:

- Docker with Compose v2, and Git.
- Bash: Linux/macOS, or Git Bash on Windows (all scripts run there).
- Optional: Go 1.26+ and Node.js 22+ to run `marshmail-server` or `marshmail-web` outside containers.

## Quick start: production

The production stack is a base file, [`docker-compose.yml`](docker-compose.yml) (Postgres,
`marshmail-server`, `marshmail-web`, no proxy and no host ports), plus **one variant overlay** that puts a
reverse proxy in front of it. The proxy is required: `marshmail-web` serves only the SPA, and the proxy
routes `/api` and `/healthz` to `marshmail-server`.

### Choose a variant

| Variant | When to use | Exposes | Requires |
|---|---|---|---|
| **`caddy`** (recommended) | A public instance on its own host | 80 and 443 (+ UDP 443, HTTP/3) | `MARSHMAIL_DOMAIN` with a DNS record pointing at the host; ports 80/443 reachable for ACME |
| **`http`** | A trusted LAN, a test, or behind a TLS terminator you already run | 8080 (`MARSHMAIL_HTTP_PORT`), plain HTTP | `MARSHMAIL_PUBLIC_URL=http://<host>:8080`; a trusted network |
| **`nginx`** | A host that already runs nginx with certbot (e.g. Portainer) | nothing; nginx reaches the stack over its Docker network | `MARSHMAIL_PUBLIC_URL`, `MARSHMAIL_PROXY_NETWORK`, `MARSHMAIL_TRUSTED_PROXIES`, a certificate in nginx |

The commands, from the repository root:

```sh
docker compose -f docker-compose.yml -f deploy/caddy/docker-compose.yml up -d   # caddy
docker compose -f docker-compose.yml -f deploy/http/docker-compose.yml up -d    # http
docker compose -f docker-compose.yml -f deploy/nginx/docker-compose.yml up -d   # nginx
```

The same `-f` files go into every later `docker compose` command that creates or changes containers
(`up`, `pull`, `down`, `logs`). To avoid repeating them, set them once in `.env`, then a plain
`docker compose up -d` uses them (the separator is `;` on Windows):

```sh
COMPOSE_FILE=docker-compose.yml:deploy/caddy/docker-compose.yml
```

The rest of this README writes plain `docker compose …` and assumes `COMPOSE_FILE` or the `-f`
files. `docker compose exec marshmail-server …` also works without them (the base file defines the
service). All variants use the Compose project `marshmail-prod` and the same volumes, so switching
variants keeps the data: `down` with the old files, `up -d` with the new ones.

### Install (variant `caddy`)

```sh
git clone --branch v0.12.0 https://github.com/marshmail/marshmail.git && cd marshmail
cp .env.example .env
openssl rand -base64 32     # -> MARSHMAIL_SECRET_KEY
openssl rand -hex 24        # -> MARSHMAIL_POSTGRES_PASSWORD
$EDITOR .env                # production section: MARSHMAIL_DOMAIN, the two secrets, MARSHMAIL_DEFAULT_*, COMPOSE_FILE
docker compose up -d
docker compose logs -f marshmail-server        # migrations run at start-up, then it listens on :8080
curl -fsS https://mail.example.com/healthz && curl -fsS https://mail.example.com/api/v1/meta
```

Open `https://<MARSHMAIL_DOMAIN>` and sign in with a mailbox of the default server (mode `imap`). The
first sign-in creates the Marshmail user and its account. Keep a copy of `MARSHMAIL_SECRET_KEY` **separately
from database backups**: without it, stored mailbox passwords, OAuth2 tokens and TOTP secrets
cannot be decrypted. `MARSHMAIL_DOMAIN=localhost` gets a certificate from Caddy's internal CA, for a
local test.

### Variant `http` (port 8080, no TLS)

The same Caddy and [`Caddyfile`](deploy/caddy/Caddyfile) as `caddy`, with the site address
`http://:8080`: no certificates, no redirect to HTTPS, no HSTS. In `.env`, instead of `MARSHMAIL_DOMAIN`:

```sh
MARSHMAIL_PUBLIC_URL=http://192.168.1.10:8080   # exactly the address in the browser
COMPOSE_FILE=docker-compose.yml:deploy/http/docker-compose.yml
# MARSHMAIL_HTTP_PORT=8081                      # another host port; 127.0.0.1:8080 = loopback only
```

> **Warning:** without TLS, mailbox passwords, session cookies and mail cross the network in
> cleartext. Use this variant only on a network you trust, or publish it on loopback
> (`MARSHMAIL_HTTP_PORT=127.0.0.1:8080`) behind a TLS terminator on the same host.

`MARSHMAIL_PUBLIC_URL` is required here. `marshmail-server` derives from it the session cookie (`Secure` only
for `https://`) and HSTS (only for `https://`), and accepts state-changing requests only with an
`Origin` equal to it or to the served host, so it must match what users type, including the port.
Behind your own TLS terminator set `MARSHMAIL_PUBLIC_URL=https://<domain>`; the terminator's address is
then the client address that `marshmail-server` logs and rate-limits, unless you configure Caddy's
`trusted_proxies` and `MARSHMAIL_TRUSTED_PROXIES` for it.

### Variant `nginx` (an existing nginx, Portainer)

[`deploy/nginx/`](deploy/nginx/README.md): an overlay that attaches `marshmail-server` and `marshmail-web`
to the network of your nginx container, an nginx server block ([`marshmail.conf`](deploy/nginx/marshmail.conf),
the equivalent of the `Caddyfile`), the variables
([`deploy/nginx/.env.example`](deploy/nginx/.env.example)) and the steps for the certificate
(certbot webroot) and for a Portainer stack from this git repository.

Details (docker-mailserver on the same host, mode `local` and the first admin, upgrades, backups,
S3, fail2ban, OAuth2): [Running in production](#running-in-production).

## Quick start: development

```sh
mkdir marshmail && cd marshmail
git clone https://github.com/marshmail/marshmail.git
git clone https://github.com/marshmail/marshmail-server.git
git clone https://github.com/marshmail/marshmail-web.git

cd marshmail
scripts/dev-up.sh
scripts/seed-mail.sh --all     # sample mail; run it before the first sign-in
```

The repositories must be siblings (`marshmail/{marshmail,marshmail-server,marshmail-web}`): the dev Compose file
builds from `../marshmail-server` and `../marshmail-web`.

`scripts/dev-up.sh` checks the sibling repositories, creates `.env` from `.env.example` when it is
missing, runs `docker compose -f docker-compose.dev.yml up -d --build`, waits for the mail server,
creates the missing test mailboxes and prints the service addresses. It is idempotent. Pass a list
of services to start only some of them, for example `scripts/dev-up.sh postgres mailserver` (mail
server only, no build of `marshmail-server`/`marshmail-web`) or
`scripts/dev-up.sh postgres mailserver marshmail-server` (backend only).

```sh
curl localhost:8080/healthz     # marshmail-server -> {"status":"ok"}
# http://localhost:5173         # marshmail-web (Vite dev server with HMR)
```

Sign in at <http://localhost:5173> as `dev1@marshmail.test` / `devpass1`.

### Dev mail server and test mailboxes

The dev stack runs [docker-mailserver](https://github.com/docker-mailserver/docker-mailserver) 16
(Dovecot 2.4) **without TLS and without spam filters – for development only**. Its configuration is
in `dev/dms/config/` (`dovecot.cf` allows plaintext authentication without TLS).

| Mailbox | Password |
|---|---|
| `dev1@marshmail.test` | `devpass1` |
| `dev2@marshmail.test` | `devpass2` |
| `dev3@marshmail.test` | `devpass3` |

The password hashes are committed in `dev/dms/config/postfix-accounts.cf`, so start-up is
deterministic; `dev-up.sh` also creates missing mailboxes. These passwords are for development
only.

### Sample mail

`seed/mail/` holds over 60 fictional messages: threads, Sent items, out-of-order replies, HTML,
Base64/quoted-printable, ISO-8859-2 and Windows-1250 charsets, attachments, an inline image and a
message without `Message-ID`.

```sh
scripts/seed-mail.sh                              # SMTP: 54 messages to dev1@marshmail.test's INBOX
scripts/seed-mail.sh --append                     # IMAP APPEND: Sent (11) and 3 INBOX messages with flags and dates
scripts/seed-mail.sh --all --shuffle --delay 1    # both modes, random order, 1 s apart
scripts/seed-mail.sh --to dev2@marshmail.test          # another recipient
```

After `--all`, `dev1@marshmail.test` has 57 messages in INBOX and 11 in Sent. The script does not
detect duplicates; for a clean start run `docker compose -f docker-compose.dev.yml down -v`. The
corpus is generated by `node scripts/gen-seed.mjs` (the output is committed). `--append` to a
mailbox other than `devN@marshmail.test` needs `MARSHMAIL_SEED_PASSWORD`; `MARSHMAIL_COMPOSE_FILE` selects another
Compose stack.

### Connecting Thunderbird to the dev mail server

- Incoming: IMAP, host `localhost`, port `1143` (`MARSHMAIL_DEV_IMAP_PORT`), no connection security,
  normal password.
- Outgoing: SMTP, host `localhost`, port `1587` (`MARSHMAIL_DEV_SUBMISSION_PORT`), no encryption, the
  same password.
- Username: the full address, for example `dev1@marshmail.test`.

A second client is handy to watch Marshmail's changes on the server (tags, folders, Snoozed).

### Dev ports

| Service | Default host port | Variable in `.env` |
|---|---|---|
| Postgres | `5432` | `MARSHMAIL_DEV_PG_PORT` |
| marshmail-server | `8080` | `MARSHMAIL_DEV_SERVER_PORT` |
| marshmail-web (Vite) | `5173` | `MARSHMAIL_DEV_WEB_PORT` |
| IMAP | `1143` | `MARSHMAIL_DEV_IMAP_PORT` |
| SMTP (port 25 in the container) | `2525` | `MARSHMAIL_DEV_SMTP_PORT` |
| SMTP submission | `1587` | `MARSHMAIL_DEV_SUBMISSION_PORT` |

If a port is taken, change it in `.env` and run `scripts/dev-up.sh` again.

### Running marshmail-web or marshmail-mobile outside Compose

Backend in Compose, Vite on the host (faster HMR, especially on Windows):

```sh
scripts/dev-up.sh postgres mailserver marshmail-server
cd ../marshmail-web && npm ci
VITE_API_PROXY=http://localhost:8080 npm run dev     # the port is your MARSHMAIL_DEV_SERVER_PORT
```

`marshmail-mobile` is not part of the Compose stack. Clone it next to the others and point the app at
the dev API:

```sh
git clone https://github.com/marshmail/marshmail-mobile.git ../marshmail-mobile
scripts/dev-up.sh postgres mailserver marshmail-server
scripts/seed-mail.sh --all
cd ../marshmail-mobile && npm ci
npx expo start          # Expo Go on the phone: scan the QR code (no Android SDK needed)
npx expo run:android    # development build on an emulator/device (needs the Android SDK)
```

On the sign-in screen use `http://10.0.2.2:<MARSHMAIL_DEV_SERVER_PORT>` in the Android emulator, or
your computer's LAN address on a phone (`localhost` is the phone itself). Cleartext HTTP works only
in Expo Go and debug builds. See the [marshmail-mobile README](https://github.com/marshmail/marshmail-mobile#readme).

## Configuration

All configuration is environment variables. [`.env.example`](.env.example) is the template for
both stacks; copy it to `.env` (git ignores `.env`; `dev-up.sh` makes the copy for you).

- The **production** stack (`docker-compose.yml` with a variant) passes **every `MARSHMAIL_*` variable from `.env`** to
  `marshmail-server` (`env_file`; another file: `MARSHMAIL_ENV_FILE`), so any `marshmail-server` setting can be set
  in `.env`.
- The **dev** stack (`docker-compose.dev.yml`) does not read the instance variables from `.env`:
  the dev values are written in the Compose file. It reads only the dev ports and the sync engine
  variables below.

The complete list of `marshmail-server` variables, with defaults and validation rules, is in the
[marshmail-server README](https://github.com/marshmail/marshmail-server#configuration).

### Production (`docker-compose.yml` and the variants)

| Variable | Default | Description |
|---|---|---|
| `COMPOSE_FILE` | – | Optional: the base and variant files (`docker-compose.yml:deploy/<variant>/docker-compose.yml`), so that plain `docker compose` commands use them. |
| `MARSHMAIL_DOMAIN` | – (required by `caddy`) | Domain of the instance. Caddy obtains an ACME certificate for it (`localhost` gets an internal certificate). |
| `MARSHMAIL_PUBLIC_URL` | `caddy`: `https://$MARSHMAIL_DOMAIN`; `http`, `nginx`: – (required) | Public URL. Must match the address in the browser (Origin check, `Secure` cookie, OAuth2 redirect). With `caddy`, change it only for another port or path. |
| `MARSHMAIL_SECRET_KEY` | – (required) | 32 random bytes, base64 (`openssl rand -base64 32`). Encrypts mailbox passwords, OAuth2 tokens and TOTP secrets. Keep a copy separate from backups. Empty stops start-up. |
| `MARSHMAIL_POSTGRES_PASSWORD` | – (required) | Postgres password inside the Compose network, without characters that need URL encoding (`openssl rand -hex 24`). Empty stops start-up. |
| `MARSHMAIL_SERVER_TAG` | `0.12.0` | Image tag of `ghcr.io/marshmail/marshmail-server`. |
| `MARSHMAIL_WEB_TAG` | `0.10.0` | Image tag of `ghcr.io/marshmail/marshmail-web`. |
| `MARSHMAIL_SERVER_IMAGE` / `MARSHMAIL_WEB_IMAGE` | `ghcr.io/marshmail/marshmail-server` / `ghcr.io/marshmail/marshmail-web` | Image repositories, e.g. your own registry. |
| `MARSHMAIL_HTTP_PORT` / `MARSHMAIL_HTTPS_PORT` | `caddy`: `80` / `443`; `http`: `8080` / – | Host ports of Caddy (HTTPS also on UDP for HTTP/3). `127.0.0.1:8080` publishes on loopback only. |
| `MARSHMAIL_NETWORK_SUBNET` | `172.29.250.0/24` | Fixed subnet of the Compose network (Caddy connects from it); change it on collision. |
| `MARSHMAIL_TRUSTED_PROXIES` | `$MARSHMAIL_NETWORK_SUBNET`; `nginx`: – (required) | Proxies whose `X-Forwarded-For` is trusted. Add a load balancer in front of Caddy here; with `nginx`, the subnet of `MARSHMAIL_PROXY_NETWORK`. |
| `MARSHMAIL_PROXY_NETWORK` | – (required by `nginx`) | Existing Docker network of the nginx container; `marshmail-server` and `marshmail-web` join it. |
| `MARSHMAIL_ENV_FILE` | `.env` | File passed to `marshmail-server` as `env_file`. |
| `MARSHMAIL_AUTH_MODE` | `imap` | `imap`: sign in with mailbox credentials of the default server. `local`: Marshmail users created by an admin. |
| `MARSHMAIL_DEFAULT_IMAP_HOST` | – | Default IMAP server (required in mode `imap`). For docker-mailserver on the same host see [Running in production](#docker-mailserver-on-the-same-host). |
| `MARSHMAIL_DEFAULT_IMAP_PORT` / `MARSHMAIL_DEFAULT_IMAP_TLS` | `993` / `implicit` | Port and TLS mode (`implicit` or `starttls`). |
| `MARSHMAIL_DEFAULT_SMTP_HOST` | `MARSHMAIL_DEFAULT_IMAP_HOST` | Default SMTP submission server. |
| `MARSHMAIL_DEFAULT_SMTP_PORT` / `MARSHMAIL_DEFAULT_SMTP_TLS` | `587` / `starttls` | Port and TLS mode. |
| `MARSHMAIL_DEFAULT_LOGIN_FORMAT` | `email` | `email` or `localpart` (then `MARSHMAIL_DEFAULT_DOMAIN` is required). |
| `MARSHMAIL_ALLOW_CUSTOM_SERVERS` | `false` | Mode `imap`: let users add mailboxes on other servers. Always allowed in mode `local`. |
| `MARSHMAIL_CUSTOM_SERVER_ALLOWLIST` | empty | Private hosts, IPs or CIDRs that custom servers may resolve to (anti-SSRF exceptions). |
| `MARSHMAIL_MAX_ACCOUNTS_PER_USER` | `5` | Mail accounts per Marshmail user. |
| `MARSHMAIL_LOG_FORMAT` | `text` in `.env.example` (`json` in the server) | `text` is convenient for fail2ban on Docker logs. |
| `MARSHMAIL_RATE_LIMIT_API` / `MARSHMAIL_RATE_LIMIT_AUTH` | `600/m` / `20/m` | Per-IP rate limits for the API and for sign-in, password change and TOTP. |
| `MARSHMAIL_HSTS` | `true` | HSTS on API responses over HTTPS. |
| `MARSHMAIL_AUTOCONFIG_ISPDB_URL` | `https://autoconfig.thunderbird.net/v1.1/` | ISPDB for account autoconfiguration; `off` disables it. |
| `MARSHMAIL_OAUTH_GOOGLE_CLIENT_ID` / `MARSHMAIL_OAUTH_GOOGLE_CLIENT_SECRET` | empty | Enables "Sign in with Google" (set both). See the [OAuth2 guide](docs/admin/oauth.md). |
| `MARSHMAIL_OAUTH_MICROSOFT_CLIENT_ID` / `MARSHMAIL_OAUTH_MICROSOFT_CLIENT_SECRET` | empty | Enables "Sign in with Microsoft" (set both). |
| `MARSHMAIL_OAUTH_MICROSOFT_TENANT` | `common` | `common`, `organizations`, `consumers` or a tenant id/domain. |

### Sync engine and limits

`docker-compose.dev.yml` passes these to the dev `marshmail-server`; in production set them in `.env`.
The values shown are the defaults.

| Variable | Default | Description |
|---|---|---|
| `MARSHMAIL_SYNC_MAX_CONNECTIONS_PER_ACCOUNT` | `3` | IMAP connections per account (minimum 2: sync + IDLE; the third is for write-back). |
| `MARSHMAIL_SYNC_INITIAL_CONCURRENCY` | `2` | Accounts doing their initial sync at the same time. |
| `MARSHMAIL_SYNC_POLL_INTERVAL` | `5m` | Poll/STATUS sweep of folders. |
| `MARSHMAIL_SYNC_BACKFILL_RATE` | `5MB/s` | Pace of the body backfill per account. |
| `MARSHMAIL_MIRROR_MAX_MESSAGE_BYTES` | `50MB` | Larger messages keep headers only; bodies are fetched on demand. |
| `MARSHMAIL_MIRROR_QUOTA_PER_ACCOUNT` | `0` | Stop the body backfill of an account at this many bytes (`0` = no limit). |
| `MARSHMAIL_UNDO_WINDOW` | `10s` | Undo window of folder moves before they are written to the server. |
| `MARSHMAIL_MAX_ATTACHMENT_BYTES` | `25MB` | Largest upload and outgoing message. |
| `MARSHMAIL_SYNC_KEYWORD_FOLDER_LIMIT` | `26` | IMAP keywords per folder (Dovecot maildir: 26; `0` = no limit, for example sdbox/mdbox). |

### Blob storage

| Variable | Default | Description |
|---|---|---|
| `MARSHMAIL_BLOB_BACKEND` | `fs` | `fs`: directory `MARSHMAIL_BLOB_FS_DIR` (`/data/blobs`, volume `blobs`). `s3`: an S3/MinIO bucket that must already exist. |
| `MARSHMAIL_BLOB_S3_ENDPOINT`, `MARSHMAIL_BLOB_S3_BUCKET`, `MARSHMAIL_BLOB_S3_ACCESS_KEY`, `MARSHMAIL_BLOB_S3_SECRET_KEY` | – | Required with `s3`. |
| `MARSHMAIL_BLOB_S3_REGION` / `MARSHMAIL_BLOB_S3_PREFIX` | `us-east-1` / empty | Region and key prefix. |
| `MARSHMAIL_BLOB_S3_USE_SSL` / `MARSHMAIL_BLOB_S3_PATH_STYLE` | `true` / `true` | Path-style addressing suits MinIO; use `false` for AWS virtual-hosted style. |

### Dev stack, test stacks and scripts

| Variable | Default | Used by |
|---|---|---|
| `MARSHMAIL_DEV_PG_PORT`, `MARSHMAIL_DEV_SERVER_PORT`, `MARSHMAIL_DEV_WEB_PORT`, `MARSHMAIL_DEV_IMAP_PORT`, `MARSHMAIL_DEV_SMTP_PORT`, `MARSHMAIL_DEV_SUBMISSION_PORT` | see [Dev ports](#dev-ports) | `docker-compose.dev.yml`, scripts, marshmail-web e2e |
| `MARSHMAIL_BT_PG_PORT`, `MARSHMAIL_BT_SERVER_PORT`, `MARSHMAIL_BT_IMAP_PORT`, `MARSHMAIL_BT_SMTP_PORT`, `MARSHMAIL_BT_SUBMISSION_PORT` | `15432`, `18080`, `11143`, `12525`, `11587` | `docker-compose.backup-test.yml` |
| `MARSHMAIL_COMPOSE_FILE` | `COMPOSE_FILE` from `.env`, else `docker-compose.yml` (`seed-mail.sh`: `docker-compose.dev.yml`) | Compose file(s) used by `backup.sh`, `restore.sh` and `seed-mail.sh`; `backup.sh`/`restore.sh` take a `:`-separated list. `restore.sh full` recreates `marshmail-server` and needs the variant files. |
| `MARSHMAIL_BACKUP_WAIT` | `60` | Seconds `backup.sh metadata` waits for pending write-back |
| `MARSHMAIL_BLOBS_VOLUME` | detected | Blob volume for `backup.sh full` / `restore.sh full` |
| `MARSHMAIL_TAR_IMAGE` | `alpine:3.22` | Image used to archive the blob volume |
| `MARSHMAIL_SEED_PASSWORD` | – | Mailbox password for `seed-mail.sh --append` to a non-dev mailbox |
| `MARSHMAIL_E2E_BASE`, `MARSHMAIL_E2E_USER`, `MARSHMAIL_E2E_PASSWORD` | `http://localhost:$MARSHMAIL_DEV_SERVER_PORT`, `dev1@marshmail.test`, `devpass1` | `scripts/e2e-smoke.sh` |
| `MARSHMAIL_E2E_LIST_MAX_MS`, `MARSHMAIL_E2E_EVENT_MAX_MS`, `MARSHMAIL_E2E_MIN_INBOX` | `10000`, `2000`, `0` | `scripts/e2e-smoke.sh` thresholds |
| `MARSHMAIL_BT_TIMEOUT` | `180` | Wait timeout (seconds) of `scripts/e2e-backup-restore.sh` |

Test-only variables of `marshmail-server` (`MARSHMAIL_REQUIRE_DOCKER`, `MARSHMAIL_BENCH_*`, `MARSHMAIL_SYNC_TEST_*`) are
described in the [marshmail-server README](https://github.com/marshmail/marshmail-server#testing).

## Running in production

The [administrator guide](docs/admin/README.md) is the full reference. The essentials follow.

### The stack

The base [`docker-compose.yml`](docker-compose.yml) uses the Compose project `marshmail-prod`, so it never
shares volumes with the dev project `marshmail`. It defines the services every variant shares; each
variant overlay in `deploy/` adds only the proxy (see [Choose a variant](#choose-a-variant)):

| Service | Image | Notes |
|---|---|---|
| `postgres` | `postgres:17` | Volume `pgdata`, no host port. |
| `blobs-init` | `alpine:3.22` | One-shot `chown` of the `blobs` volume for the nonroot (65532) server image. |
| `marshmail-server` | `ghcr.io/marshmail/marshmail-server:${MARSHMAIL_SERVER_TAG}` | Distroless, nonroot, no host port; migrations at start-up under a Postgres advisory lock; `json-file` logs rotated at 10 MB × 5. |
| `marshmail-web` | `ghcr.io/marshmail/marshmail-web:${MARSHMAIL_WEB_TAG}` | Static build served by nginx inside the image; no `/api` proxy, no host port. |

| Variant file | Adds | Notes |
|---|---|---|
| [`deploy/caddy/docker-compose.yml`](deploy/caddy/docker-compose.yml) | `caddy` (`caddy:2.10`) on 80/443 (+ UDP 443 for HTTP/3), volumes `caddy-data`, `caddy-config` | TLS via ACME for `MARSHMAIL_DOMAIN`. [`Caddyfile`](deploy/caddy/Caddyfile): `/api/v1/events` without buffering, `/api/*` and `/healthz` to `marshmail-server`, everything else to `marshmail-web`; security headers, CSP and HSTS for the SPA. |
| [`deploy/http/docker-compose.yml`](deploy/http/docker-compose.yml) | `caddy` on 8080 | The same `Caddyfile` with the site address `http://:8080`: no TLS and no HSTS. Requires `MARSHMAIL_PUBLIC_URL`. |
| [`deploy/nginx/docker-compose.yml`](deploy/nginx/docker-compose.yml) | the external network `MARSHMAIL_PROXY_NETWORK` for `marshmail-server` and `marshmail-web` | Your nginx proxies with [`marshmail.conf`](deploy/nginx/marshmail.conf). Requires `MARSHMAIL_PUBLIC_URL` and `MARSHMAIL_TRUSTED_PROXIES`. |

The images are published by the `release.yml` GitHub Actions workflow of `marshmail-server` and
`marshmail-web`: a `vX.Y.Z` tag publishes `:X.Y.Z`, `:X.Y` and `:latest` (amd64/arm64), and a push to
`main` publishes `:edge`. A new GHCR package has to be made public once (Package settings → Change
visibility), otherwise `docker pull` without signing in to `ghcr.io` fails.

To build the images from the sibling repositories instead of pulling them (before images are
published, or to test the production stack), add the build overlay after the variant file:

```sh
docker compose -f docker-compose.yml -f deploy/caddy/docker-compose.yml -f docker-compose.build.yml up -d --build
```

### docker-mailserver on the same host

Attach the mail server container to Marshmail's network with an alias equal to the name in its
certificate (so that TLS verifies) and use that name as `MARSHMAIL_DEFAULT_IMAP_HOST` and
`MARSHMAIL_DEFAULT_SMTP_HOST`. The network `marshmail-prod_default` is created by the first
`docker compose up` of Marshmail. In docker-mailserver's Compose file:

```yaml
services:
  mailserver:
    networks:
      default: {}
      marshmail:
        aliases: [mail.example.com]
networks:
  marshmail:
    external: true
    name: marshmail-prod_default
```

The default host is trusted (it bypasses the anti-SSRF filter), so a private address is fine. For
an external server use its public host name with 993/`implicit` and 587/`starttls` (or
465/`implicit`).

### Users and admins

- Mode `imap`: the first sign-in with mailbox credentials creates the user. Make someone an admin
  with `docker compose exec marshmail-server /marshmail-server user admin --email X --set=true`.
- Mode `local` (`MARSHMAIL_AUTH_MODE=local`): an admin creates users; users add their mailboxes (any
  server, autoconfiguration, OAuth2) in the UI. `MARSHMAIL_DEFAULT_IMAP_HOST` is optional.

```sh
docker compose exec marshmail-server /marshmail-server user add --email admin@example.com --admin   # prints a generated password once
echo 'a long password' | docker compose exec -T marshmail-server /marshmail-server user add --email ala@example.com --password-stdin
docker compose exec -T marshmail-server /marshmail-server user passwd --email ala@example.com       # new password from stdin
docker compose exec marshmail-server /marshmail-server user list
```

Users turn on TOTP in Settings → Security, and admins should. A lost device without backup codes:
Administration → Users → reset TOTP. Switching a running instance from `imap` to `local` has not
been tested; choose the mode at installation.

Prefer revocable credentials over main passwords: OAuth2 or an app password for Gmail, OAuth2 for
Microsoft 365 (Exchange Online has password authentication for IMAP/SMTP turned off), a separate
Dovecot `passdb` for your own server. Marshmail stores mailbox credentials reversibly (encrypted with
`MARSHMAIL_SECRET_KEY`), see the [threat model](docs/threat-model.md).

### Upgrades

Coming from **Silopost** (0.11.1 or older): the rename is a one-time migration with its own steps,
not an ordinary upgrade – [docs/migrating-from-silopost.md](docs/migrating-from-silopost.md).

1. Read the release notes and the [compatibility matrix](docs/compat-matrix.md).
2. Back up: `scripts/backup.sh full` (and `metadata`).
3. Move to the new tag of this repository (`git pull && git checkout vX.Y.Z`; the defaults of
   `MARSHMAIL_SERVER_TAG`/`MARSHMAIL_WEB_TAG` follow it) or set the tags in `.env`.
4. `docker compose pull && docker compose up -d` (with `COMPOSE_FILE` or the `-f` files of your
   variant). Migrations run at start-up; check them with
   `docker compose exec marshmail-server /marshmail-server migrate version`. Coming from a version where
   Caddy was part of `docker-compose.yml` (the `Caddyfile` in the repository root): use the
   `caddy` variant (`COMPOSE_FILE=docker-compose.yml:deploy/caddy/docker-compose.yml`); its
   volumes keep their names, so the certificates stay.
5. `GET /api/v1/meta` reports `minWebVersion` (`0.3.0` for server 0.12.0); open tabs of an older
   marshmail-web ask the user to reload. Upgrade server and web together.
6. There is no automatic downgrade between releases: go back to the previous tags and run
   `scripts/restore.sh full` with the backup from step 2.

The upgrade path is tested in the `marshmail-server` CI (`scripts/upgrade-test.sh`); 0.4.0 → 0.5.0 passed
locally (schema 9 → 52, `reconcile` without drift).

### Backup and restore

Postgres holds a **cache** of the mail (rebuilt from IMAP by the sync) and **metadata** that exists
only in Marshmail. The mail itself lives on the IMAP server and is backed up there.

```sh
scripts/backup.sh metadata --out backups/        # default mode; --user EMAIL for one user
scripts/backup.sh full --out backups/            # pg_dump -Fc of the database + tar.gz of the blob volume
scripts/restore.sh metadata backups/marshmail-metadata-<ts>.json [--merge]
scripts/restore.sh full backups/marshmail-db-<ts>.dump [backups/marshmail-blobs-<ts>.tar.gz] [--yes]
```

Run `metadata` daily and `full` weekly or before upgrades; every file gets a `.sha256`. Restore
with the **same** `MARSHMAIL_SECRET_KEY`. In mode `imap`, do not sign in before importing a metadata
backup. The S3 bucket, `.env` and a changed `deploy/caddy/Caddyfile` or nginx `marshmail.conf` are not part of the backup. Full procedure, a cron
example and the limits: [docs/admin/backup.md](docs/admin/backup.md).

### S3, hardening, OAuth2

- **S3Store**: set `MARSHMAIL_BLOB_BACKEND=s3` and `MARSHMAIL_BLOB_S3_*`; the bucket must exist. A `full`
  backup does not include the bucket. Moving existing blobs from `fs` to `s3` is a manual copy
  ([admin guide](docs/admin/README.md#s3store)).
- **Hardening**: set `MARSHMAIL_TRUSTED_PROXIES` correctly (check that `ip=` in the `security event`
  log lines shows client addresses), never enable `MARSHMAIL_ALLOW_INSECURE_TRANSPORT`, consider
  `MARSHMAIL_ALLOW_CUSTOM_SERVERS=false` in mode `imap`, keep Postgres without a host port, and encrypt
  disks and backups. A fail2ban filter and jail for the Docker `json-file` log are in the
  [admin guide](docs/admin/README.md#hardening).
- **OAuth2** for Gmail and Microsoft 365: register an application with Google and in Microsoft
  Entra, set `MARSHMAIL_OAUTH_*`, and register the redirect URI
  `MARSHMAIL_PUBLIC_URL/api/v1/oauth/{google|microsoft}/callback`. Step by step:
  [docs/admin/oauth.md](docs/admin/oauth.md).

## Development

### Compose files

| File | Purpose |
|---|---|
| [`docker-compose.yml`](docker-compose.yml) | Production base (project `marshmail-prod`): Postgres 17, `marshmail-server` and `marshmail-web` from published images; no proxy, no host ports. |
| [`deploy/caddy/docker-compose.yml`](deploy/caddy/docker-compose.yml) | Production variant `caddy`: Caddy with TLS (ACME) on 80/443, [`deploy/caddy/Caddyfile`](deploy/caddy/Caddyfile). |
| [`deploy/http/docker-compose.yml`](deploy/http/docker-compose.yml) | Production variant `http`: the same Caddy on 8080 without TLS. |
| [`deploy/nginx/docker-compose.yml`](deploy/nginx/docker-compose.yml) | Production variant `nginx`: joins an existing nginx network ([`deploy/nginx/README.md`](deploy/nginx/README.md)). |
| [`docker-compose.build.yml`](docker-compose.build.yml) | Overlay for the production stack (after any variant file): builds `marshmail-server` (target `prod`) and `marshmail-web` from the sibling repositories. |
| [`docker-compose.dev.yml`](docker-compose.dev.yml) | Dev stack (project `marshmail`): Postgres, docker-mailserver, `marshmail-server` with hot reload (air), `marshmail-web` on Vite with polling file watching. |
| [`docker-compose.backup-test.yml`](docker-compose.backup-test.yml) | Separate stack (project `marshmail-bt`, ports `MARSHMAIL_BT_*`) with the production `marshmail-server` image and its own mail server, for the backup/restore test and some marshmail-web e2e runs. |
| [`docker-compose.local-auth.yml`](docker-compose.local-auth.yml) | Overlay for the `marshmail-bt` stack: `marshmail-server` in mode `local` (marshmail-web `local-auth` e2e). |

The dev `marshmail-server` uses a fixed, development-only `MARSHMAIL_SECRET_KEY`, plaintext IMAP/SMTP to the
dev mail server (`MARSHMAIL_ALLOW_INSECURE_TRANSPORT=true`) and `MARSHMAIL_PUBLIC_URL=http://localhost:5173`.
Never reuse these settings in production.

### Working on the applications

Each application repository documents its own workflow:

- [marshmail-server](https://github.com/marshmail/marshmail-server#development): Go, `make run`, sqlc,
  OpenAPI generation, integration tests with testcontainers.
- [marshmail-web](https://github.com/marshmail/marshmail-web#development): `npm run dev`, vitest, Playwright.
- [marshmail-mobile](https://github.com/marshmail/marshmail-mobile#development): Expo, jest, `expo export`.

## Testing

### API smoke test

`scripts/e2e-smoke.sh` checks two latency targets on a running dev stack:

- sign-in of `dev1@marshmail.test` (`POST /api/v1/session`) to a non-empty INBOX list
  (`GET /api/v1/threads?labelId=INBOX`) in **under 10 s** (initial sync);
- a message sent with `swaks` (inside the `mailserver` container) to `dev1@marshmail.test` appears in the
  SSE stream (`GET /api/v1/events`) as `message.new` in **under 2 s** (measured from the end of
  `swaks`; the script also prints the time from the start of the command, which includes about 1 s
  of `docker compose exec` overhead on Windows).

```sh
scripts/dev-up.sh postgres mailserver marshmail-server
scripts/seed-mail.sh              # before the first sign-in: the Marshmail account is created at sign-in
scripts/e2e-smoke.sh              # exit 0 = targets met, 1 = exceeded or error, 2 = server not running
```

It needs only `curl` and `docker compose` (no `jq`). The address comes from `MARSHMAIL_DEV_SERVER_PORT`
in `.env` (override: `MARSHMAIL_E2E_BASE`), the targets from `MARSHMAIL_E2E_LIST_MAX_MS` and
`MARSHMAIL_E2E_EVENT_MAX_MS`. Measuring the initial sync needs a fresh database:
`docker compose -f docker-compose.dev.yml rm -sf marshmail-server postgres && docker volume rm marshmail_pgdata`.

### Backup and restore test

`scripts/e2e-backup-restore.sh` runs end to end on the separate `marshmail-bt` stack (the dev stack is
not touched): seed mail, initial sync, a user label on 2 threads, archive, a draft with an
attachment, a message scheduled an hour ahead, a snoozed thread, a filter with a label, an INBOX
snapshot, `backup.sh metadata`, removal of the containers and of the `pgdata` and `blobs` volumes
(the mail server volume stays, like an external IMAP server), `restore.sh metadata` into an empty
database, a new sign-in and a comparison of everything above.

```sh
scripts/e2e-backup-restore.sh          # exit 0 = PASS, 1 = FAIL; ends with down -v of marshmail-bt
scripts/e2e-backup-restore.sh --keep   # keeps the marshmail-bt stack for inspection
```

### Web end-to-end tests

The user-facing behaviour (UI, sending, undo, drafts, offline, accessibility, search, snooze,
scheduled send, filters, labels as keywords, settings, shortcuts, multiple accounts, mode `local`,
PWA) is covered by the Playwright suite of marshmail-web (`npm run e2e`;
`npm run e2e -- --grep-invert @slow` skips the tests that wait 2–4 minutes). See the
[marshmail-web README](https://github.com/marshmail/marshmail-web#end-to-end-tests).

### CI of this repository

`.github/workflows/ci.yml` validates the Compose files (`docker compose config`, the production
base with each variant) and the `Caddyfile` for both site addresses (`caddy validate`), lints YAML and Markdown (`.markdownlint.yaml`) and runs shellcheck
on `scripts/`.

## Project structure

```text
marshmail/
├── docker-compose*.yml           # production base, build overlay, dev, backup-test, local-auth
├── deploy/                       # production variants (overlays for docker-compose.yml)
│   ├── caddy/                    # Caddy with TLS on 80/443; Caddyfile shared with http/
│   ├── http/                     # the same Caddy, plain HTTP on 8080
│   └── nginx/                    # behind an existing nginx (marshmail.conf, Portainer)
├── .env.example                  # configuration template (copy to .env)
├── dev/dms/config/               # dev docker-mailserver configuration and test mailboxes
├── seed/mail/                    # sample messages (.eml) for the dev mail server
├── scripts/
│   ├── dev-up.sh                 # start the dev stack
│   ├── seed-mail.sh              # load sample mail (SMTP and IMAP APPEND)
│   ├── gen-seed.mjs              # generate seed/mail/
│   ├── backup.sh, restore.sh     # metadata and full backup/restore
│   ├── e2e-smoke.sh              # API latency smoke test
│   └── e2e-backup-restore.sh     # backup/restore end-to-end test
└── docs/
    ├── adr/                      # architecture decision records
    ├── admin/                    # administrator guide, backup, OAuth2
    ├── compat-matrix.md          # version and mail server compatibility
    └── threat-model.md
```

## Status and roadmap

Marshmail is pre-1.0. The scope planned for 1.0 is implemented (`marshmail` 0.5.0 with `marshmail-server`
0.5.0 and `marshmail-web` 0.4.0). The API may still change before 1.0; every change is recorded in the
[compatibility matrix](docs/compat-matrix.md).

**Verified** (Windows 11 + Docker Desktop, docker-mailserver 16, November 2026):

- Sign-in to a listed INBOX in 2.0 s on a fresh database (54 messages); `message.new` over SSE in
  about 0.5 s.
- Initial sync of a 200,000-message mailbox in 99 min without errors, peak RSS 77 MiB (target
  512 MB).
- Backup/restore test: PASS (identical INBOX of 38 threads, labels, a draft with an attachment, a
  scheduled message, a snooze with the same wake time, a filter).
- Upgrade 0.4.0 → 0.5.0 with filters and snoozes: PASS.
- marshmail-web e2e: archive and undo (row gone from the DOM in about 20 ms), undo send, drafts in the
  server's Drafts folder, mail server going offline, a 5000-thread list, axe (WCAG 2.2 AA) without
  violations, search, snooze, scheduled send (delivered within ±30 s), filters, keywords, settings,
  shortcuts, multiple accounts, mode `local` with TOTP, PWA offline reload.
- The production stack built from source (`docker-compose.build.yml`): `/healthz`, `/api/v1/meta`
  and the SPA through Caddy with TLS, headers and CSP without violations.
- The production variants with the published images (server 0.7.0, web 0.6.0): `caddy` with
  `MARSHMAIL_DOMAIN=localhost` (HTTPS, HSTS on the SPA) and `http` (`/healthz`, `/api/v1/meta`, the SPA
  without HSTS, sign-in with a session cookie without `Secure`, a foreign `Origin` rejected with
  403); `nginx`: both services reachable by name from the proxy network, Postgres not.

**Known limitations and unverified areas**:

- **Gmail and Microsoft 365 (OAuth2/XOAUTH2) have not been tested against live accounts** – only
  against a fake provider and Dovecot with `AUTH=XOAUTH2`. The manual test steps are in the
  [compatibility matrix](docs/compat-matrix.md#oauth2-and-xoauth2-phase-5).
- Gmail accounts sync in generic IMAP mode: Gmail labels other than the special folders are not
  mapped to Marshmail labels, and threads are built by Marshmail, not by Gmail.
- Not verified: migrating blobs from `fs` to `s3`, fail2ban on a live host.
- Filters run in Marshmail (on new INBOX mail while Marshmail runs); they are not exported as Sieve scripts.
- No folder role mapping in the UI yet (the API `PUT /accounts/{id}/folders` exists; roles are
  detected from SPECIAL-USE and folder names). No bounce/DSN handling, no PDF thumbnails or viewer.
- **marshmail-mobile 0.1.0 is unreleased and has run only in a debug build on an Android 15 emulator.**
  Push notifications were checked there (2026-11-26); it has not been tried on a physical device,
  in a release build or on iOS. It is verified by typecheck, lint, 476 tests (jest-expo + msw), an
  Android Hermes bundle and a read-only API smoke test. Its UI is in English and Polish.

**Next (1.1)**: Gmail mode with `X-GM-LABELS`/`X-GM-MSGID`/`X-GM-THRID`, ManageSieve, OAuth2 for
native clients, a delta API for offline clients (`GET /changes`, `ETag` on lists), and for
marshmail-mobile an offline cache and signed APK/AAB builds (F-Droid).

## Documentation

- [docs/admin/](docs/admin/README.md) – administrator guide: production installation, mode `local`,
  app passwords, upgrades, [backup](docs/admin/backup.md), S3, hardening, [OAuth2](docs/admin/oauth.md)
- [docs/adr/](docs/adr/README.md) – architecture decision records
- [docs/compat-matrix.md](docs/compat-matrix.md) – compatibility of versions and mail servers
- [docs/threat-model.md](docs/threat-model.md) – threat model

## Contributing

Contributions are welcome. [CONTRIBUTING.md](CONTRIBUTING.md) describes the conventions and the
workflow shared by all four repositories: Conventional Commits, focused pull requests with green
CI, versioning rules and ADRs for architectural decisions. Before opening a pull request, run the
tests and linters of the repository you changed (each README lists them).

## License

This repository is licensed under the [MIT License](LICENSE). `marshmail-server`, `marshmail-web` and
`marshmail-mobile` are licensed under the GNU Affero General Public License v3.0.
