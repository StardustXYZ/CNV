"""Tests for the phone notifications (app/push.py); Firebase is faked."""

from __future__ import annotations

import json
import sys
from types import SimpleNamespace

from datetime import date, time, timedelta

from app import push
from app.db.models import Cinema, Film, FilmAnnounced, LeavingGuess, Showtime
from app.services import fcm


DAY = date(2026, 11, 26)


def at(db, slug):
    cinema = db.query(Cinema).filter_by(slug=slug).first()
    if cinema is None:
        cinema = Cinema(slug=slug, name=slug.title(), url=f"https://{slug}.example")
        db.add(cinema)
        db.flush()
    return cinema


def film(db, title, told=(), status="in_sala", today=DAY, shows=None, **fields):
    """A film with its shows ({cinema: days from today}), already announced at the cinemas ``told``."""
    f = Film(raw_title=title, normalized_title=title.lower(), status=status, **fields)
    db.add(f)
    db.flush()
    for slug, days in (shows or {"garden": [0]}).items():
        show(db, f, slug, *days, today=today)
    db.add_all([FilmAnnounced(film_id=f.id, cinema_id=at(db, slug).id) for slug in told])
    db.flush()
    return f


def show(db, f, slug, *days, today=DAY):
    db.add_all([
        Showtime(film_id=f.id, cinema_id=at(db, slug).id, date=today + timedelta(days=n), time=time(21, 0), source_url="")
        for n in days
    ])
    db.flush()


def news(payload, hidden=()):
    """The new films an account is told about, when it does not follow the cinemas ``hidden``."""
    return [(f["title"], f.get("today", False)) for f in push.for_account(payload, set(hidden)).get("films", [])]


def last_days(payload, hidden=()):
    return [(f["title"], f["last_day"]) for f in push.for_account(payload, set(hidden)).get("last_days", [])]


def test_prepare_notifies_each_new_film_once(db):
    hope = film(db, "HOPE", tmdb_id=1, tmdb_title="Hope", tmdb_match_status="abbinato")
    clay = film(db, "Clayface")
    film(db, "Gia notificato", told=["garden"])
    film(db, "Presto", status="in_uscita", shows={"garden": [5]})
    db.commit()

    payload = push.prepare(db, today=DAY)
    assert news(payload) == [("Clayface", True), ("Hope", True)]
    assert not hope.announced and not clay.announced  # marked only once the news went out
    assert push.prepare(db, today=DAY) == payload  # a night that failed announces them again
    assert push.mark_notified(db, payload["announced"]) == 2
    assert push.mark_notified(db, payload["announced"]) == 0  # sent twice by mistake: no double row
    assert push.prepare(db, today=DAY) == {}  # nothing new the next night
    assert push.prepare(db, test=True, today=DAY)["title"] == "CNV"  # manual run with "prova"


def test_prepare_marks_the_films_out_today(db):
    film(db, "Esce oggi")
    film(db, "Ritorna", shows={"garden": [-200, 0]})
    db.commit()
    payload = push.prepare(db, today=DAY)
    assert news(payload) == [("Esce oggi", True), ("Ritorna", False)]
    assert set(push.for_account(payload, set())["releases"].values()) == {"2026-11-26"}


def test_each_account_is_told_when_a_film_reaches_its_cinemas(db):
    dune = film(db, "Dune", shows={"andromeda": [0, 1], "garden": [7, 8]})
    db.commit()
    first = push.prepare(db, today=DAY)
    assert news(first) == [("Dune", True)] == news(first, ["garden"])
    assert news(first, ["andromeda"]) == []  # not at the Garden yet
    push.mark_notified(db, first["announced"])
    assert push.prepare(db, today=DAY + timedelta(days=1)) == {}

    show(db, dune, "andromeda", 6, 7)
    db.commit()
    later = push.prepare(db, today=DAY + timedelta(days=7))
    assert news(later, ["andromeda"]) == [("Dune", True)]  # out today, for who follows only the Garden
    assert news(later) == [] == news(later, ["garden"])  # they know since a week ago
    push.mark_notified(db, later["announced"])
    assert push.prepare(db, today=DAY + timedelta(days=7)) == {}


def test_a_film_shown_long_ago_at_a_followed_cinema_is_not_out_today(db):
    film(db, "Ritorna", shows={"andromeda": [0], "garden": [-90, 0], "citrigno": [-90]})
    db.commit()
    payload = push.prepare(db, today=DAY)
    assert news(payload, ["garden", "citrigno"]) == [("Ritorna", True)]
    assert news(payload, ["andromeda"]) == [("Ritorna", False)]
    assert news(payload, ["andromeda", "garden"]) == []  # the Citrigno had it three months ago


def test_who_follows_only_a_cinema_gone_from_cnv_gets_everything(db):
    """As in the app, which shows every cinema when none of the ones left is followed."""
    film(db, "Dune")
    film(db, "Resta", told=["garden"], shows={"garden": [0, 1]})
    db.commit()
    payload = push.prepare(db, today=DAY)
    assert news(payload, ["garden"]) == [("Dune", True)]
    assert last_days(payload, ["garden"]) == [("Dune", "2026-11-26")]


