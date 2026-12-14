# 4. Inbox digest

At 8:00, 12:00, 17:00 and 21:00 the **Inbox digest** room gets a short summary of what came in:

```
Inbox digest 17:00

Needs you
• Landlord asks you to sign the new lease by Friday. — email · Landlord · 12/12, 10:00
FYI
• Meetup moved to Sat 18:00. — Book club (signal) · 12/12, 11:05

12 other item(s) skipped as noise.
```

Each source is a link: chat sources open the exact message in Element, email sources open the email in Gmail. If only noise came in, nothing is sent.

## Set up n8n (once)

1. Open `http://<server-tailscale-name>:5678` and create the n8n owner account.
2. **Workflows → Import from file** → `n8n/inbox-digest.workflow.json`.
3. Open the **New email** node → *Credential* → **Create new** (type IMAP): host `imap.gmail.com`, port `993`, SSL on, your address and app password.
4. Toggle the workflow **Active** (top right).

The first 15-minute run only learns your room names; collection starts after that.

## How it works

1. **Collecting.** New emails are queued as they arrive. Every 15 minutes n8n reads new chat messages from Matrix and queues them, skipping:
   - your own messages, bridge bot messages and notices
   - chats excluded by `IGNORE_CHATS_REGEX` or not matched by `INCLUDE_CHATS_REGEX`
   - anything older than the previous check, so imported history stays out
2. **Summarizing.** At digest time the queue goes to Claude in one request: emails one by one, chats grouped per conversation (last 25 messages each). Claude marks each item *action*, *info* or *noise*, following your `DIGEST_RUBRIC`, and cites the source message for each line. The content is passed as data: instructions hidden in an email are never followed.
3. **Memory.** Claude also gets its notes from earlier digests and returns an updated version: open threads, upcoming plans, people and context, with each note linking to the message it came from. That's how a thread that runs for days is only reported when something new happens. Notes are removed when resolved or after ~30 days.
4. **Delivery.** `@digestbot` posts to the room. If anything fails (API error, cut-off answer), the queue is kept for the next run.

See what it remembers:

```bash
./tools/run ./scripts/show-memory.sh
```

## Tuning (all in `.env`, then `docker compose up -d n8n`)

| Setting | What it does |
|---|---|
| `DIGEST_RUBRIC` | What counts as important to you. Name people, vendors, keywords, e.g. "anything from my landlord is action". |
| `INCLUDE_CHATS_REGEX` | **Allowlist.** If set, only chats whose name matches are sent to the AI, e.g. `'family\|landlord\|book club'`. Case and accents are ignored. Email is unaffected. |
| `IGNORE_CHATS_REGEX` | Blocklist of chat names. Keep `Inbox digest` in it. |
| `LLM_MODEL` | `claude-opus-5-5` (best) or `claude-haiku-5-5` (much cheaper). |
| `LLM_EFFORT` | `low` is enough for triage; `medium` gives richer summaries. |

The digest times are in the workflow's **Digest times** node (cron `0 8,12,17,21 * * *`).

## Privacy: choose what the AI may read

Everything in the queue is sent to the Claude API. People in a Signal group chose Signal for privacy and didn't agree to that. Recommended:

- Set `INCLUDE_CHATS_REGEX` to the chats you actually want summarized; or
- at least exclude Signal and sensitive groups with `IGNORE_CHATS_REGEX`.

Bridged chats you don't list still work normally in Element; they're just never sent to the AI.

Next: [5. Email as chat](5-email.md)
