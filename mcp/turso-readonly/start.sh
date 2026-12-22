#!/bin/sh
# Installe les dépendances au premier lancement. stdout est réservé au protocole MCP.
set -e
cd "$(dirname "$0")"
[ -f node_modules/.package-lock.json ] || npm ci --omit=dev --no-audit --no-fund >&2
# Fait passer fetch par HTTPS_PROXY quand il est défini (sessions cloud).
export NODE_USE_ENV_PROXY=1
exec node server.js