def test_the_test_message_reaches_who_has_no_news(db):
    film(db, "Dune", told=["andromeda"], shows={"andromeda": [-7, 0], "garden": [0]})
    db.commit()
    payload = push.prepare(db, test=True, today=DAY)
    assert push.notification_for(push.for_account(payload, set()), {}, "all")[0] == "CNV"
    assert push.notification_for(push.for_account(payload, {"andromeda"}), {}, "all")[0] == "🎬 Esce oggi: Dune"


def test_notification_says_out_today_for_a_single_film():
    payload = {"films": [{"id": 1, "title": "Hope", "today": True}]}
    assert push.notification_for(payload, {"1": "V"}, "v") == ("🎬 Esce oggi: Hope", "Hope")
    assert push.notification_for(payload, {}, "all") == ("🎬 Esce oggi: Hope", "Hope")
    back = {"films": [{"id": 1, "title": "Hope"}]}
    assert push.notification_for(back, {"1": "V"}, "v")[0] == "🎬 In sala: Hope"
    assert push.notification_for(back, {}, "all")[0] == "🎬 Nuovo in sala: Hope"


def test_a_v_film_after_the_tenth_is_announced(db):
    films = [film(db, f"Film {i:02d}", shows={"garden": [-1, 0]}) for i in range(push.MAX_FILMS + 3)]
    db.commit()
    payload = push.for_account(push.prepare(db, today=DAY), set())
    last = films[-1]
    assert push.notification_for(payload, {str(last.id): "V"}, "v") == (f"🎬 In sala: {last.raw_title}", last.raw_title)
    assert len(payload["announced"]) == push.MAX_FILMS + 3  # all of them get marked


def test_the_text_lists_ten_films_and_counts_the_rest(db):
    for i in range(push.MAX_FILMS + 3):
        film(db, f"Film {i:02d}")
    db.commit()
    title, body = push.notification_for(push.for_account(push.prepare(db, today=DAY), set()), {}, "all")
    assert title == f"🎬 {push.MAX_FILMS + 3} film nuovi in sala"
    assert body.count("Film") == push.MAX_FILMS and body.endswith(" e altri 3")


def test_a_v_film_in_its_last_days_after_the_tenth_is_announced(db):
    n = push.MAX_FILMS + 1
    films = [film(db, f"Film {i:02d}", told=["garden"]) for i in range(n)]
    for i in range(n):  # as many stay, so tomorrow's programme counts as published
        film(db, f"Resta {i:02d}", told=["garden"], shows={"garden": [0, 1]})
    db.commit()
    payload = push.for_account(push.prepare(db, today=DAY), set())
    title, _ = push.last_days_notification(payload, {str(films[-1].id): "V"}, True)
    assert title == f"⏳ Ultimo giorno: {films[-1].raw_title}"


# ---------------------------------------------------------------------- Android app (FCM)

NEWS = {"films": [{"id": 1, "title": "Clayface"}, {"id": 2, "title": "Hope"}, {"id": 3, "title": "Dune"}]}


def test_notification_puts_my_v_films_first():
    title, body = push.notification_for(NEWS, {"2": "V", "3": "?"}, "all")
    assert title == "🎬 In sala: Hope"
    assert body == "Hope · e anche: Clayface, Dune"
    title, body = push.notification_for(NEWS, {"2": "V", "1": "V"}, "v")
    assert title == "🎬 In sala 2 film che volevi vedere" and body == "Clayface, Hope"


def test_notification_without_v_films():
    assert push.notification_for(NEWS, {}, "all") == ("🎬 3 film nuovi in sala", "Clayface, Hope, Dune")
    assert push.notification_for({"films": [{"id": 1, "title": "Hope"}]}, {}, "all") == ("🎬 Nuovo in sala: Hope", "Hope")
    assert push.notification_for(NEWS, {"1": "?"}, "v") is None  # only my V, and none of them


def test_notification_needs_to_be_asked_for():
    assert push.notification_for(NEWS, {"2": "V"}, None) is None
    assert push.notification_for(NEWS, {"2": "V"}, "off") is None
    assert push.notification_for(NEWS, {}, "boh") is None
    assert push.notification_for({}, {}, "all") is None
    assert push.notification_for({"title": "CNV", "body": {"it": "prova"}}, {}, "v") == ("CNV", "prova")


def test_notification_text_stays_short():
    many = {"films": [{"id": i, "title": f"Un titolo molto lungo numero {i}"} for i in range(20)]}
    _, body = push.notification_for(many, {}, "all")
    assert len(body) <= push.MAX_BODY and body.endswith("…")


def test_admission_is_the_same_as_the_rules():
    assert push.is_admitted(True)  # anyone with a verified e-mail
    assert not push.is_admitted(False)  # e-mail not confirmed


