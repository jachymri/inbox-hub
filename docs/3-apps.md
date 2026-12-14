# 3. Connect your apps

Each app has a bridge bot. In Element: **+** → **Start new chat** → enter the bot's address → start the chat → send `login`. The bot walks you through the rest. Replace `home.arpa` with your `MATRIX_DOMAIN`.

| App | Bot | How you log in |
|---|---|---|
| WhatsApp | `@whatsappbot:home.arpa` | `login qr`, then on your phone WhatsApp → **Settings → Linked devices → Link a device** and scan. Or `login phone` for an 8-character pairing code. |
| Signal | `@signalbot:home.arpa` | `login`, then Signal → **Settings → Linked devices → +** and scan. |
| Discord | `@discordbot:home.arpa` | `login-qr`, then scan in the Discord phone app. |
| Instagram | `@instagrambot:home.arpa` | `login`, then paste your browser cookies (below). |
| Messenger | `@facebookbot:home.arpa` | `login facebook`, then paste your browser cookies (below). |
| SMS/RCS | `@gmessagesbot:home.arpa` | `login google`, then paste cookies, then tap the matching emoji on your phone (below). |

**QR codes expire** every ~20 seconds, so have your phone ready. Scan from *inside* the app (Linked devices), not with the camera.

After logging in, your chats appear as rooms. That can take a few minutes. Replies you type in Element are sent through the app as you.

## Cookie logins (Instagram, Messenger, Google Messages)

These bridges log in as your browser does:

1. Open a **private window**, go to the login URL the bot shows (instagram.com, facebook.com, or messages.google.com/web/config) and log in.
2. Open DevTools (F12, or ⌥⌘I on a Mac) → **Network** tab → reload the page.
3. Right-click the first request to that site (for Google Messages, filter for `config`) → **Copy → Copy as cURL (bash)**.
4. Paste it into the bot chat and send.
5. **Close the private window without logging out.** Logging out invalidates the cookies.

That text is as good as your password: paste it only into the bot chat. Meta may email you about a new login; confirm it was you. Prefer cookies over the `messenger-lite` password logins, which Meta flags more often.

## SMS (Android)

The SMS bridge pairs with **Google Messages**, the same way messages.google.com does. Your phone needs:

- **Google Messages** as the default SMS app. On GrapheneOS: install *Sandboxed Google Play* from the Apps app, then Google Messages from the Play Store.
- Google Messages signed in to the same Google account you use for the cookie login.

SMS works reliably. RCS on GrapheneOS depends on your carrier; when it isn't active, messages go as SMS. GrapheneOS's built-in Messaging app can't be bridged, because it has no web pairing.

## Discord servers

Only DMs are bridged by default. To bridge a server, send `guilds` to the Discord bot and follow its instructions.

## Message history

History import is off by default. To turn it on, set this in each `bridges/<app>/config.yaml` (owned by the bridge's user, so edit with `sudo` or from inside the container) and restart the bridge:

```yaml
backfill:
    enabled: true
    max_initial_messages: 100
```

What you'll get:

| App | History |
|---|---|
| WhatsApp | What your phone sends at link time (~3 months). If you enabled backfill after linking, send `list-logins`, then `logout <id>`, then `login qr` to re-link. Your rooms are kept. |
| Instagram, Messenger | Recent messages per chat |
| Google Messages | Your 25 most recent conversations |
| Discord | New DMs only; for that, set `bridge.backfill.forward_limits.initial.dm` |
| Signal | None: Signal never shares history with linked devices |

Imported history only fills chats that are still empty: older messages can't be placed before newer ones. The digest ignores imported history (see [4. Digest](4-digest.md)).

## A chat or group is missing

Signal and some others create a room only when a new message arrives in that chat. Send something in the group from your phone, or wait for someone to write.

Next: [4. Inbox digest](4-digest.md)
