#!/usr/bin/env bash
# Step 2b (replaces Telegram delivery): create @digestbot, a private "Inbox digest" room with you in it,
# and save DIGEST_BOT_TOKEN / DIGEST_ROOM_ID to .env. A separate bot account means your phone notifies you.
# Run after create-user.sh. Safe to re-run: does nothing if DIGEST_ROOM_ID is already set.
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; source .env; set +a
HS=http://localhost:6167
BOT=digestbot   # ends in "bot" so the workflow never queues its own digests

[ -n "${MATRIX_ACCESS_TOKEN:-}" ] || { echo "MATRIX_ACCESS_TOKEN is empty — run create-user.sh first"; exit 1; }
[ -z "${DIGEST_ROOM_ID:-}" ] || { echo "DIGEST_ROOM_ID already set, nothing to do"; exit 0; }

set_env() { if grep -q "^$1=" .env; then sed -i "s|^$1=.*|$1=$2|" .env; else echo "$1=$2" >> .env; fi; }

if [ -z "${DIGEST_BOT_TOKEN:-}" ]; then
  PW=$(openssl rand -hex 24)   # never needed again; the token is what n8n uses
  SESSION=$(curl -s -X POST "$HS/_matrix/client/v3/register" -H 'Content-Type: application/json' \
    -d "$(jq -n --arg u "$BOT" --arg p "$PW" '{username:$u,password:$p}')" | jq -r '.session // empty')
  [ -n "$SESSION" ] || { echo "Could not start registration for @$BOT (already exists?)"; exit 1; }
  RESP=$(curl -s -X POST "$HS/_matrix/client/v3/register" -H 'Content-Type: application/json' \
    -d "$(jq -n --arg u "$BOT" --arg p "$PW" --arg s "$SESSION" --arg t "$MATRIX_REGISTRATION_TOKEN" \
          '{username:$u,password:$p,initial_device_display_name:"n8n digest sender",
            auth:{type:"m.login.registration_token",token:$t,session:$s}}')")
  DIGEST_BOT_TOKEN=$(echo "$RESP" | jq -r '.access_token // empty')
  [ -n "$DIGEST_BOT_TOKEN" ] || { echo "Bot registration failed: $(echo "$RESP" | jq -c '{errcode,error}')"; exit 1; }
  set_env DIGEST_BOT_TOKEN "$DIGEST_BOT_TOKEN"
  echo "Created @$BOT:${MATRIX_DOMAIN}"
  curl -s -X PUT -H "Authorization: Bearer $DIGEST_BOT_TOKEN" -H 'Content-Type: application/json' \
    -d '{"displayname":"Inbox digest"}' \
    "$HS/_matrix/client/v3/profile/$(printf '%s' "@$BOT:${MATRIX_DOMAIN}" | jq -sRr @uri)/displayname" >/dev/null
fi

ROOM=$(curl -s -X POST -H "Authorization: Bearer $DIGEST_BOT_TOKEN" -H 'Content-Type: application/json' \
  -d "$(jq -n --arg me "$MATRIX_USER_ID" '{name:"Inbox digest",preset:"private_chat",is_direct:true,invite:[$me]}')" \
  "$HS/_matrix/client/v3/createRoom" | jq -r '.room_id // empty')
[ -n "$ROOM" ] || { echo "Could not create the digest room"; exit 1; }
ROOM_ENC=$(printf '%s' "$ROOM" | jq -sRr @uri)

# Accept the invite as you, so nothing needs clicking in Element.
curl -s -X POST -H "Authorization: Bearer $MATRIX_ACCESS_TOKEN" -H 'Content-Type: application/json' -d '{}' \
  "$HS/_matrix/client/v3/rooms/$ROOM_ENC/join" | jq -e '.room_id' >/dev/null \
  || { echo "Room created but joining it as $MATRIX_USER_ID failed; accept the invite in Element"; }

set_env DIGEST_ROOM_ID "$ROOM"
echo "Digest room ready: $ROOM"
echo "Next: ./tools/run ./scripts/register-appservices.sh"