class FakeFirebase:
    def __init__(self):
        self.docs = {
            "capo": {"votes": {"2": "V"}, "notify": "all"},
            "amico": {"votes": {}, "notify": "v"},  # only V: nothing tonight
            "zitto": {"votes": {"1": "V"}},  # never turned them on
            "nuovo": {"votes": {"3": "V"}, "notify": "all"},
        }
        self.users = {"capo": ("capo@gmail.com", True), "amico": ("amico@example.com", True),
                      "zitto": ("zitto@example.com", True),
                      "nuovo": ("Amico@example.com", False)}
        self.phones = {"capo": [("a1", "tok-vivo"), ("a2", "tok-morto"), ("a3", "")],
                       "nuovo": [("n1", "tok-n")]}
        self.local_releases = {}
        self.languages = {}
        self.sent, self.removed, self.tags = [], [], []
        self.kept, self.broken = {}, True  # "tok-guasto" fails while broken

    def accounts(self):
        return iter(self.docs.items())

    def email_of(self, uid):
        return self.users[uid]

    def devices(self, uid):
        return [(device, token, self.local_releases.get(device, {}), self.languages.get(device, "it")) for device, token in self.phones.get(uid, [])]

    def remove_device(self, uid, device):
        self.removed.append((uid, device))

    def account_ids(self):
        return sorted(set(self.docs) | set(self.phones))

    def user_exists(self, uid):
        return uid in self.users

    def delete_account_data(self, uid):
        self.docs.pop(uid, None)
        self.phones.pop(uid, None)
        self.wiped = [*getattr(self, "wiped", []), uid]

    def send(self, tokens, title, body, tag="cnv-novita"):
        self.sent.append((tokens, title, body))
        self.tags.append(tag)
        outcomes = {"tok-vivo": None, "tok-guasto": "UNAVAILABLE" if self.broken else None}
        return [outcomes.get(t, "gone") for t in tokens]

    def keep_for_later(self, uid, device, tag, notice):
        self.kept[uid, f"k{len(self.kept)}"] = {"device": device, "tag": tag, **notice}

    def kept_for_later(self):
        return [(uid, key, notice) for (uid, key), notice in self.kept.items()]

    def forget_kept(self, uid, key):
        self.kept.pop((uid, key), None)


def test_send_fcm_to_admitted_accounts_that_asked():
    fake = FakeFirebase()
    counts = push.send_fcm(NEWS, fake)
    assert fake.sent == [(["tok-vivo", "tok-morto"], "🎬 In sala: Hope", "Hope · e anche: Clayface, Dune")]
    assert fake.removed == [("capo", "a2")]  # the app was removed from that phone
    assert counts == {"accounts": 1, "phones": 2, "sent": 1, "removed": 1, "errors": 0}


def test_esce_oggi_solo_sul_telefono_senza_avviso_locale():
    fake = FakeFirebase()
    fake.phones["capo"] = [("vecchio", "tok-vivo"), ("nuovo", "tok-altro")]
    fake.local_releases["nuovo"] = {"2": "2026-11-16"}
    payload = {"films": [{"id": 2, "title": "Hope", "today": True}], "today": "2026-11-16"}
    counts = push.send_fcm(payload, fake)
    assert fake.sent == [(["tok-vivo"], "🎬 Esce oggi: Hope", "Hope")]
    assert counts == {"accounts": 1, "phones": 1, "sent": 1, "removed": 0, "errors": 0}


def test_uscita_locale_non_esclude_altre_date_ritorni_e_ultimi_giorni():
    fake = FakeFirebase()
    fake.phones["capo"] = [("nuovo", "tok-vivo")]
    fake.docs["capo"]["lastDays"] = True
    fake.local_releases["nuovo"] = {"1": "2026-11-25", "2": "2026-11-26", "3": "2026-11-26"}
    payload = {
        **LEAVING,
        "films": [
            {"id": 1, "title": "Clayface", "today": True},
            {"id": 2, "title": "Hope", "today": True},
            {"id": 3, "title": "Dune"},
        ],
        "releases": {"1": "2026-11-26", "2": "2026-11-26"},
    }
    push.send_fcm(payload, fake)
    assert fake.sent == [
        (["tok-vivo"], "🎬 2 film nuovi in sala", "Clayface, Dune"),
        (["tok-vivo"], "⏳ Ultimi giorni: Hope", "In sala fino a domani."),
    ]
    fake.sent.clear()
    fake.docs["capo"].update(notify="v", lastDays=False)
    assert push.send_fcm(payload, fake)["sent"] == 0
    assert not fake.sent


def test_le_uscite_locali_non_contano_nemmeno_oltre_i_dieci_titoli():
    day = "2026-11-26"
    n = push.MAX_FILMS + 2
    payload = {
        "films": [{"id": i, "title": f"Film {i}", "today": True} for i in range(n)],
        "releases": {str(i): day for i in range(n)},
    }
    assert push.notification_for(payload, {}, "all", {str(n - 1): day})[1].endswith(" e altri 1")
    assert push.notification_for(payload, {}, "all", {str(i): day for i in range(n)}) is None


