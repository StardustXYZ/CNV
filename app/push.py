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
from datetime import date, timedelta
import json
import os
from pathlib import Path
import sys

from sqlalchemy.orm import Session

from app.db.engine import SessionLocal, init_db
from app.db.models import Cinema, Film, FilmAnnounced, LeavingGuess
from app.services.film_status import showing_at
from app.services.last_days import LeavingFilm, check_guesses, past_pictures, record_leaving

MAX_FILMS = 10  # titles in the text of a notification; the rest is counted ("e altri 3")
LAST_DAYS_REPEAT = timedelta(days=7)  # a film announced as leaving is not announced again within a week
WEEKDAYS = ("lun", "mar", "mer", "gio", "ven", "sab", "dom")


def _title(film: Film) -> str:
    return film.tmdb_title if film.is_tmdb_confirmed and film.tmdb_title else film.raw_title


def _arrivals(db: Session, today: date) -> tuple[list[dict], list[list[int]]]:
    """The films that reached a cinema where they were not announced yet: the part of the
    message about them, and the (film, cinema) pairs to mark once it is sent."""
    slugs = {c.id: c.slug for c in db.query(Cinema)}
    films, pairs = [], []
    for film in sorted(db.query(Film).filter(Film.status == "in_sala"), key=lambda f: _title(f).lower()):
        told = {a.cinema_id for a in film.announced}
        new = showing_at(film, today) - told
        if not new:
            continue
        first_day: dict[int, date] = {}
        for s in film.showtimes:
            if s.date <= today:
                first_day[s.cinema_id] = min(s.date, first_day.get(s.cinema_id, s.date))
        films.append({
            "id": film.id,
            "title": _title(film),
            "cinemas": {slugs[c]: day.isoformat() for c, day in sorted(first_day.items())},  # first day at each one
            "new": sorted(slugs[c] for c in new),
            "told": sorted(slugs[c] for c in told),
        })
        pairs += [[film.id, c] for c in sorted(new)]
    return films, pairs


def _leaving_news(found: list[LeavingFilm], today: date) -> list[dict]:
    """The part of the message about the films in their last days, with what was announced of
    each one in the last week: an account already told then is not told again."""
    def days(picture: dict[str, date | None]) -> dict[str, str | None]:
        return {slug: last.isoformat() if last else None for slug, last in sorted(picture.items())}

    return [
        {
            "id": lf.film.id,
            "title": _title(lf.film),
            "cinemas": days(lf.days),
            "before": [days(p.days) for p in past_pictures(lf.film)
                       if p.notified and p.found_on >= today - LAST_DAYS_REPEAT],
        }
        for lf in found
        if not lf.notified
    ]


def prepare(db: Session, test: bool = False, today: date | None = None, leaving: list[LeavingFilm] | None = None) -> dict:
    """The message for the films new at some cinema and the films in their last days (empty:
    nothing to say).

    Does not mark them: ``send`` does, once the news has really gone out (``mark_notified``,
    ``mark_last_days``), so a failed night does not swallow them. All the films are there:
    each account has its own cinemas and V films, and the text is shortened only once they
    are chosen. ``leaving``: the films found by ``record_leaving``, when already done.
    """
    today = today or date.today()
    leaving = record_leaving(db, today) if leaving is None else leaving
    payload: dict = {}
    films, pairs = _arrivals(db, today)
    if films:
        payload.update({"films": films, "announced": pairs})
    last_days = _leaving_news(leaving, today)
    if last_days:
        payload.update({"last_days": last_days, "last_day_batches": [lf.batch for lf in leaving if not lf.notified]})
    if payload:
        payload["today"] = today.isoformat()
        payload["every_cinema"] = sorted(slug for (slug,) in db.query(Cinema.slug))
    if test:  # for the accounts without news
        payload.update(title="CNV", body="Le notifiche funzionano: ti scrivo quando un film nuovo arriva in sala.")
    return payload


def hidden_cinemas(doc: dict) -> set[str]:
    """The cinemas an account does not follow (none when it never chose)."""
    slugs = doc.get("hiddenCinemas")
    return {s for s in slugs if isinstance(s, str)} if isinstance(slugs, list) else set()


def _last_day(cinemas: dict[str, str | None], hidden: set[str]) -> str | None:
    """The last day of a film for who does not follow ``hidden``: None while one of the others
    keeps it, or when none of them has it."""
    days = [day for slug, day in cinemas.items() if slug not in hidden]
    return max(days) if days and None not in days else None


