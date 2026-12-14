# 6. Privacy & troubleshooting

## What goes where

| Data | Where it is |
|---|---|
| All bridged messages, email rooms | On your server, unencrypted: `data/` and `bridges/`. Back these up; never publish them. |
| Digest input | Sent to the Claude API at digest time: queued emails plus the chats allowed by `INCLUDE_CHATS_REGEX` / `IGNORE_CHATS_REGEX`. |
| Passwords, tokens, API key | `.env` (`chmod 600`) and `.matrix-password` if you created one. |

Nothing listens on the internet: ports are bound to your Tailscale IP and localhost only, and the Matrix server doesn't federate. Element connects over Tailscale.

The chat bridges act like another linked device of your accounts. Each app's own encryption ends at the bridge, on your server, just as it ends on your phone.

## Troubleshooting

**`all predefined address pools have been fully subnetted`**
Docker ran out of default networks. The stack pins `10.203.27.0/28`; change it in `docker-compose.yml` if it clashes.

**`register-appservices.sh` shows an error reply**
Paste the YAML by hand in Element's admin room: `!admin appservices register` followed by a ```` ```yaml ```` block containing `bridges/<app>/registration.yaml`.

**A bridge keeps restarting**
`docker compose logs mautrix-<app>`. Usually its registration isn't accepted yet; rerun `register-appservices.sh`.

**A bridge bot doesn't answer**
Check that you're signed in to your own server (Settings → Account shows `@you:home.arpa`, not `…:matrix.org`), and that the bot's container is up.

**WhatsApp QR "scanned" but nothing happens**
Scan from WhatsApp → Linked devices, not the camera app. Or use `login phone`.

**`Permission denied (publickey)` when you ssh to the server**
Your local username differs from the server's: use `ssh <user>@<server>`.

**`.env` won't load / `source` errors**
A value with spaces needs quotes. The Gmail app password must have no spaces.

**n8n says `$env` access is denied**
`N8N_BLOCK_ENV_ACCESS_IN_NODE=false` must be set (it is in `docker-compose.yml`).

**No digest arrives**
Only-noise digests aren't sent. Open n8n → the workflow → Executions, or run *Digest times* manually. Check `INCLUDE_CHATS_REGEX`: if set, only matching chats count.

**Email rooms don't appear**
`docker compose logs mail-bridge`. Mail from your own address and bulk mail are skipped by design.