def test_una_notifica_fallita_si_rimanda_solo_a_quel_telefono():
    fake = FakeFirebase()
    fake.phones["capo"] = [("a1", "tok-vivo"), ("a2", "tok-guasto")]
    day = date(2026, 11, 26)
    assert push.send_fcm(NEWS, fake, today=day)["errors"] == 1
    fake.sent.clear()
    assert push.send_kept(fake, day) == {"sent": 0, "expired": 0, "errors": 1}  # still down: kept
    fake.broken = False
    fake.sent.clear()
    assert push.send_kept(fake, day) == {"sent": 1, "expired": 0, "errors": 0}
    assert fake.sent == [(["tok-guasto"], "🎬 In sala: Hope", "Hope · e anche: Clayface, Dune")]
    assert push.send_kept(fake, day) == {"sent": 0, "expired": 0, "errors": 0}


def test_due_notifiche_fallite_lo_stesso_giorno_arrivano_tutte_e_due():
    fake = FakeFirebase()
    fake.phones["capo"] = [("a2", "tok-guasto")]
    day = date(2026, 11, 26)
    push.send_fcm(NEWS, fake, today=day)
    push.send_fcm({"films": [{"id": 9, "title": "Dopo"}]}, fake, today=day)
    fake.broken = False
    fake.sent.clear()
    fake.tags.clear()
    assert push.send_kept(fake, day)["sent"] == 2
    assert [title for _, title, _ in fake.sent] == ["🎬 In sala: Hope", "🎬 Nuovo in sala: Dopo"]
    assert len({*fake.tags, "cnv-novita"}) == 3  # none takes the place of another on the screen


def test_una_notifica_fallita_non_arriva_il_giorno_dopo_ne_a_chi_e_uscito():
    day = date(2026, 11, 26)
    for later, phones in ((date(2026, 11, 27), [("a2", "tok-guasto")]), (day, [])):
        fake = FakeFirebase()
        fake.phones["capo"] = [("a2", "tok-guasto")]
        push.send_fcm(NEWS, fake, today=day)
        fake.broken, fake.phones["capo"] = False, phones
        fake.sent.clear()
        assert push.send_kept(fake, later) == {"sent": 0, "expired": 1, "errors": 0}
        assert not fake.sent and not fake.kept


def test_le_notifiche_rimaste_partono_anche_senza_film_nuovi(tmp_path, monkeypatch, capsys):
    fake = FakeFirebase()
    fake.phones["capo"] = [("a2", "tok-guasto")]
    push.send_fcm(NEWS, fake)
    fake.broken = False
    message = tmp_path / "notifica.json"
    message.write_text("{}", encoding="utf-8")
    monkeypatch.setenv("FIREBASE_SERVICE_ACCOUNT", "{}")
    monkeypatch.setattr(push, "FirebaseClient", lambda secret: fake)
    monkeypatch.setattr(sys, "argv", ["app.push", "send", str(message)])
    assert push.main() == 0
    out = capsys.readouterr().out
    assert "1 consegnate" in out and "Nessuna notifica da inviare" in out


def test_cleanup_deletes_only_the_data_of_accounts_that_are_gone():
    fake = FakeFirebase()
    fake.docs["sparito"] = {"votes": {"1": "V"}}  # deleted from the console: the data stayed
    fake.phones["senza-documento"] = [("s1", "tok-s")]  # only a phone left behind
    assert push.cleanup_deleted(fake) == (2, [])
    assert fake.wiped == ["senza-documento", "sparito"]
    assert set(fake.docs) == {"capo", "amico", "zitto", "nuovo"}
    assert push.cleanup_deleted(fake) == (0, [])  # nothing left to do


def test_cleanup_goes_on_after_an_error_without_saying_who(monkeypatch, capsys):
    fake = FakeFirebase()
    for uid in ("a-guasto", "b-guasto", "z-sparito"):
        fake.docs[uid] = {"votes": {"1": "V"}}
    exists, wipe = fake.user_exists, fake.delete_account_data

    def user_exists(uid):
        if uid == "a-guasto":
            raise ConnectionError(f"no answer for {uid}")
        return exists(uid)

    def delete_account_data(uid):
        if uid == "b-guasto":
            raise TimeoutError(f"utenti/{uid}")
        wipe(uid)

    monkeypatch.setattr(fake, "user_exists", user_exists)
    monkeypatch.setattr(fake, "delete_account_data", delete_account_data)
    monkeypatch.setattr(push, "FirebaseClient", lambda _: fake)
    monkeypatch.setenv("FIREBASE_SERVICE_ACCOUNT", "{}")
    monkeypatch.setattr(sys, "argv", ["app.push", "pulizia"])
    assert push.main() == 1  # the step is red: the problem is seen
    assert "z-sparito" not in fake.docs
    assert {"capo", "amico", "a-guasto", "b-guasto"} <= set(fake.docs)
    out = capsys.readouterr().out
    assert "ho cancellato i dati rimasti: 1" in out
    assert "::error::" in out and "ConnectionError" in out and "TimeoutError" in out
    assert "guasto" not in out  # the log is public


