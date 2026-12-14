# inbox-hub

**All your chats and email in one place, on hardware you own.**

WhatsApp, Signal, Instagram, Facebook Messenger, Discord, SMS/RCS and email all show up as chats in one app ([Element](https://element.io)), served by a small private Matrix server on your own machine. You can reply to everything from there. On top of that:

- **Inbox digest:** four times a day an AI (Claude) reads what came in and sends you a short list of what needs you, with links back to the original messages, and keeps notes between digests so long threads aren't repeated.
- **Email as chat:** each email thread becomes a chat room. Type a reply and it's sent as a proper email reply.

```
WhatsApp ─┐
Signal ───┤
Instagram ┤  mautrix      ┌──────────────┐        Element on desktop/phone
Messenger ┼─ bridges ───► │   tuwunel    │ ◄────► (one app for everything)
Discord ──┤               │ Matrix server│
SMS/RCS ──┘               │  (private)   │ ◄── mail-bridge ◄──► Gmail (IMAP/SMTP)
                          └──────┬───────┘
                                 │
                                 ▼
                          n8n: queue ─► Claude triage ─► "Inbox digest" room
                               ▲
                     Email ────┘
```

Everything runs in Docker containers, reachable only over your [Tailscale](https://tailscale.com) network: nothing is exposed to the internet. The whole stack uses about 1 GB of RAM.

## Guides

| | |
|---|---|
| [1. Install](docs/1-install.md) | Prerequisites, configuration, starting the stack |
| [2. Element](docs/2-element.md) | Signing in on your computer and phone |
| [3. Connect your apps](docs/3-apps.md) | WhatsApp, Signal, Instagram, Messenger, Discord, SMS, history import |
| [4. Inbox digest](docs/4-digest.md) | n8n setup, how triage and memory work, choosing which chats the AI may read |
| [5. Email as chat](docs/5-email.md) | Email threads as rooms, replying from Element |
| [6. Privacy & troubleshooting](docs/6-privacy-troubleshooting.md) | What goes where, common problems |

## Quick start

On any always-on Linux server with Docker, the compose plugin and Tailscale:

```bash
git clone https://github.com/jachymri/inbox-hub && cd inbox-hub
cp .env.example .env && chmod 600 .env
nano .env                                 # TAILSCALE_IP, COMPOSE_PROFILES, mail + Claude API key

./tools/run ./scripts/setup.sh            # bridge configs, registrations, starts the Matrix server
MATRIX_PASSWORD='choose-one' ./tools/run ./scripts/create-user.sh
./tools/run ./scripts/create-digest-room.sh
./tools/run ./scripts/register-appservices.sh
./tools/run ./scripts/create-bot.sh mailbot Email MAIL_BOT_TOKEN
docker compose up -d
```

Then follow guides 2–4. `./tools/run` runs the helper scripts in a small container, so you don't need `jq` or Python on the host.

## Honest limitations

- The chat bridges use unofficial APIs (except Discord's). Account bans are rare, but possible.
- Signal never shares message history with linked devices; only new messages arrive.
- Your messages are stored unencrypted on the server. Protect it like your phone.
- Anything the digest reads is sent to the Claude API. See [privacy](docs/6-privacy-troubleshooting.md) for how to limit that.
