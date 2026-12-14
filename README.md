# inbox-hub

**All your chats and email in one place, on hardware you own.**

WhatsApp, Signal, Instagram, Facebook Messenger, Discord, SMS/RCS and email all show up as chats in one app ([Element](https://element.io)), served by a small private Matrix server on your own machine. You can reply to everything from there, including email: each email thread becomes a chat room, and what you type is sent as a proper email reply.

No AI is involved. Want an AI digest of your messages on top? Connect [inbox-hub-ai](https://github.com/jachymri/inbox-hub-ai) to it.

```
WhatsApp ─┐
Signal ───┤
Instagram ┤  mautrix      ┌──────────────┐        Element on desktop/phone
Messenger ┼─ bridges ───► │   tuwunel    │ ◄────► (one app for everything)
Discord ──┤               │ Matrix server│
SMS/RCS ──┘               │  (private)   │ ◄── mail-bridge ◄──► Gmail (IMAP/SMTP)
                          └──────────────┘
```

Everything runs in Docker containers, reachable only over your [Tailscale](https://tailscale.com) network: nothing is exposed to the internet. The whole stack uses well under 1 GB of RAM.

## Guides

| | |
|---|---|
| [1. Install](docs/1-install.md) | Prerequisites, configuration, starting the stack |
| [2. Element](docs/2-element.md) | Signing in on your computer and phone |
| [3. Connect your apps](docs/3-apps.md) | WhatsApp, Signal, Instagram, Messenger, Discord, SMS, history import |
| [4. Email as chat](docs/4-email.md) | Email threads as rooms, replying from Element |
| [5. Privacy & troubleshooting](docs/5-privacy-troubleshooting.md) | What goes where, common problems |

## Quick start

On any always-on Linux server with Docker, the compose plugin and Tailscale:

```bash
git clone https://github.com/jachymri/inbox-hub && cd inbox-hub
cp .env.example .env && chmod 600 .env
nano .env                                 # TAILSCALE_IP, COMPOSE_PROFILES, email settings

./tools/run ./scripts/setup.sh            # bridge configs, registrations, starts the Matrix server
MATRIX_PASSWORD='choose-one' ./tools/run ./scripts/create-user.sh
./tools/run ./scripts/register-appservices.sh
./tools/run ./scripts/create-bot.sh mailbot Email MAIL_BOT_TOKEN
docker compose up -d
```

Then follow guides 2–4. `./tools/run` runs the helper scripts in a small container, so you don't need `jq` or Python on the host.

## Honest limitations

- The chat bridges use unofficial APIs (except Discord's). Account bans are rare, but possible.
- Signal never shares message history with linked devices; only new messages arrive.
- Your messages are stored unencrypted on the server. Protect it like your phone.
- Nothing is sent to any AI or cloud service, apart from the chat apps themselves and your mail provider.