def test_cleanup_command_without_firebase_secret(monkeypatch, capsys):
    monkeypatch.delenv("FIREBASE_SERVICE_ACCOUNT", raising=False)
    monkeypatch.setattr(sys, "argv", ["app.push", "pulizia"])
    assert push.main() == 0
    assert "manca il segreto FIREBASE_SERVICE_ACCOUNT" in capsys.readouterr().out


def test_send_fcm_leaves_out_the_cinemas_an_account_does_not_follow():
    fake = FakeFirebase()
    fake.phones = {"capo": [("a1", "tok-vivo")], "amico": [("b1", "tok-vivo")], "zitto": [("c1", "tok-vivo")]}
    votes = {"votes": {"1": "V"}, "notify": "v", "lastDays": True}
    fake.docs = {
        "capo": {**votes, "hiddenCinemas": ["garden"]},
        "amico": {**votes, "hiddenCinemas": ["andromeda"]},
        "zitto": {**votes, "hiddenCinemas": "garden"},  # written badly: all followed
    }
    payload = {
        "today": "2026-11-26",
        "films": [{"id": 1, "title": "Hope", "cinemas": {"andromeda": "2026-11-19", "garden": "2026-11-26"},
                   "new": ["garden"], "told": ["andromeda"]}],
        "last_days": [{"id": 1, "title": "Hope", "cinemas": {"andromeda": "2026-11-27", "garden": None}, "before": []}],
    }
    push.send_fcm(payload, fake, today=DAY)
    assert fake.sent == [
        (["tok-vivo"], "⏳ Ultimi giorni: Hope", "In sala fino a domani."),  # only Andromeda
        (["tok-vivo"], "🎬 Esce oggi: Hope", "Hope"),  # only the Garden
    ]


def test_the_midnight_notice_of_the_phone_counts_for_the_cinemas_of_its_account():
    fake = FakeFirebase()
    fake.phones = {"capo": [("a1", "tok-vivo")]}
    fake.docs = {"capo": {"votes": {}, "notify": "all", "hiddenCinemas": ["andromeda"]}}
    fake.local_releases["a1"] = {"1": "2026-11-26"}
    payload = {"today": "2026-11-26", "films": [{"id": 1, "title": "Hope", "new": ["garden"], "told": ["andromeda"],
                                                "cinemas": {"andromeda": "2026-11-19", "garden": "2026-11-26"}}]}
    push.send_fcm(payload, fake, today=DAY)
    assert fake.sent == []  # the phone already said "esce oggi" at midnight


def test_prepare_command_lists_the_last_days_and_the_check_command_runs(tmp_path, monkeypatch, capsys):
    from sqlalchemy import create_engine
    from sqlalchemy.orm import sessionmaker

    from app.db.models import Base

    engine = create_engine(f"sqlite:///{tmp_path / 'cnv.db'}")
    Base.metadata.create_all(engine)
    make_session = sessionmaker(bind=engine)
    today = date.today()
    with make_session() as db:
        film(db, "Resta", told=["garden"], today=today, shows={"garden": [0, 1, 2]})
        film(db, "Se ne va", told=["garden"], today=today, shows={"garden": [0, 1]})
        db.commit()
    monkeypatch.setattr(push, "SessionLocal", make_session)
    monkeypatch.setattr(push, "init_db", lambda: None)

    monkeypatch.setattr(sys, "argv", ["app.push", "prepare", "--out", str(tmp_path / "notifica.json")])
    assert push.main() == 0
    out = capsys.readouterr().out
    assert "Ultimi giorni: 1 film, da annunciare a chi l'ha chiesto: 1" in out
    assert f"Se ne va: ultimo giorno {today + timedelta(days=1):%d/%m}" in out

    monkeypatch.setattr(sys, "argv", ["app.push", "verifica"])
    assert push.main() == 0
    assert "Nessun ultimo giorno da controllare per ora" in capsys.readouterr().out
    engine.dispose()


def test_send_command_without_firebase_secret(tmp_path, monkeypatch, capsys):
    message = tmp_path / "notifica.json"
    message.write_text(json.dumps(NEWS), encoding="utf-8")
    monkeypatch.delenv("FIREBASE_SERVICE_ACCOUNT", raising=False)
    monkeypatch.setattr(sys, "argv", ["app.push", "send", str(message)])
    assert push.main() == 0
    assert "manca il segreto FIREBASE_SERVICE_ACCOUNT" in capsys.readouterr().out


