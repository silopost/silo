#!/usr/bin/env bash
# Starts the dev stack (docker-compose.dev.yml) and creates the test accounts in docker-mailserver.
# Usage: scripts/dev-up.sh [service ...]   (default all; e.g. `dev-up.sh postgres mailserver`)
# Idempotent: later runs break nothing.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

COMPOSE=(docker compose -f docker-compose.dev.yml)
ACCOUNTS=("dev1@marshmail.test:devpass1" "dev2@marshmail.test:devpass2" "dev3@marshmail.test:devpass3")

services=("$@")
needs_siblings=1
if [ ${#services[@]} -gt 0 ]; then
  needs_siblings=0
  for s in "${services[@]}"; do
    case "$s" in marshmail-server | marshmail-web) needs_siblings=1 ;; *) ;; esac
  done
fi

if [ "$needs_siblings" = 1 ]; then
  for d in ../marshmail-server ../marshmail-web; do
    if [ ! -d "$d" ]; then
      echo "Brak katalogu $d - repozytoria marshmail, marshmail-server i marshmail-web musza byc rodzenstwem." >&2
      echo "Mozesz uruchomic sam serwer poczty: $0 postgres mailserver" >&2
      exit 1
    fi
  done
fi

if [ ! -f .env ]; then
  cp .env.example .env
  echo "Utworzono .env z .env.example (zmien MARSHMAIL_DEV_*_PORT, gdy porty sa zajete)."
fi

# Variables from .env only for printing the addresses (compose reads .env itself).
set -a
# shellcheck disable=SC1091
. ./.env
set +a

"${COMPOSE[@]}" up -d --build "${services[@]}"

# Wait for the mailserver only when it is among the services being started.
want_mail=1
if [ ${#services[@]} -gt 0 ]; then
  want_mail=0
  for s in "${services[@]}"; do [ "$s" = mailserver ] && want_mail=1; done
fi

if [ "$want_mail" = 1 ]; then
  echo -n "Czekam na IMAP w mailserverze"
  ready=0
  for _ in $(seq 1 90); do
    # No pipe into grep -q: with pipefail its early exit can fail the pipeline (SC2337).
    listening="$("${COMPOSE[@]}" exec -T mailserver ss -lnt 2>/dev/null || true)"
    if grep -q ':143 ' <<<"$listening"; then
      ready=1
      break
    fi
    echo -n "."
    sleep 2
  done
  echo
  if [ "$ready" != 1 ]; then
    echo "Mailserver nie wystartowal w 180 s: ${COMPOSE[*]} logs mailserver" >&2
    exit 1
  fi

  existing="$("${COMPOSE[@]}" exec -T mailserver setup email list 2>/dev/null || true)"
  for acc in "${ACCOUNTS[@]}"; do
    addr="${acc%%:*}"
    pass="${acc#*:}"
    if grep -q "$addr" <<<"$existing"; then
      echo "Konto $addr istnieje."
    else
      "${COMPOSE[@]}" exec -T mailserver setup email add "$addr" "$pass"
      echo "Zalozono konto $addr."
    fi
  done
fi

cat <<INFO

Stos dev gotowy:
  IMAP (bez TLS)          localhost:${MARSHMAIL_DEV_IMAP_PORT:-1143}
  SMTP (przyjmowanie)     localhost:${MARSHMAIL_DEV_SMTP_PORT:-2525}
  Submission (bez TLS)    localhost:${MARSHMAIL_DEV_SUBMISSION_PORT:-1587}
  Postgres                localhost:${MARSHMAIL_DEV_PG_PORT:-5432}
  marshmail-server        http://localhost:${MARSHMAIL_DEV_SERVER_PORT:-8080}
  marshmail-web           http://localhost:${MARSHMAIL_DEV_WEB_PORT:-5173}
Konta: dev1@marshmail.test / devpass1, dev2@marshmail.test / devpass2, dev3@marshmail.test / devpass3
Seed poczty: scripts/seed-mail.sh
INFO
