#!/usr/bin/env bash
# Step 3: register the bridges with tuwunel by posting "!admin appservices register" in the admin room.
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; source .env; set +a
HS=http://localhost:6167
AUTH="Authorization: Bearer $MATRIX_ACCESS_TOKEN"
[ -n "${MATRIX_ACCESS_TOKEN:-}" ] || { echo "MATRIX_ACCESS_TOKEN is empty — run create-user.sh first"; exit 1; }

ALIAS=$(printf '%s' "#admins:${MATRIX_DOMAIN}" | jq -sRr @uri)
ROOM=$(curl -s -X POST -H "$AUTH" -H 'Content-Type: application/json' -d '{}' \
  "$HS/_matrix/client/v3/join/$ALIAS" | jq -r '.room_id // empty')
[ -n "$ROOM" ] || { echo "Could not join the admin room #admins:${MATRIX_DOMAIN} (is this the first/admin account?)"; exit 1; }
ROOM_ENC=$(printf '%s' "$ROOM" | jq -sRr @uri)

send() { # send <body>
  local txn="reg$(date +%s%N)"
  curl -s -X PUT -H "$AUTH" -H 'Content-Type: application/json' \
    -d "$(jq -n --arg b "$1" '{msgtype:"m.text",body:$b}')" \
    "$HS/_matrix/client/v3/rooms/$ROOM_ENC/send/m.room.message/$txn" | jq -r '.event_id // .error'
}

files=(bridges/doublepuppet.yaml)
IFS=',' read -ra PROFILES <<< "${COMPOSE_PROFILES:-}"
for name in "${PROFILES[@]}"; do name=$(echo "$name" | xargs); [ "$name" = mail ] || files+=("bridges/$name/registration.yaml"); done

for f in "${files[@]}"; do
  [ -f "$f" ] || { echo "missing $f — run setup.sh"; exit 1; }
  echo "registering $f"
  send "$(printf '!admin appservices register\n```yaml\n%s\n```' "$(cat "$f")")" >/dev/null
  sleep 1
done

sleep 2
echo "Server replies (last few admin-room messages):"
curl -s -H "$AUTH" "$HS/_matrix/client/v3/rooms/$ROOM_ENC/messages?dir=b&limit=8" \
  | jq -r '.chunk[] | select(.type=="m.room.message") | "- " + (.content.body | split("\n")[0])'
echo
echo "Next: docker compose up -d   (starts the bridges and n8n)"
