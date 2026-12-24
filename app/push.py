"""Notifications on the phone when new films arrive in theaters (free).

GitHub Actions runs this after the nightly sync, in two steps:

    python -m app.push prepare --out notifica.json [--prova]
    python -m app.push send notifica.json

``prepare`` picks the films that arrived at a cinema since the last notification and writes
the message; ``send`` delivers it, once the site is published, to the Android app
(Firebase Cloud Messaging): every admitted account that turned notifications on gets them
on its phones, with its V films first (or only those, if it chose so). A film whose first
show is that very day "esce oggi". Only after a successful ``send`` (or without the
secret) the films are marked as announced in the database; if ``send`` fails it exits with
an error and they are announced again at the next run.

Each account follows its own cinemas (utenti/{uid}.hiddenCinemas lists the others). The
message says where each film arrived and where it was already announced; ``for_account``
turns it into the news of one account: a film is new when it reaches the first of its cinemas.

``prepare`` also finds the films in their last days (app/services/last_days.py), keeps the
guesses and adds them to the message: the accounts that turned on "ultimi giorni"
(utenti/{uid}.lastDays) get a separate notice for their V films, once per film. ``python -m
app.push verifica`` compares the past guesses with the shows the films really had.

``send`` needs the secret ``FIREBASE_SERVICE_ACCOUNT``; without it, it does nothing.
"""

from __future__ import annotations

import argparse
from datetime import date
import json
import os
from pathlib import Path
import sys

from app.db.engine import SessionLocal, init_db
from app.services.fcm import FirebaseClient, cleanup_deleted, is_admitted, send_fcm, send_kept
from app.services.last_days import check_guesses, record_leaving
from app.services.news import (
    MAX_BODY,
    MAX_FILMS,
    for_account,
    last_days_notification,
    mark_last_days,
    mark_notified,
    notification_for,
    prepare,
    title_of,
)

# The commands, and what the tests read from here
__all__ = [
    "MAX_BODY",
    "MAX_FILMS",
    "FirebaseClient",
    "cleanup_deleted",
    "for_account",
    "is_admitted",
    "last_days_notification",
    "main",
    "mark_last_days",
    "mark_notified",
    "notification_for",
    "prepare",
    "send_fcm",
    "send_kept",
]


def main() -> int:
    parser = argparse.ArgumentParser(description="Notifiche di CNV sul telefono")
    commands = parser.add_subparsers(dest="command", required=True)
    prep = commands.add_parser("prepare", help="sceglie i film nuovi in sala e scrive il messaggio")
    prep.add_argument("--out", required=True, type=Path)
    prep.add_argument("--prova", action="store_true", help="senza film nuovi, un messaggio di prova")
    snd = commands.add_parser("send", help="invia il messaggio all'app Android")
    snd.add_argument("file", type=Path)
    commands.add_parser("verifica", help="confronta gli ultimi giorni indovinati con gli spettacoli veri")
    commands.add_parser("pulizia", help="cancella i dati degli account che non esistono più")
    args = parser.parse_args()

    if args.command == "pulizia":
        service_account = os.getenv("FIREBASE_SERVICE_ACCOUNT", "")
        if not service_account:
            print("Pulizia degli account non fatta: manca il segreto FIREBASE_SERVICE_ACCOUNT")
            return 0
        try:
            removed, errors = cleanup_deleted(FirebaseClient(service_account))
        except Exception as err:
            print(f"::error::Pulizia degli account eliminati non riuscita (riprovo al prossimo giro): {type(err).__name__}")
            return 1
        print(f"Account eliminati di cui ho cancellato i dati rimasti: {removed}")
        if errors:
            kinds = ", ".join(sorted(set(errors)))
            print(f"::error::Pulizia non riuscita per {len(errors)} account (riprovo al prossimo giro): {kinds}")
            return 1
        return 0

    if args.command == "prepare":
        init_db()
        with SessionLocal() as db:
            # (read inside the session: after it closes the films can no longer be read)
            found = record_leaving(db, date.today())
            leaving = [(title_of(lf.film), lf.days) for lf in found]
            payload = prepare(db, test=args.prova, leaving=found)
        args.out.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")
        films = payload.get("films", [])
        fresh = sum(not f["told"] for f in films)
        print(f"Film nuovi in sala: {fresh}, arrivati in un altro cinema: {len(films) - fresh}")
        print(f"Ultimi giorni: {len(leaving)} film, da annunciare a chi l'ha chiesto: {len(payload.get('last_days', []))}")
        for title, days in leaving:
            print(f"   * {title}: " + ", ".join(f"ultimo giorno {d:%d/%m} ({slug})" for slug, d in sorted(days.items()) if d))
        return 0

    if args.command == "verifica":
        init_db()
        with SessionLocal() as db:
            checks = check_guesses(db, date.today())
        for c in checks:
            real = f"{c.real_last_day:%d/%m}" if c.real_last_day else "nessuno"
            outcome = "giusto" if c.right else "SBAGLIATO"
            print(f"{outcome:9} {c.title} ({c.cinema}): visto il {c.found_on:%d/%m}, ultimo giorno {c.last_day:%d/%m}, vero {real}")
        right = sum(c.right for c in checks)
        print(f"Indovinati {right} su {len(checks)}" if checks else "Nessun ultimo giorno da controllare per ora")
        return 0

    payload = json.loads(args.file.read_text(encoding="utf-8")) if args.file.exists() else {}
    service_account = os.getenv("FIREBASE_SERVICE_ACCOUNT", "")
    client = None
    if service_account:
        try:
            client = FirebaseClient(service_account)
            kept = send_kept(client, date.today())
            if any(kept.values()):
                print(f"Notifiche rimaste dal giro prima: {kept['sent']} consegnate, {kept['errors']} ancora da "
                      f"rimandare, {kept['expired']} scadute")
        except Exception as err:
            if client is None:
                print(f"::error::Notifiche dell'app non inviate (riprovo al prossimo giro): {err}")
                return 1
            print(f"::warning::Notifiche rimaste dal giro prima non inviate: {err}")
    if not payload:
        print("Nessuna notifica da inviare")
        return 0

    if not service_account:
        # Marked anyway: turning notifications on later must not bring a flood of old news
        print("App Android: notifiche non attive, manca il segreto FIREBASE_SERVICE_ACCOUNT")
    else:
        try:
            counts = send_fcm(payload, client)
        except Exception as err:
            # The films stay unmarked: the next night announces them again. The site is
            # already published, but the step fails so that the problem is seen.
            print(f"::error::Notifiche dell'app non inviate (riprovo al prossimo giro): {err}")
            return 1
        print(
            f"App Android: {counts['sent']} notifiche consegnate a {counts['accounts']} account "
            f"({counts['removed']} telefoni non più raggiungibili tolti, {counts['errors']} errori)"
        )
    pairs = payload.get("announced") or []
    batches = payload.get("last_day_batches") or []
    if pairs or batches:
        init_db()
        with SessionLocal() as db:
            print(f"Annunci segnati (un film in un cinema): {mark_notified(db, pairs)}")
            print(f"Ultimi giorni segnati come annunciati: {mark_last_days(db, batches)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