def for_account(payload: dict, hidden: set[str]) -> dict:
    """The message as seen by an account that does not follow the cinemas ``hidden``.

    A film is new when it reached one of its cinemas and was not announced yet at another of
    them, and "today" when none of them ever had it before today. A film is in its last days
    when all its cinemas that show it are about to stop. An entry without "cinemas" is for
    everyone. Who follows none of the cinemas left (its only one is gone from CNV) gets the
    news of all of them, as the app does.
    """
    every = set(payload.get("every_cinema") or [])
    if every and every <= hidden:
        hidden = set()
    today = payload.get("today")
    mine = {k: v for k, v in payload.items() if k not in ("films", "last_days")}
    films = []
    for f in payload.get("films") or []:
        if "cinemas" in f:
            if set(f["told"]) - hidden or not set(f["new"]) - hidden:
                continue
            first = min(day for slug, day in f["cinemas"].items() if slug not in hidden)
            f = {"id": f["id"], "title": f["title"], **({"today": True} if first == today else {})}
        films.append(f)
    last_days = []
    for f in payload.get("last_days") or []:
        if "cinemas" in f:
            last = _last_day(f["cinemas"], hidden)
            if last is None or any(_last_day(before, hidden) for before in f["before"]):
                continue
            f = {"id": f["id"], "title": f["title"], "last_day": last}
        last_days.append(f)
    if films:
        mine["films"] = films
        # The phone programs "esce oggi" by itself (localReleases): not to say it twice
        mine["releases"] = {str(f["id"]): today for f in films if f.get("today")}
    if last_days:
        mine["last_days"] = sorted(last_days, key=lambda f: (f["last_day"], f["title"].lower()))
    return mine


def mark_notified(db: Session, pairs: list[list[int]]) -> int:
    """Mark the films as announced at those cinemas ([film, cinema] ids), so they are not
    announced there again. Returns how many."""
    known = {(a.film_id, a.cinema_id) for a in db.query(FilmAnnounced)}
    new = {(film_id, cinema_id) for film_id, cinema_id in pairs} - known
    db.add_all([FilmAnnounced(film_id=film_id, cinema_id=cinema_id) for film_id, cinema_id in sorted(new)])
    db.commit()
    return len(new)


def mark_last_days(db: Session, batches: list[int]) -> int:
    """Mark the guesses of films in their last days as announced. Returns how many films."""
    if not batches:
        return 0
    rows = db.query(LeavingGuess).filter(LeavingGuess.batch.in_(batches)).all()
    for row in rows:
        row.notified = True
    db.commit()
    return len({row.batch for row in rows})


# ---------------------------------------------------------------------- Android app (FCM)

MODES = ("all", "v", "off")  # utenti/{uid}.notify: every new film, only my V ones, none
TTL_FCM = timedelta(hours=12)  # a phone switched off for longer gets nothing: by then the news is old
MAX_BODY = 300
RETRY = "da_rimandare"  # utenti/{uid}/da_rimandare: the notices a phone did not get


def _join(titles: list[str]) -> str:
    return ", ".join(titles)


def notification_for(
    payload: dict, votes: dict, mode: str | None, local_releases: dict | None = None
) -> tuple[str, str] | None:
    """Title and text for one account, or None when it gets nothing.

    The films it marked V come first; with "only my V" (mode "v") the others are left out.
    """
    mode = mode if mode in MODES else "off"  # nobody gets notifications without asking
    if mode == "off" or not payload:
        return None
    # The test message, for who has no news
    test = (payload.get("title", "CNV"), payload["body"]) if "body" in payload else None
    films = payload.get("films") or []
    if local_releases:
        # Un rinvio o un ritorno in sala deve ancora arrivare via Firebase.
        skipped = {fid for fid, day in payload.get("releases", {}).items() if local_releases.get(fid) == day}
        films = [f for f in films if str(f["id"]) not in skipped]
    if not films:
        return test
    wanted = [f["title"] for f in films if votes.get(str(f["id"])) == "V"]
    others = [f["title"] for f in films if votes.get(str(f["id"])) != "V"]
    listed = others[: max(0, MAX_FILMS - len(wanted))]
    more = len(others) - len(listed)
    rest = (f" e altri {more}" if listed else f"altri {more}") if more else ""
    out_today = {f["title"] for f in films if f.get("today")}

    def one(title: str, new: bool) -> str:
        return f"🎬 Esce oggi: {title}" if title in out_today else (f"🎬 Nuovo in sala: {title}" if new else f"🎬 In sala: {title}")

    if wanted:
        title = one(wanted[0], new=False) if len(wanted) == 1 else f"🎬 In sala {len(wanted)} film che volevi vedere"
        body = _join(wanted)
        if mode == "all" and others:
            body += f" · e anche: {_join(listed)}{rest}"
    elif mode == "v":
        return test
    else:
        title = one(others[0], new=True) if len(films) == 1 else f"🎬 {len(films)} film nuovi in sala"
        body = _join(listed) + rest
    if len(body) > MAX_BODY:
        body = body[: MAX_BODY - 1].rstrip(", ") + "…"
    return title, body


