#!/usr/bin/env python3
"""Point a freshly generated mautrix (bridgev2) config at the local tuwunel homeserver.

Usage: configure_bridge.py <bridges/NAME/config.yaml> <name> <port>
Reads MATRIX_DOMAIN, MATRIX_USER_ID, DOUBLE_PUPPET_TOKEN, TELEGRAM_API_ID, TELEGRAM_API_HASH from env.
"""
import os
import sys

import yaml


def main() -> None:
    path, name, port = sys.argv[1], sys.argv[2], int(sys.argv[3])
    domain = os.environ["MATRIX_DOMAIN"]
    admin = os.environ["MATRIX_USER_ID"]
    dp_token = os.environ.get("DOUBLE_PUPPET_TOKEN", "")

    with open(path) as f:
        cfg = yaml.safe_load(f)

    hs = cfg.setdefault("homeserver", {})
    hs["address"] = "http://tuwunel:6167"
    hs["domain"] = domain
    hs["software"] = "standard"

    asv = cfg.setdefault("appservice", {})
    asv["address"] = f"http://mautrix-{name}:{port}"
    asv["hostname"] = "0.0.0.0"
    asv["port"] = port

    if "network" not in cfg:  # legacy (pre-bridgev2) config, e.g. mautrix-discord
        asv["database"] = {"type": "sqlite3-fk-wal", "uri": f"file:/data/mautrix-{name}.db?_txlock=immediate"}
        bridge = cfg.setdefault("bridge", {})
        bridge["permissions"] = {domain: "user", admin: "admin"}
        bridge.setdefault("encryption", {})["allow"] = False
        bridge["login_shared_secret_map"] = {domain: f"as_token:{dp_token}"} if dp_token else {}
        with open(path, "w") as f:
            yaml.safe_dump(cfg, f, sort_keys=False, allow_unicode=True)
        print(f"  configured {name} (legacy config): {path}")
        return

    db = cfg.setdefault("database", {})
    db["type"] = "sqlite3-fk-wal"
    db["uri"] = f"file:/data/mautrix-{name}.db?_txlock=immediate"

    bridge = cfg.setdefault("bridge", {})
    # Only you (and your server) may use the bridge. No relay for strangers.
    bridge["permissions"] = {domain: "user", admin: "admin"}

    # Keep messages unencrypted on the bridge side so add-ons (e.g. inbox-hub-ai) can read them.
    cfg.setdefault("encryption", {})["allow"] = False

    # Double puppeting: messages you send from your phone show up as *you* in Matrix,
    # which lets add-ons tell your own messages apart.
    dp = cfg.setdefault("double_puppet", {})
    dp["secrets"] = {domain: f"as_token:{dp_token}"} if dp_token else {}

    if name == "telegram":
        api_id = os.environ.get("TELEGRAM_API_ID", "").strip()
        api_hash = os.environ.get("TELEGRAM_API_HASH", "").strip()
        if not api_id or not api_hash:
            sys.exit("TELEGRAM_API_ID / TELEGRAM_API_HASH are empty in .env (get them at https://my.telegram.org)")
        net = cfg.setdefault("network", {})
        net["api_id"] = int(api_id)
        net["api_hash"] = api_hash

    with open(path, "w") as f:
        yaml.safe_dump(cfg, f, sort_keys=False, allow_unicode=True)
    print(f"  configured {name}: {path}")


if __name__ == "__main__":
    main()
