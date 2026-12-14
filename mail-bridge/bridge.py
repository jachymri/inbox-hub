"""Email <-> Matrix bridge: every email thread becomes a chat room, your replies are sent as email.

Incoming: polls IMAP (read-only, nothing is marked read) and posts each new email into a room per
thread, created on first contact. Newsletters and automated mail are skipped.
Outgoing: as soon as you send a text message in one of those rooms, it is sent by SMTP as a reply
in the same email thread, and the bot reacts with a check mark.
Run `python bridge.py --selftest` to test the parsing helpers offline.
"""
import email
import email.policy
import email.utils
import html
import imaplib
import json
import os
import re
import smtplib
import sys
import time
import uuid
from email.message import EmailMessage
from pathlib import Path
from urllib.parse import quote

STATE = Path(os.environ.get("STATE_DIR", "/data")) / "state.json"
POLL = int(os.environ.get("MAIL_POLL_SECONDS", "60"))


# ---------- pure helpers (covered by --selftest) ----------

def thread_key(msg):
    """Root Message-ID of the thread: first References entry, else In-Reply-To, else its own id."""
    refs = re.findall(r"<[^>]+>", str(msg.get("References", "")))
    if refs:
        return refs[0]
    irt = re.findall(r"<[^>]+>", str(msg.get("In-Reply-To", "")))
    return irt[0] if irt else str(msg.get("Message-ID", "")).strip() or f"<{uuid.uuid4()}@local>"


def is_bulk(msg):
    # shortcut: header heuristics only; upgrade to an AI/allowlist filter if real mail gets skipped
    if msg.get("List-Id") or msg.get("List-Unsubscribe"):
        return True
    if str(msg.get("Precedence", "")).lower() in ("bulk", "list", "junk"):
        return True
    if str(msg.get("Auto-Submitted", "no")).lower() != "no":
        return True
    addr = email.utils.parseaddr(str(msg.get("From", "")))[1].lower()
    return bool(re.match(r"(no-?reply|do-?not-?reply|mailer-daemon|notifications?)@", addr))


def clean_body(text):
    """Drop the quoted previous messages so the room reads like a chat."""
    out = []
    for line in text.replace("\r\n", "\n").split("\n"):
        # shortcut: English/Czech reply headers only; add patterns for other mail clients as needed
        if re.match(r"^\s*(On|Dne)\s.{0,200}(wrote|napsal\(a\)|napsal|napsala):\s*$", line):
            break
        if re.match(r"^-{2,}\s*(Original Message|Původní zpráva)", line, re.I):
            break
        if line.startswith(">"):
            continue
        out.append(line)
    return re.sub(r"\n{3,}", "\n\n", "\n".join(out)).strip()


def body_text(msg):
    part = msg.get_body(preferencelist=("plain", "html"))
    if part is None:
        return ""
    text = part.get_content()
    if part.get_content_type() == "text/html":
        text = re.sub(r"(?is)<(style|script).*?</\1>", " ", text)
        text = re.sub(r"(?i)<br\s*/?>|</p>|</div>", "\n", text)
        text = html.unescape(re.sub(r"<[^>]+>", " ", text))
        text = re.sub(r"[ \t]+", " ", text)
    return clean_body(text)


def reply_subject(subject):
    return subject if re.match(r"^\s*(re|odp|aw)\s*:", subject, re.I) else f"Re: {subject}"


def selftest():
    m = email.message_from_string(
        "From: Petr <petr@example.com>\nSubject: Sraz\nMessage-ID: <b@x>\nIn-Reply-To: <a@x>\n"
        "References: <root@x> <a@x>\nContent-Type: text/plain\n\nJasne, v 18:00.\n\nDne po 1. 1. Jan napsal(a):\n> stary text\n",
        policy=email.policy.default)
    assert thread_key(m) == "<root@x>"
    assert body_text(m) == "Jasne, v 18:00."
    assert not is_bulk(m)
    assert is_bulk(email.message_from_string("From: x@y\nList-Id: <n.y>\n\nhi", policy=email.policy.default))
    assert is_bulk(email.message_from_string("From: noreply@shop.cz\n\nhi", policy=email.policy.default))
    first = email.message_from_string("From: a@b\nMessage-ID: <only@x>\n\nhi", policy=email.policy.default)
    assert thread_key(first) == "<only@x>"
    h = email.message_from_string("Content-Type: text/html\n\n<p>Hi&amp;bye</p><style>x{}</style>", policy=email.policy.default)
    assert body_text(h) == "Hi&bye"
    assert reply_subject("Re: Sraz") == "Re: Sraz" and reply_subject("Sraz") == "Re: Sraz"
    print("selftest ok")


# ---------- service ----------

