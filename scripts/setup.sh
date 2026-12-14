#!/usr/bin/env bash
# Step 1: generate secrets, bridge configs and appservice registrations, then start the homeserver.
# Safe to re-run: existing configs/registrations are kept.
set -euo pipefail
cd "$(dirname "$0")/.."

[ -f .env ] || { echo "No .env — run: cp .env.example .env  and fill it in"; exit 1; }
command -v docker >/dev/null || { echo "Docker is not installed"; exit 1; }
python3 -c "import yaml" 2>/dev/null || { echo "Need PyYAML: sudo apt install -y python3-yaml"; exit 1; }

set_env() { # set_env KEY VALUE  (writes into .env)
  if grep -q "^$1=" .env; then sed -i "s|^$1=.*|$1=$2|" .env; else echo "$1=$2" >> .env; fi
}

set -a; source .env; set +a

if [ -z "${MATRIX_REGISTRATION_TOKEN:-}" ]; then
  MATRIX_REGISTRATION_TOKEN=$(openssl rand -hex 24); set_env MATRIX_REGISTRATION_TOKEN "$MATRIX_REGISTRATION_TOKEN"
fi

mkdir -p data/tuwunel data/n8n bridges
# n8n runs as uid 1000 inside its container
[ "$(stat -c %u data/n8n)" = "1000" ] || sudo chown 1000:1000 data/n8n || true

# ---- double-puppet appservice (lets bridges post your own messages as you) ----
if [ ! -f bridges/doublepuppet.yaml ]; then
  cat > bridges/doublepuppet.yaml <<EOF
id: doublepuppet
url:
as_token: $(openssl rand -hex 32)
hs_token: $(openssl rand -hex 32)
sender_localpart: $(openssl rand -hex 8)
rate_limited: false
namespaces:
  users:
  - regex: '@.*:${MATRIX_DOMAIN//./\\.}'
    exclusive: false
EOF
fi
export DOUBLE_PUPPET_TOKEN=$(grep '^as_token:' bridges/doublepuppet.yaml | awk '{print $2}')

# ---- bridges ----
declare -A IMAGE=( [whatsapp]=dock.mau.dev/mautrix/whatsapp:latest
                   [telegram]=dock.mau.dev/mautrix/telegram:latest
                   [instagram]=dock.mau.dev/mautrix/meta:ig-latest
                   [facebook]=dock.mau.dev/mautrix/meta:latest
                   [signal]=dock.mau.dev/mautrix/signal:latest
                   [discord]=dock.mau.dev/mautrix/discord:latest
                   [gmessages]=dock.mau.dev/mautrix/gmessages:latest )
declare -A PORT=( [whatsapp]=29318 [telegram]=29317 [instagram]=29319 [facebook]=29320 [signal]=29328 [discord]=29334 [gmessages]=29336 )

IFS=',' read -ra PROFILES <<< "${COMPOSE_PROFILES:-}"
for name in "${PROFILES[@]}"; do
  name=$(echo "$name" | xargs)
  [ "$name" = mail ] && continue   # not a bridge: the email <-> chat service
  [ -n "${IMAGE[$name]:-}" ] || { echo "Unknown bridge '$name' in COMPOSE_PROFILES"; exit 1; }
  dir="bridges/$name"; img="${IMAGE[$name]}"
  mkdir -p "$dir"
  echo "== $name"
  docker pull -q "$img" >/dev/null

  own() { docker run --rm -v "$PWD/$dir:/data" --entrypoint chown "$img" -R "$(id -u):$(id -g)" /data; }

  if [ ! -f "$dir/config.yaml" ]; then
    echo "  generating default config"
    docker run --rm -v "$PWD/$dir:/data" "$img" >/dev/null 2>&1 || true
    [ -f "$dir/config.yaml" ] || { echo "  config.yaml was not generated — check: docker run --rm -v \$PWD/$dir:/data $img"; exit 1; }
    own
    python3 scripts/configure_bridge.py "$dir/config.yaml" "$name" "${PORT[$name]}"
  else
    echo "  config.yaml exists, keeping it"
  fi

  if [ ! -f "$dir/registration.yaml" ]; then
    echo "  generating appservice registration"
    docker run --rm -v "$PWD/$dir:/data" "$img" >/dev/null 2>&1 || true
    own
    [ -f "$dir/registration.yaml" ] || { echo "  registration.yaml was not generated"; exit 1; }
  fi
done

echo "== starting homeserver"
docker compose up -d tuwunel
for i in $(seq 1 30); do
  curl -fs http://localhost:6167/_matrix/client/versions >/dev/null && break; sleep 2
done
curl -fs http://localhost:6167/_matrix/client/versions >/dev/null || { echo "tuwunel did not come up: docker compose logs tuwunel"; exit 1; }

echo
echo "Done. Next: ./scripts/create-user.sh"
