#!/usr/bin/env bash
# Step 2: create your Matrix account (first account = server admin) and save its access token to .env.
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; source .env; set +a
HS=http://localhost:6167

if [ -n "${MATRIX_PASSWORD:-}" ]; then
  PW=$MATRIX_PASSWORD   # non-interactive use
else
  read -rsp "Choose a password for @${MATRIX_USERNAME}:${MATRIX_DOMAIN}: " PW; echo
  read -rsp "Repeat it: " PW2; echo
  [ "$PW" = "$PW2" ] || { echo "Passwords differ"; exit 1; }
fi

# Registration is a two-step flow: first call returns a session, second completes it with the token.
SESSION=$(curl -s -X POST "$HS/_matrix/client/v3/register" -H 'Content-Type: application/json' \
  -d "$(jq -n --arg u "$MATRIX_USERNAME" --arg p "$PW" '{username:$u,password:$p}')" | jq -r '.session // empty')
[ -n "$SESSION" ] || { echo "Could not start registration (is the username taken?)"; exit 1; }

RESP=$(curl -s -X POST "$HS/_matrix/client/v3/register" -H 'Content-Type: application/json' \
  -d "$(jq -n --arg u "$MATRIX_USERNAME" --arg p "$PW" --arg s "$SESSION" --arg t "$MATRIX_REGISTRATION_TOKEN" \
        '{username:$u,password:$p,initial_device_display_name:"n8n inbox digest",
          auth:{type:"m.login.registration_token",token:$t,session:$s}}')")
TOKEN=$(echo "$RESP" | jq -r '.access_token // empty')
USER_ID=$(echo "$RESP" | jq -r '.user_id // empty')
[ -n "$TOKEN" ] || { echo "Registration failed: $(echo "$RESP" | jq -c .)"; exit 1; }

sed -i "s|^MATRIX_ACCESS_TOKEN=.*|MATRIX_ACCESS_TOKEN=$TOKEN|" .env
sed -i "s|^MATRIX_USER_ID=.*|MATRIX_USER_ID=$USER_ID|" .env
echo "Created $USER_ID and saved its access token to .env"
echo "Next: ./scripts/register-appservices.sh"