def last_days_notification(payload: dict, votes: dict, wanted: bool) -> tuple[str, str] | None:
    """Title and text of the "ultimi giorni" notice for one account (only its V films), or None."""
    films = [f for f in payload.get("last_days") or [] if votes.get(str(f["id"])) == "V"]
    if not wanted or not films:
        return None
    today = date.fromisoformat(payload.get("today") or date.today().isoformat())

    def until(f: dict) -> str:
        day = date.fromisoformat(f["last_day"])
        if day <= today:
            return "ultimo giorno oggi"
        if day == today + timedelta(days=1):
            return "fino a domani"
        return f"fino a {WEEKDAYS[day.weekday()]} {day.day}/{day.month}"

    if len(films) == 1:
        f = films[0]
        last = date.fromisoformat(f["last_day"]) <= today
        title = f"⏳ Ultimo giorno: {f['title']}" if last else f"⏳ Ultimi giorni: {f['title']}"
        body = "Oggi è l'ultimo giorno in sala." if last else f"In sala {until(f)}."
    else:
        title = f"⏳ Ultimi giorni per {len(films)} film che volevi vedere"
        body = ", ".join(f"{f['title']} ({until(f)})" for f in films)
    if len(body) > MAX_BODY:
        body = body[: MAX_BODY - 1].rstrip(", ") + "…"
    return title, body


def is_admitted(verified: bool) -> bool:
    """The same check as the Firestore rules (firebase/firestore.rules): anyone can make an
    account, and it counts once its e-mail is verified (Google accounts always are)."""
    return bool(verified)


class FirebaseClient:
    """Firestore, accounts and messages, with the service account (it skips the rules)."""

    def __init__(self, service_account: str):
        import firebase_admin  # only GitHub needs it: pip install -e ".[push]"
        from firebase_admin import credentials

        info = json.loads(service_account)
        self._app = firebase_admin.initialize_app(credentials.Certificate(info), name="cnv-push")
        from firebase_admin import firestore

        self._db = firestore.client(self._app)

    def accounts(self):
        """(uid, document) of every account with data."""
        for snap in self._db.collection("utenti").stream():
            yield snap.id, snap.to_dict() or {}

    def account_ids(self) -> list[str]:
        """Every utenti/{uid}, also the ones left with only their phones (no document)."""
        return [ref.id for ref in self._db.collection("utenti").list_documents()]

    def user_exists(self, uid: str) -> bool:
        from firebase_admin import auth

        try:
            auth.get_user(uid, app=self._app)
        except auth.UserNotFoundError:
            return False
        return True

    def delete_account_data(self, uid: str) -> None:
        """The phones and the notices to send again first, then the document: nothing is left."""
        for name in ("telefoni", RETRY):
            for ref in self._db.collection(f"utenti/{uid}/{name}").list_documents():
                ref.delete()
        self._db.document(f"utenti/{uid}").delete()

    def email_of(self, uid: str) -> tuple[str | None, bool]:
        from firebase_admin import auth

        try:
            user = auth.get_user(uid, app=self._app)
        except auth.UserNotFoundError:
            return None, False
        return user.email, bool(user.email_verified)

    def devices(self, uid: str) -> list[tuple[str, str, dict]]:
        devices = []
        for snap in self._db.collection(f"utenti/{uid}/telefoni").stream():
            phone = snap.to_dict() or {}
            devices.append((snap.id, phone.get("token", ""), phone.get("localReleases", {})))
        return devices

    def remove_device(self, uid: str, device: str) -> None:
        self._db.document(f"utenti/{uid}/telefoni/{device}").delete()

    # The notices a phone did not get, kept next to the account's phones: the app cannot read
    # them (the rules do not list them). Nothing about the account goes in the database, which
    # is public.
    def keep_for_later(self, uid: str, device: str, tag: str, notice: dict) -> None:
        self._db.collection(f"utenti/{uid}/{RETRY}").add({"device": device, "tag": tag, **notice})

    def kept_for_later(self) -> list[tuple[str, str, dict]]:
        return [(snap.reference.parent.parent.id, snap.id, snap.to_dict() or {})
                for snap in self._db.collection_group(RETRY).stream()]

    def forget_kept(self, uid: str, key: str) -> None:
        self._db.document(f"utenti/{uid}/{RETRY}/{key}").delete()

    def send(self, tokens: list[str], title: str, body: str, tag: str = "cnv-novita") -> list[str | None]:
        """Send to each phone; for each one None if delivered, "gone" if the phone is no
        longer reachable (app removed), or the error."""
        from firebase_admin import exceptions, messaging

        messages = [
            messaging.Message(
                token=token,
                notification=messaging.Notification(title=title, body=body),
                data={"page": "in_sala"},
                android=messaging.AndroidConfig(
                    priority="high",
                    ttl=TTL_FCM,
                    notification=messaging.AndroidNotification(tag=tag, color="#BB86FC"),
                ),
            )
            for token in tokens
        ]
        result = messaging.send_each(messages, app=self._app)
        outcome: list[str | None] = []
        for response in result.responses:
            err = response.exception
            if err is None:
                outcome.append(None)
            elif isinstance(err, (messaging.UnregisteredError, messaging.SenderIdMismatchError, exceptions.InvalidArgumentError)):
                outcome.append("gone")
            else:
                outcome.append(str(err))
        return outcome


