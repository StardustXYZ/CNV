"""Sending the notifications to the Android app, with Firebase Cloud Messaging."""

from __future__ import annotations

from datetime import date, timedelta
import json

from app.services.news import for_account, hidden_cinemas, last_days_notification, notification_for
from app.services.words import DEFAULT

TTL_FCM = timedelta(hours=12)  # a phone switched off for longer gets nothing: by then the news is old

MAX_PHONES = 20  # per account: the rules cannot count the documents, so the limit is here

BATCH = 500  # the most messages Firebase takes in one call: with one more it sends none

RETRY = "da_rimandare"  # utenti/{uid}/da_rimandare: the notices a phone did not get

REQUESTS = "richieste"  # utenti/{uid}/richieste: the cinemas asked for with "Manca un cinema?"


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
        """The phones, the cinemas asked for and the notices to send again first, then the
        document: nothing is left."""
        for name in ("telefoni", REQUESTS, RETRY):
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

    def devices(self, uid: str) -> list[tuple[str, str, dict, str]]:
        """(name, token, releases it announces by itself, language) of each phone: the
        ``MAX_PHONES`` seen last, so that one account cannot use up the free reads of all."""
        devices = []
        phones = self._db.collection(f"utenti/{uid}/telefoni").order_by("updated", direction="DESCENDING")
        for snap in phones.limit(MAX_PHONES).stream():
            phone = snap.to_dict() or {}
            devices.append((snap.id, phone.get("token", ""), phone.get("localReleases", {}), phone.get("lang") or DEFAULT))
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

    def cinema_requests(self) -> list[tuple[str, dict]]:
        """(uid, request) of every cinema asked for, from all the accounts."""
        return [(snap.reference.parent.parent.id, snap.to_dict() or {})
                for snap in self._db.collection_group(REQUESTS).stream()]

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
                    notification=messaging.AndroidNotification(tag=tag, color="#E8667A"),
                ),
            )
            for token in tokens
        ]
        responses = []
        for start in range(0, len(messages), BATCH):
            responses += messaging.send_each(messages[start : start + BATCH], app=self._app).responses
        outcome: list[str | None] = []
        for response in responses:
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
        token = next((t for d, t, *_ in client.devices(uid) if d == device), "")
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
        for device, token, local, language in client.devices(uid):
            if not token:
                continue
            notice = notification_for(mine, votes, mode, local, language)
            if notice:
                groups.setdefault((*notice, "cnv-novita"), {})[device] = token
            if last and (leaving := last_days_notification(mine, votes, True, language)):
                groups.setdefault((*leaving, "cnv-ultimi-giorni"), {})[device] = token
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


def cleanup_deleted(client) -> tuple[int, list[str]]:
    """Deletes the data (votes, phones) of the accounts that no longer exist: the ones deleted
    from the app when Firestore could not be reached, or from the Firebase console. An
    error on one account does not stop the others: the next run tries it again. Returns how
    many, and the kind of each error, without names (the log is public)."""
    removed, errors = 0, []
    for uid in client.account_ids():
        try:
            if not client.user_exists(uid):
                client.delete_account_data(uid)
                removed += 1
        except Exception as err:
            errors.append(type(err).__name__)  # its text may say which account
    return removed, errors