def _session_with_new_film(tmp_path, monkeypatch):
    from sqlalchemy import create_engine
    from sqlalchemy.orm import sessionmaker

    from app.db.models import Base

    engine = create_engine(f"sqlite:///{tmp_path / 'cnv.db'}")
    Base.metadata.create_all(engine)
    make_session = sessionmaker(bind=engine)
    with make_session() as db:
        new = film(db, "Hope")
        db.commit()
        film_id = new.id
    monkeypatch.setattr(push, "SessionLocal", make_session)
    monkeypatch.setattr(push, "init_db", lambda: None)
    return engine, make_session, [film_id, 1]  # with its cinema


def test_send_command_failure_fails_the_step_and_keeps_films_unmarked(tmp_path, monkeypatch, capsys):
    engine, make_session, hope = _session_with_new_film(tmp_path, monkeypatch)
    message = tmp_path / "notifica.json"
    message.write_text(json.dumps({**NEWS, "announced": [hope]}), encoding="utf-8")
    monkeypatch.setenv("FIREBASE_SERVICE_ACCOUNT", "{non valido")
    monkeypatch.setattr(push, "FirebaseClient", lambda secret: (_ for _ in ()).throw(ValueError("chiave non valida")))
    monkeypatch.setattr(sys, "argv", ["app.push", "send", str(message)])
    assert push.main() == 1
    assert "::error::Notifiche dell'app non inviate (riprovo al prossimo giro): chiave non valida" in capsys.readouterr().out
    with make_session() as db:
        assert db.query(FilmAnnounced).count() == 0  # announced again next time
    engine.dispose()


def test_send_command_marks_the_films_once_sent(tmp_path, monkeypatch, capsys):
    engine, make_session, hope = _session_with_new_film(tmp_path, monkeypatch)
    message = tmp_path / "notifica.json"
    message.write_text(json.dumps({**NEWS, "announced": [hope]}), encoding="utf-8")
    monkeypatch.setenv("FIREBASE_SERVICE_ACCOUNT", "{}")
    monkeypatch.setattr(push, "FirebaseClient", lambda secret: FakeFirebase())
    monkeypatch.setattr(sys, "argv", ["app.push", "send", str(message)])
    assert push.main() == 0
    with make_session() as db:
        assert [[a.film_id, a.cinema_id] for a in db.query(FilmAnnounced)] == [hope]
    engine.dispose()


# ------------------------------------------------------------------ ultimi giorni

LEAVING = {
    "last_days": [{"id": 1, "title": "Clayface", "last_day": "2026-11-26"},
                  {"id": 2, "title": "Hope", "last_day": "2026-11-27"},
                  {"id": 3, "title": "Dune", "last_day": "2026-11-29"}],
    "today": "2026-11-26",
}


def test_last_days_notice_only_for_my_v_films_and_only_if_asked():
    assert push.last_days_notification(LEAVING, {"1": "V"}, True) == ("⏳ Ultimo giorno: Clayface", "Oggi è l'ultimo giorno in sala.")
    assert push.last_days_notification(LEAVING, {"2": "V"}, True) == ("⏳ Ultimi giorni: Hope", "In sala fino a domani.")
    assert push.last_days_notification(LEAVING, {"3": "V"}, True) == ("⏳ Ultimi giorni: Dune", "In sala fino a dom 29/11.")
    assert push.last_days_notification(LEAVING, {"1": "V", "3": "V", "2": "?"}, True) == (
        "⏳ Ultimi giorni per 2 film che volevi vedere", "Clayface (ultimo giorno oggi), Dune (fino a dom 29/11)")
    assert push.last_days_notification(LEAVING, {"1": "V"}, False) is None  # switch off
    assert push.last_days_notification(LEAVING, {"2": "?"}, True) is None  # not a V
    assert push.last_days_notification(NEWS, {"1": "V"}, True) is None  # nothing leaving tonight


def test_a_message_with_only_last_days_is_not_the_test_message():
    assert push.notification_for(LEAVING, {"1": "V"}, "all") is None


def test_send_fcm_sends_the_last_days_apart_to_who_asked():
    fake = FakeFirebase()
    fake.docs["capo"]["lastDays"] = True
    fake.docs["amico"] = {"votes": {"2": "V"}, "notify": "off", "lastDays": True}  # only the last days
    fake.phones["amico"] = [("b1", "tok-vivo")]
    counts = push.send_fcm({**NEWS, **LEAVING}, fake)
    assert fake.sent[:2] == [
        (["tok-vivo", "tok-morto"], "🎬 In sala: Hope", "Hope · e anche: Clayface, Dune"),
        (["tok-vivo"], "⏳ Ultimi giorni: Hope", "In sala fino a domani."),  # the phone that is gone is not tried again
    ]
    assert fake.tags[:2] == ["cnv-novita", "cnv-ultimi-giorni"]
    assert (["tok-vivo"], "⏳ Ultimi giorni: Hope", "In sala fino a domani.") in fake.sent[2:]  # amico
    assert counts["removed"] == 1


