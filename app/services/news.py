"""What the notifications say: the films arrived and those about to leave, for each account."""

from __future__ import annotations

from datetime import date, timedelta

from sqlalchemy.orm import Session

from app.db.models import Cinema, Film, FilmAnnounced, LeavingGuess
from app.services.film_status import showing_at
from app.services.last_days import LeavingFilm, past_pictures, record_leaving
from app.services.words import DEFAULT, WORDS, words_for

MAX_FILMS = 10  # titles in the text of a notification; the rest is counted ("e altri 3")

MAX_BODY = 300

LAST_DAYS_REPEAT = timedelta(days=7)  # a film announced as leaving is not announced again within a week

MODES = ("all", "v", "off")  # utenti/{uid}.notify: every new film, only my V ones, none


def title_of(film: Film) -> str:
    return film.tmdb_title if film.is_tmdb_confirmed and film.tmdb_title else film.raw_title


def _arrivals(db: Session, today: date) -> tuple[list[dict], list[list[int]]]:
    """The films that reached a cinema where they were not announced yet: the part of the
    message about them, and the (film, cinema) pairs to mark once it is sent."""
    slugs = {c.id: c.slug for c in db.query(Cinema)}
    films, pairs = [], []
    for film in sorted(db.query(Film).filter(Film.status == "in_sala"), key=lambda f: title_of(f).lower()):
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
            "title": title_of(film),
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
            "title": title_of(lf.film),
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
        payload.update(title="CNV", body={lang: w.test for lang, w in WORDS.items()})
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


def _join(titles: list[str]) -> str:
    return ", ".join(titles)


def notification_for(
    payload: dict, votes: dict, mode: str | None, local_releases: dict | None = None, language: str = DEFAULT
) -> tuple[str, str] | None:
    """Title and text for one account, or None when it gets nothing.

    The films it marked V come first; with "only my V" (mode "v") the others are left out.
    ``language`` is the one of the phone.
    """
    mode = mode if mode in MODES else "off"  # nobody gets notifications without asking
    if mode == "off" or not payload:
        return None
    # The test message, for who has no news
    test = None
    if "body" in payload:
        body = payload["body"]  # one text for each language
        test = (payload.get("title", "CNV"), body.get(language, body[DEFAULT]))
    w = words_for(language)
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
    rest = (w.and_others if listed else w.others).format(n=more) if more else ""
    out_today = {f["title"] for f in films if f.get("today")}

    def one(title: str, new: bool) -> str:
        return (w.out_today if title in out_today else w.new if new else w.showing).format(title=title)

    if wanted:
        title = one(wanted[0], new=False) if len(wanted) == 1 else w.showing_wanted.format(n=len(wanted))
        body = _join(wanted)
        if mode == "all" and others:
            body += f"{w.also}{_join(listed)}{rest}"
    elif mode == "v":
        return test
    else:
        title = one(others[0], new=True) if len(films) == 1 else w.new_films.format(n=len(films))
        body = _join(listed) + rest
    if len(body) > MAX_BODY:
        body = body[: MAX_BODY - 1].rstrip(", ") + "…"
    return title, body


def last_days_notification(payload: dict, votes: dict, wanted: bool, language: str = DEFAULT) -> tuple[str, str] | None:
    """Title and text of the "ultimi giorni" notice for one account (only its V films), or None."""
    films = [f for f in payload.get("last_days") or [] if votes.get(str(f["id"])) == "V"]
    if not wanted or not films:
        return None
    today = date.fromisoformat(payload.get("today") or date.today().isoformat())
    w = words_for(language)

    def until(f: dict) -> str:
        day = date.fromisoformat(f["last_day"])
        if day <= today:
            return w.last_day_today
        if day == today + timedelta(days=1):
            return w.until_tomorrow
        return w.until.format(day=f"{w.weekdays[day.weekday()]} {day.day}/{day.month}")

    if len(films) == 1:
        f = films[0]
        last = date.fromisoformat(f["last_day"]) <= today
        title = (w.last_day if last else w.last_days).format(title=f["title"])
        body = w.last_day_text if last else w.last_days_text.format(until=until(f))
    else:
        title = w.last_days_films.format(n=len(films))
        body = ", ".join(f"{f['title']} ({until(f)})" for f in films)
    if len(body) > MAX_BODY:
        body = body[: MAX_BODY - 1].rstrip(", ") + "…"
    return title, body
