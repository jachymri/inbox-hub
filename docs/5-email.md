# 5. Email as chat

With the `mail` profile, every email thread becomes a room in Element, named `✉ <subject>`. Type a reply in the room and it's sent right away as an email reply in the same thread; the bot reacts with ✅ once it's sent.

## Turn it on

1. Make sure `IMAP_USER` / `IMAP_PASSWORD` are in `.env` (the same app password works for sending), and `mail` is in `COMPOSE_PROFILES`.
2. Create the bot and start it:

   ```bash
   ./tools/run ./scripts/create-bot.sh mailbot Email MAIL_BOT_TOKEN
   docker compose up -d mail-bridge
   docker compose logs mail-bridge     # "running as @mailbot:…"
   ```

Only mail that arrives after the first start is shown. Not Gmail? Set `IMAP_HOST`/`IMAP_PORT` and `SMTP_HOST`/`SMTP_PORT` (implicit TLS, usually 465) in `.env`.

## How it behaves

- **Rooms:** one per thread. Replies in the same email thread (by `References` header) land in the same room, so it reads like a chat. Quoted previous messages are stripped.
- **Skipped:** newsletters and automated mail (mailing-list headers, `noreply@` senders), and mail you sent yourself. They stay in your inbox and still go into the digest.
- **Your inbox is untouched:** the bridge reads in read-only mode, so nothing is marked as read or moved.
- **Replying:** goes to the sender (or their `Reply-To`) only, not to everyone in CC. The reply appears in Gmail's Sent folder.
- **Speed:** new mail shows up within ~1 minute; replies are sent immediately.
- **Text only:** HTML mail is shown as plain text. Attachments are listed by name; open the email to see them. Images or files you send in a room are not emailed.

## Test it

Send yourself an email **from another address** (mail from your own address is skipped). Within a minute a `✉ <subject>` room appears. Reply there and check that the email arrives as a reply.

## Limitations

The bulk-mail filter uses email headers only, so occasionally real mail from an automated system may be skipped, or a promo may get a room. Mute or leave rooms you don't want.

Next: [6. Privacy & troubleshooting](6-privacy-troubleshooting.md)