def test_prepare_announces_each_leaving_film_once(db):
    film(db, "Resta", told=["garden"], shows={"garden": [0, 1, 2, 3]})
    film(db, "Resta 2", told=["garden"], shows={"garden": [0, 1, 2, 3]})
    film(db, "Resta 3", told=["garden"], shows={"garden": [0, 1, 2, 3]})
    film(db, "Hope", told=["garden"], shows={"garden": [0, 1]})
    film(db, "Clayface", told=["garden"])
    film(db, "Concerto", told=["garden"], is_event=True)
    db.commit()
    payload = push.prepare(db, today=DAY)
    assert last_days(payload) == [("Clayface", "2026-11-26"), ("Hope", "2026-11-27")]
    assert payload["today"] == "2026-11-26"
    assert "films" not in payload
    assert push.prepare(db, today=DAY) == payload  # the night failed: again
    assert push.mark_last_days(db, payload["last_day_batches"]) == 2
    assert push.prepare(db, today=DAY) == {}  # the second run of the night: nothing new


def test_a_film_that_stays_one_more_day_is_not_announced_again_within_a_week(db):
    for n in range(2):
        film(db, f"Resta {n}", told=["garden"], shows={"garden": list(range(12))})
    hope = film(db, "Hope", told=["garden"], shows={"garden": [0, 1]})
    db.commit()
    push.mark_last_days(db, push.prepare(db, today=DAY)["last_day_batches"])
    show(db, hope, "garden", 2)
    db.commit()
    again = push.prepare(db, today=DAY + timedelta(days=1))
    assert last_days(again) == []
    push.mark_last_days(db, again["last_day_batches"])
    show(db, hope, "garden", 9)
    db.commit()
    assert last_days(push.prepare(db, today=DAY + timedelta(days=9))) == [("Hope", "2026-12-05")]


def test_last_days_follow_the_cinemas_of_each_account(db):
    """It leaves the Garden on day 1 and Andromeda on day 8: who follows both is told for day 8."""
    for slug in ("garden", "andromeda"):
        for n in range(2):
            film(db, f"Resta {slug} {n}", told=[slug], shows={slug: list(range(12))})
    hope = film(db, "Hope", told=["garden", "andromeda"], shows={"garden": [0, 1], "andromeda": list(range(12))})
    db.commit()
    first = push.prepare(db, today=DAY)
    assert last_days(first, ["andromeda"]) == [("Hope", "2026-11-27")]
    assert last_days(first) == [] == last_days(first, ["garden"])
    push.mark_last_days(db, first["last_day_batches"])

    for s in list(hope.showtimes):  # Andromeda now publishes days without it
        if s.date > DAY + timedelta(days=8):
            db.delete(s)
    db.commit()
    db.expire_all()
    later = push.prepare(db, today=DAY + timedelta(days=5))
    assert last_days(later) == [("Hope", "2026-12-04")] == last_days(later, ["garden"])
    assert last_days(later, ["andromeda"]) == []  # over there, for them


def test_last_days_when_the_other_cinema_just_stops_showing_it(db):
    """Andromeda's last day is known first; the Garden drops the film from its new programme."""
    for slug in ("garden", "andromeda"):
        for n in range(2):
            film(db, f"Resta {slug} {n}", told=[slug], shows={slug: [0, 1, 2, 3, 4, 5]})
    film(db, "Hope", told=["garden", "andromeda"], shows={"garden": [0, 5], "andromeda": [0, 1, 2, 3]})
    db.commit()
    first = push.prepare(db, today=DAY)
    assert last_days(first, ["garden"]) == [("Hope", "2026-11-29")]
    assert last_days(first) == []  # the Garden still has it on its last published day
    push.mark_last_days(db, first["last_day_batches"])

    garden = at(db, "garden")
    hope = db.query(Film).filter_by(raw_title="Hope").one()
    for s in list(hope.showtimes):
        if s.cinema_id == garden.id and s.date > DAY:
            db.delete(s)
    db.commit()
    db.expire_all()
    later = push.prepare(db, today=DAY + timedelta(days=1))
    assert last_days(later) == [("Hope", "2026-11-29")]
    assert last_days(later, ["garden"]) == []  # already told


def test_send_command_marks_the_last_days_once_sent(tmp_path, monkeypatch, capsys):
    engine, make_session, hope = _session_with_new_film(tmp_path, monkeypatch)
    with make_session() as db:
        db.add(LeavingGuess(film_id=hope[0], cinema_id=hope[1], batch=7, last_day=date(2026, 11, 27), found_on=DAY))
        db.commit()
    message = tmp_path / "notifica.json"
    message.write_text(json.dumps({**LEAVING, "last_day_batches": [7]}), encoding="utf-8")
    monkeypatch.setenv("FIREBASE_SERVICE_ACCOUNT", "{}")
    monkeypatch.setattr(push, "FirebaseClient", lambda secret: FakeFirebase())
    monkeypatch.setattr(sys, "argv", ["app.push", "send", str(message)])
    assert push.main() == 0
    assert "Ultimi giorni segnati come annunciati: 1" in capsys.readouterr().out
    with make_session() as db:
        assert db.query(LeavingGuess).one().notified is True
    engine.dispose()


