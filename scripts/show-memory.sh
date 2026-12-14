#!/usr/bin/env bash
# Print the digest's memory file (Markdown), kept in the n8n workflow's static data.
# Usage on the server:  ./scripts/show-memory.sh        (save it: ./scripts/show-memory.sh > memory.md)
set -euo pipefail
cd "$(dirname "$0")/.."
WF_ID=${WF_ID:-$(docker compose exec -T n8n n8n list:workflow 2>/dev/null | grep "|Inbox digest$" | cut -d"|" -f1 | head -1)}
[ -n "$WF_ID" ] || { echo "No workflow named \"Inbox digest\" in n8n"; exit 1; }
docker compose exec -T n8n sh -c "n8n export:workflow --id=$WF_ID --output=/tmp/mem.json >/dev/null 2>&1 && cat /tmp/mem.json && rm -f /tmp/mem.json" \
  | docker compose exec -T n8n node -e '
let d="";process.stdin.on("data",c=>d+=c).on("end",()=>{
  let w=JSON.parse(d); if(Array.isArray(w)) w=w[0];
  const g=(w.staticData||{}).global||{};
  console.log(g.memory ? `<!-- updated ${g.memoryUpdated||"?"} -->\n${g.memory}` : "(memory is empty: it fills in after the next digest)");
});'
