"""The cinemas asked for in the app with "Manca un cinema?" (utenti/{uid}/richieste).

To run on the PC, never on GitHub: its log is public.

    python -m app.richieste --chiave percorso/della/chiave.json

Without ``--chiave`` it reads the key from FIREBASE_SERVICE_ACCOUNT. It prints the cinema, how
many accounts ask for it and the links, never who asked. The links are written by strangers:
nothing opens them, look at the address before you do.
"""

from __future__ import annotations

import argparse
import os
from pathlib import Path
import sys
import unicodedata

from app.services.fcm import FirebaseClient


def _clean(value) -> str:
    """One line without invisible characters: the text of a stranger must not move the cursor
    or change the colours of the terminal."""
    text = value if isinstance(value, str) else ""
    return " ".join("".join(" " if unicodedata.category(c)[0] in "CZ" else c for c in text).split())


def _same(text: str) -> str:
    """The same cinema written in two ways: capitals, accents and the word "cinema" do not count."""
    plain = "".join(c for c in unicodedata.normalize("NFKD", text.casefold()) if not unicodedata.combining(c))
    return " ".join(w for w in plain.split() if w != "cinema") or plain


def summary(requests: list[tuple[str, dict]]) -> list[dict]:
    """One entry per cinema, the most asked for first: name, town, how many accounts, links."""
    cinemas: dict[tuple[str, str], dict] = {}
    for uid, request in requests:
        name, town, url = (_clean(request.get(k)) for k in ("name", "town", "url"))
        if not name:
            continue
        entry = cinemas.setdefault((_same(name), _same(town)), {"name": name, "town": town, "who": set(), "links": []})
        entry["who"].add(uid)
        if url and url not in entry["links"]:
            entry["links"].append(url)
    found = [{"name": e["name"], "town": e["town"], "people": len(e["who"]), "links": e["links"]} for e in cinemas.values()]
    return sorted(found, key=lambda e: (-e["people"], e["name"].casefold(), e["town"].casefold()))


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="I cinema chiesti dall'app con \"Manca un cinema?\"")
    parser.add_argument("--chiave", type=Path, help="file con la chiave dell'account di servizio di Firebase")
    args = parser.parse_args(argv)
    if os.getenv("GITHUB_ACTIONS"):
        print("Le richieste si leggono solo dal PC: il registro di GitHub è pubblico")
        return 1
    if args.chiave and not args.chiave.is_file():
        print("Non trovo il file della chiave")
        return 1
    key = args.chiave.read_text(encoding="utf-8") if args.chiave else os.getenv("FIREBASE_SERVICE_ACCOUNT", "")
    if not key:
        print("Manca la chiave di Firebase: indica il file con --chiave")
        return 1
    found = summary(FirebaseClient(key).cinema_requests())
    if not found:
        print("Nessun cinema chiesto per ora")
    for e in found:
        print(f"{e['people']:3}  {e['name']} ({e['town']})")
        for link in e["links"]:
            print(f"       {link}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
