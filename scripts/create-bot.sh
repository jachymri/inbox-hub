#!/usr/bin/env bash
# Register a bot account on the homeserver and save its access token to .env. Safe to re-run.
# Usage: ./scripts/create-bot.sh <localpart ending in "bot"> "<display name>" <ENV_KEY>
set -euo pipefail
cd "$(dirname "$0")/.."
BOT=$1 NAME=$2 KEY=$3
set -a; source .env; set +a
HS=http://localhost:6167
[ -z "${!KEY:-}" ] || { echo "$KEY already set, skipping @$BOT"; exit 0; }
PW=$(openssl rand -hex 24)   # never needed again; the bot uses its token
SESSION=$(curl -s -X POST "$HS/_matrix/client/v3/register" -H 'Content-Type: application/json' \
  -d "$(jq -n --arg u "$BOT" --arg p "$PW" '{username:$u,password:$p}')" | jq -r '.session // empty')
[ -n "$SESSION" ] || { echo "Could not start registration for @$BOT (already exists?)"; exit 1; }
RESP=$(curl -s -X POST "$HS/_matrix/client/v3/register" -H 'Content-Type: application/json' \
  -d "$(jq -n --arg u "$BOT" --arg p "$PW" --arg s "$SESSION" --arg t "$MATRIX_REGISTRATION_TOKEN" \
        '{username:$u,password:$p,initial_device_display_name:$u,auth:{type:"m.login.registration_token",token:$t,session:$s}}')")
TOKEN=$(echo "$RESP" | jq -r '.access_token // empty')
[ -n "$TOKEN" ] || { echo "Registration failed: $(echo "$RESP" | jq -c '{errcode,error}')"; exit 1; }
if grep -q "^$KEY=" .env; then sed -i "s|^$KEY=.*|$KEY=$TOKEN|" .env; else echo "$KEY=$TOKEN" >> .env; fi
chmod 600 .env
curl -s -X PUT -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d "$(jq -n --arg n "$NAME" '{displayname:$n}')" \
  "$HS/_matrix/client/v3/profile/$(printf '%s' "@$BOT:$MATRIX_DOMAIN" | jq -sRr @uri)/displayname" >/dev/null
echo "Created @$BOT:$MATRIX_DOMAIN ($KEY saved to .env)"