def send_kept(client, today: date) -> dict:
    """Tries again, only on the phones that did not get them, the notices of the last run: the
    same day, because "esce oggi" and "ultimo giorno" are wrong the day after. Each one is
    tried until it arrives or the day ends."""
    counts = {"sent": 0, "expired": 0, "errors": 0}
    for uid, key, notice in client.kept_for_later():
        device, tag = notice.get("device", ""), notice.get("tag", "")
        token = next((t for d, t, _ in client.devices(uid) if d == device), "")
        if notice.get("day") != today.isoformat() or not token:  # too late, or signed out
            client.forget_kept(uid, key)
            counts["expired"] += 1
            continue
        # A tag of its own: with the usual one, tonight's news would take its place on the screen
        outcome = client.send([token], notice["title"], notice["body"], tag=f"{tag}-{key}")[0]
        if outcome not in (None, "gone"):
            counts["errors"] += 1
            continue
        client.forget_kept(uid, key)
        if outcome is None:
            counts["sent"] += 1
        else:
            client.remove_device(uid, device)
    return counts


def send_fcm(payload: dict, client, today: date | None = None) -> dict:
    """Send the news to every account with a verified e-mail, as each one asked; forget the
    phones that are gone, and keep for the next run what a phone did not get. Returns the
    counts, without names or e-mails (the log is public)."""
    day = (today or date.today()).isoformat()
    counts = {"accounts": 0, "phones": 0, "sent": 0, "removed": 0, "errors": 0}
    for uid, doc in client.accounts():
        votes = doc.get("votes") or {}
        mode = doc.get("notify")
        mine = for_account(payload, hidden_cinemas(doc))
        news = notification_for(mine, votes, mode)
        last = last_days_notification(mine, votes, doc.get("lastDays") is True)
        if not news and not last:
            continue
        _, verified = client.email_of(uid)
        if not is_admitted(verified):
            continue
        # Raggruppa i telefoni che devono ricevere lo stesso testo, anche con versioni diverse.
        groups: dict[tuple[str, str, str], dict[str, str]] = {}
        for device, token, local in client.devices(uid):
            if not token:
                continue
            notice = notification_for(mine, votes, mode, local) if local and news else news
            if notice:
                groups.setdefault((*notice, "cnv-novita"), {})[device] = token
            if last:
                groups.setdefault((*last, "cnv-ultimi-giorni"), {})[device] = token
        if not groups:
            continue
        counts["accounts"] += 1
        counts["phones"] += len({d for group in groups.values() for d in group})
        gone = set()
        for (title, body, tag), group in groups.items():
            phones = [d for d in group if d not in gone]
            if not phones:
                continue
            for device, outcome in zip(phones, client.send([group[d] for d in phones], title, body, tag=tag)):
                if outcome is None:
                    counts["sent"] += 1
                elif outcome == "gone":
                    client.remove_device(uid, device)
                    gone.add(device)
                    counts["removed"] += 1
                else:
                    counts["errors"] += 1
                    client.keep_for_later(uid, device, tag, {"title": title, "body": body, "day": day})
                    print(f"::warning::Notifica non consegnata a un telefono: {outcome}")
    return counts


def cleanup_deleted(client) -> int:
    """Deletes the data (votes, phones) of the accounts that no longer exist: the ones deleted
    from the app when Firestore could not be reached, or from the Firebase console. Returns
    how many, without names (the log is public)."""
    removed = 0
    for uid in client.account_ids():
        if not client.user_exists(uid):
            client.delete_account_data(uid)
            removed += 1
    return removed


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
            removed = cleanup_deleted(FirebaseClient(service_account))
        except Exception as err:
            print(f"::error::Pulizia degli account eliminati non riuscita (riprovo al prossimo giro): {err}")
            return 1
        print(f"Account eliminati di cui ho cancellato i dati rimasti: {removed}")
        return 0

    if args.command == "prepare":
        init_db()
        with SessionLocal() as db:
            # (read inside the session: after it closes the films can no longer be read)
            found = record_leaving(db, date.today())
            leaving = [(_title(lf.film), lf.days) for lf in found]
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
