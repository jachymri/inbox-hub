# 1. Install

About 30 minutes. Commands run on the server unless noted.

## What you need

- **An always-on Linux server** (home server, mini PC, single-board computer or VPS) with 4 GB+ RAM
- **Docker with the compose plugin**, your user in the `docker` group
- **[Tailscale](https://tailscale.com)** on the server and on every device you'll read messages on. The stack only listens on the server's Tailscale address, so it's never exposed to your LAN or the internet.
- **A Claude API key** from [platform.claude.com](https://platform.claude.com) → API keys (for the digest)
- **Your email's app password.** Gmail: Google Account → Security → 2-Step Verification → App passwords. It's 16 letters; enter it without spaces.

You don't need `jq`, Python or anything else on the host: `./tools/run` builds a small helper container and runs the scripts in it.

## Configure

```bash
git clone https://github.com/jachymri/inbox-hub && cd inbox-hub
cp .env.example .env && chmod 600 .env
nano .env
```

Fill in at least:

| Setting | Value |
|---|---|
| `TAILSCALE_IP` | output of `tailscale ip -4` |
| `COMPOSE_PROFILES` | the apps you use, e.g. `whatsapp,signal,instagram,mail` |
| `MATRIX_DOMAIN`, `MATRIX_USERNAME` | keep `home.arpa` / `me`, or choose your own (the domain doesn't need to be real) |
| `IMAP_USER`, `IMAP_PASSWORD` | your email address and app password |
| `LLM_API_KEY` | your Claude API key |
| `TZ` | your time zone, e.g. `Europe/Berlin` |

Tokens marked "filled in by …" are written by the scripts below. Keep `.env` private: it holds every password and token.

> **Docker network error** ("all predefined address pools have been fully subnetted")? The stack uses its own subnet `10.203.27.0/28` for this reason. If that clashes with something on your machine, change it at the bottom of `docker-compose.yml`.

## Start

```bash
./tools/run ./scripts/setup.sh                 # bridge configs + registrations, starts the Matrix server
MATRIX_PASSWORD='choose-a-password' ./tools/run ./scripts/create-user.sh
./tools/run ./scripts/create-digest-room.sh    # @digestbot and the "Inbox digest" room
./tools/run ./scripts/register-appservices.sh  # tells the Matrix server about the bridges
./tools/run ./scripts/create-bot.sh mailbot Email MAIL_BOT_TOKEN   # for email-as-chat (optional)
docker compose up -d
```

Save the Matrix password in your password manager; you'll sign in to Element with it.

Check everything runs:

```bash
docker compose ps                      # all "Up", tuwunel "(healthy)"
docker compose logs -f mautrix-signal  # any single service
```

`register-appservices.sh` should end with a reply like `Appservices (6): discord, doublepuppet, …`.

## Adding a bridge later

Add its name to `COMPOSE_PROFILES` in `.env`, then:

```bash
./tools/run ./scripts/setup.sh                 # generates config for the new one only
./tools/run ./scripts/register-appservices.sh  # re-registering existing ones is harmless
docker compose up -d
```

## Updating

```bash
docker compose pull && docker compose up -d
```

Next: [2. Element](2-element.md)
