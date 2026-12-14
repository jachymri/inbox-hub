# 2. Element: the app you read everything in

Any Matrix app works. [Element](https://element.io/download) is the most complete.

## Sign in on your computer

1. Install **Element Desktop**. Use the desktop app rather than app.element.io: the web version is HTTPS and browsers block it from talking to your plain-HTTP server.
2. Click **Sign in**, never *Create account* (that creates an account on matrix.org, not on your server).
3. Next to the homeserver (it says `matrix.org`), click **Edit** and enter `http://<server-tailscale-name>:6167`, e.g. `http://myserver.tailXXXX.ts.net:6167`.
4. Username: your `MATRIX_USERNAME` (e.g. `me`), and the password you chose in setup.

Settings → Account should now show `@me:home.arpa`. You'll see the **Inbox digest** room and the admin room. Leave the admin room alone.

## Sign in on your phone

Turn on Tailscale on the phone, then do the same in the **Element** app. Use classic Element: *Element X* may refuse plain `http://` servers.

Prefer HTTPS? On the server, `sudo tailscale serve --bg --https=8448 http://localhost:6167`, then use `https://<server>.<tailnet>.ts.net:8448` as the homeserver. This changes your Tailscale config, so understand it first.

## Things that look wrong but aren't

- **"End-to-end encryption isn't enabled"** in bridged rooms: expected. WhatsApp/Signal encryption runs between your contacts and the bridge on your server; the bridge to Element hop stays on your server and your encrypted Tailscale network. Matrix encryption stays off on purpose, because the digest can't read encrypted rooms.
- **"Link new device" / QR sign-in isn't supported**: that needs the Matrix Authentication Service, which this stack doesn't run. Sign in with username and password.

## Notifications

Element notifies like any chat app while it's running (desktop) or installed (phone). A good setup: mute noisy group chats and set **Inbox digest** to *All messages*.

Next: [3. Connect your apps](3-apps.md)