def test_send_command_without_secret_still_marks_the_films(tmp_path, monkeypatch, capsys):
    engine, make_session, hope = _session_with_new_film(tmp_path, monkeypatch)
    message = tmp_path / "notifica.json"
    message.write_text(json.dumps({**NEWS, "announced": [hope]}), encoding="utf-8")
    monkeypatch.delenv("FIREBASE_SERVICE_ACCOUNT", raising=False)
    monkeypatch.setattr(sys, "argv", ["app.push", "send", str(message)])
    assert push.main() == 0  # turning notifications on later must not bring old news
    with make_session() as db:
        assert [[a.film_id, a.cinema_id] for a in db.query(FilmAnnounced)] == [hope]
    engine.dispose()


def test_the_words_follow_the_language_of_the_phone():
    assert push.notification_for(NEWS, {"2": "V", "3": "?"}, "all", language="en")[1] == "Hope · and also: Clayface, Dune"
    assert push.notification_for(NEWS, {"2": "V", "1": "V"}, "v", language="en")[0] == "🎬 2 films you wanted to see are in cinemas"
    # A language without words here, or a phone registered before there were others: Italian
    assert push.notification_for(NEWS, {"2": "V"}, "v", language="fr") == push.notification_for(NEWS, {"2": "V"}, "v")
    leaving = {"today": "2026-11-20", "last_days": [{"id": 2, "title": "Hope", "last_day": "2026-11-23"}]}
    assert push.last_days_notification(leaving, {"2": "V"}, True, "en") == ("⏳ Last days: Hope", "In cinemas until Mon 23/11.")


def test_two_phones_of_an_account_each_in_its_language():
    client = FakeFirebase()
    client.phones["capo"] = [("a1", "tok-vivo"), ("a2", "tok-inglese")]
    client.languages["a2"] = "en"
    push.send_fcm(NEWS, client)
    titles = {tokens[0]: title for tokens, title, _ in client.sent}
    assert titles == {"tok-vivo": "🎬 In sala: Hope", "tok-inglese": "🎬 In cinemas: Hope"}


def test_every_language_of_the_app_has_its_notifications():
    from pathlib import Path

    from app.services.words import WORDS

    texts = Path(__file__).parent.parent / "mobile" / "lib" / "l10n"
    assert {p.stem.removeprefix("app_") for p in texts.glob("app_*.arb")} == set(WORDS)


# ------------------------------------------------------------------ il client vero, con Firebase finto


def _client(monkeypatch, phones=()):
    """FirebaseClient without the library, which is installed only on GitHub."""
    calls = []

    class Gone(Exception):
        pass

    def send_each(messages, app):
        if len(messages) > 500:
            raise ValueError("messages must not contain more than 500 elements.")
        calls.append(len(messages))
        return SimpleNamespace(responses=[SimpleNamespace(exception=Gone() if m.token == "via" else None) for m in messages])

    messaging = SimpleNamespace(
        Message=SimpleNamespace, Notification=SimpleNamespace, AndroidConfig=SimpleNamespace,
        AndroidNotification=SimpleNamespace, send_each=send_each, UnregisteredError=Gone, SenderIdMismatchError=Gone)
    exceptions = SimpleNamespace(InvalidArgumentError=Gone)
    monkeypatch.setitem(sys.modules, "firebase_admin", SimpleNamespace(messaging=messaging, exceptions=exceptions))

    class Query:
        def __init__(self, rows):
            self.rows = rows

        def order_by(self, field, direction):
            return Query(sorted(self.rows, key=lambda r: r[1][field], reverse=direction == "DESCENDING"))

        def limit(self, count):
            return Query(self.rows[:count])

        def stream(self):
            return [SimpleNamespace(id=name, to_dict=lambda row=row: row) for name, row in self.rows]

    client = object.__new__(fcm.FirebaseClient)
    client._app, client._db = None, SimpleNamespace(collection=lambda path: Query(list(phones)))
    return client, calls


def test_more_than_500_phones_are_sent_in_groups(monkeypatch):
    client, calls = _client(monkeypatch)
    tokens = [f"tok-{i}" for i in range(1201)]
    tokens[700] = "via"
    outcomes = client.send(tokens, "Titolo", "Testo")
    assert calls == [500, 500, 201]
    assert len(outcomes) == 1201 and [i for i, o in enumerate(outcomes) if o] == [700]  # each answer to its phone
    assert client.send([], "Titolo", "Testo") == []


def test_only_the_latest_phones_of_an_account_count(monkeypatch):
    phones = [(f"telefono-{i}", {"token": f"tok-{i}", "updated": i}) for i in range(50)]
    client, _ = _client(monkeypatch, phones)
    assert [name for name, *_ in client.devices("amico")] == [f"telefono-{i}" for i in range(49, 29, -1)]