def main():
    import httpx

    owner = os.environ["MATRIX_USER_ID"]
    me_addr = os.environ["IMAP_USER"]
    mx = httpx.Client(base_url=os.environ["MATRIX_HOMESERVER_URL"].rstrip("/"),
                      headers={"Authorization": f"Bearer {os.environ['MAIL_BOT_TOKEN']}"}, timeout=60)
    owner_auth = {"Authorization": f"Bearer {os.environ['MATRIX_ACCESS_TOKEN']}"}
    me = mx.get("/_matrix/client/v3/account/whoami").raise_for_status().json()["user_id"]
    st = json.loads(STATE.read_text()) if STATE.exists() else {"threads": {}, "rooms": {}}

    def save():
        STATE.write_text(json.dumps(st))

    def room(rid):
        return f"/_matrix/client/v3/rooms/{quote(rid)}"

    def post(rid, text, notice=False):
        mx.put(f"{room(rid)}/send/m.room.message/{uuid.uuid4().hex}",
               json={"msgtype": "m.notice" if notice else "m.text", "body": text}).raise_for_status()

    def imap():
        c = imaplib.IMAP4_SSL(os.environ.get("IMAP_HOST", "imap.gmail.com"), int(os.environ.get("IMAP_PORT", "993")))
        c.login(me_addr, os.environ["IMAP_PASSWORD"])
        c.select("INBOX", readonly=True)  # read-only: nothing gets marked as read
        return c

    def room_for(msg, sender, subject):
        key = thread_key(msg)
        rid = st["threads"].get(key)
        if not rid:
            name = email.utils.parseaddr(sender)[0] or email.utils.parseaddr(sender)[1]
            rid = mx.post("/_matrix/client/v3/createRoom", json={
                "preset": "private_chat", "name": f"✉ {subject[:60]}", "topic": f"Email thread with {sender}",
                "invite": [owner]}).raise_for_status().json()["room_id"]
            httpx.post(f"{mx.base_url}{room(rid)}/join", headers=owner_auth, json={}, timeout=30)
            st["threads"][key] = rid
            st["rooms"][rid] = {"subject": subject, "to": "", "msgid": "", "refs": []}
            print(f"new thread room for {name!r}")
        return rid

    def fetch_new():
        c = imap()
        try:
            if "uid" not in st:  # first start: only mail that arrives from now on
                st["uid"] = int(re.search(rb"UIDNEXT (\d+)", c.status("INBOX", "(UIDNEXT)")[1][0]).group(1)) - 1
                save()
                return
            _, data = c.uid("search", None, f"UID {st['uid'] + 1}:*")
            for uid in sorted(int(u) for u in data[0].split() if int(u) > st["uid"]):
                _, parts = c.uid("fetch", str(uid), "(BODY.PEEK[])")
                raw = next(p[1] for p in parts if isinstance(p, tuple))
                msg = email.message_from_bytes(raw, policy=email.policy.default)
                st["uid"] = uid
                sender = str(msg.get("From", ""))
                if is_bulk(msg) or email.utils.parseaddr(sender)[1].lower() == me_addr.lower():
                    save()
                    continue
                subject = str(msg.get("Subject", "(no subject)"))
                rid = room_for(msg, sender, subject)
                info = st["rooms"][rid]
                info["to"] = str(msg.get("Reply-To") or sender)
                info["msgid"] = str(msg.get("Message-ID", "")).strip()
                info["refs"] = (re.findall(r"<[^>]+>", str(msg.get("References", ""))) + [info["msgid"]])[-20:]
                files = [p.get_filename() for p in msg.iter_attachments() if p.get_filename()]
                text = body_text(msg) or "(no text)"
                if files:
                    text += "\n\n📎 " + ", ".join(files) + " (open the email to see attachments)"
                name = email.utils.parseaddr(sender)[0] or email.utils.parseaddr(sender)[1]
                post(rid, f"{name}:\n{text[:20000]}")
                save()
        finally:
            c.logout()

    def send_reply(rid, ev):
        info = st["rooms"][rid]
        m = EmailMessage()
        m["From"] = me_addr
        m["To"] = info["to"]
        m["Subject"] = reply_subject(info["subject"])
        m["Message-ID"] = email.utils.make_msgid(domain=me_addr.split("@")[-1])
        if info["msgid"]:
            m["In-Reply-To"] = info["msgid"]
            m["References"] = " ".join(info["refs"])
        m.set_content(ev["content"]["body"])
        with smtplib.SMTP_SSL(os.environ.get("SMTP_HOST", "smtp.gmail.com"), int(os.environ.get("SMTP_PORT", "465"))) as s:
            s.login(me_addr, os.environ["IMAP_PASSWORD"])
            s.send_message(m)
        info["msgid"] = m["Message-ID"]
        info["refs"] = (info["refs"] + [m["Message-ID"]])[-20:]
        save()
        mx.put(f"{room(rid)}/send/m.reaction/{uuid.uuid4().hex}", json={
            "m.relates_to": {"rel_type": "m.annotation", "event_id": ev["event_id"], "key": "✅"}})

    flt = json.dumps({"presence": {"types": []}, "account_data": {"types": []},
                      "room": {"timeline": {"limit": 20, "types": ["m.room.message"]}, "state": {"types": []},
                               "ephemeral": {"types": []}}})
    print(f"running as {me}; mail for {me_addr.split('@')[0][:2]}…; poll {POLL}s")
    last_poll = 0.0
    while True:
        try:
            if time.time() - last_poll >= POLL:
                last_poll = time.time()
                fetch_new()
            params = {"timeout": 30000, "filter": flt}
            if st.get("since"):
                params["since"] = st["since"]
            r = mx.get("/_matrix/client/v3/sync", params=params, timeout=60).raise_for_status().json()
            if st.get("since"):  # skip whatever happened before the first start
                for rid, jr in r.get("rooms", {}).get("join", {}).items():
                    if rid not in st["rooms"]:
                        continue
                    for ev in jr.get("timeline", {}).get("events", []):
                        c = ev.get("content", {})
                        if ev.get("sender") != owner or "m.new_content" in c:
                            continue
                        if c.get("msgtype") != "m.text":
                            post(rid, "Only text replies can be sent as email.", notice=True)
                            continue
                        try:
                            send_reply(rid, ev)
                        except (smtplib.SMTPException, OSError) as e:
                            post(rid, f"⚠️ Not sent: {type(e).__name__}. Try again.", notice=True)
                            print("smtp error:", repr(e)[:200])
            st["since"] = r["next_batch"]
            save()
        except Exception as e:  # keep the bridge alive on network hiccups
            print("loop error:", repr(e)[:300])
            time.sleep(10)


if __name__ == "__main__":
    selftest() if "--selftest" in sys.argv else main()
