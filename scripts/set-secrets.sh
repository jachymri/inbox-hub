#!/usr/bin/env bash
# Read KEY=VALUE lines on stdin and write them into .env (only the allowed keys).
# Used from another machine:  printf 'IMAP_USER=%s\n...' ... | ssh <user>@<server> .../scripts/set-secrets.sh
# Never prints values.
set -euo pipefail
cd "$(dirname "$0")/.."
ALLOWED=" IMAP_USER IMAP_PASSWORD LLM_API_KEY N8N_API_KEY "
umask 077
cp -p .env .env.bak-secrets
while IFS= read -r line || [ -n "$line" ]; do
  key=${line%%=*}; val=${line#*=}
  [[ "$ALLOWED" == *" $key "* ]] || { echo "skipped unknown key: $key"; continue; }
  [ "$key" = IMAP_PASSWORD ] && val=${val// /}          # Gmail shows app passwords with spaces
  [ -n "$val" ] || { echo "$key: empty, left unchanged"; continue; }
  [[ "$val" =~ ^[A-Za-z0-9@._+:/=-]+$ ]] || { echo "$key: has unexpected characters, left unchanged"; continue; }
  if grep -q "^$key=" .env; then
    awk -v k="$key" -v v="$val" 'BEGIN{FS=OFS="="} $1==k{print k "=" v; next} {print}' .env > .env.tmp
  else
    { cat .env; echo "$key=$val"; } > .env.tmp
  fi
  chmod 600 .env.tmp && mv .env.tmp .env
  echo "$key: saved"
done
rm -f .env.bak-secrets
