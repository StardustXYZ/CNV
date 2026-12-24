"""Films in their last days: a cinema has published later days, and they are not there.

Each cinema publishes its programme a few days ahead (2 to 4, with some presales much
further). A cinema's programme counts as published up to the last day that has at least
half of today's films: later days only hold presales. A film whose shows at a cinema
stop before that day has been left out of the days already published: it is leaving.

The guess is kept for each cinema. A film is in its last days for an account when it is
leaving every cinema that the account follows and that still shows it; its last day is the
latest of those (app/services/news.py). Events are left out (they last a few days by nature).
"""

from __future__ import annotations

from collections import defaultdict
from dataclasses import dataclass
from datetime import date

from sqlalchemy import func
from sqlalchemy.orm import Session

from app.db.models import Cinema, Film, LeavingGuess, Showtime


@dataclass
class LeavingFilm:
    """A film leaving at least one cinema."""

    film: Film
    days: dict[str, date | None]  # cinemas (slugs) that still show it -> last day, None where it stays
    batch: int = 0  # how this picture was kept (LeavingGuess.batch)
    notified: bool = False

    @property
    def first_to_go(self) -> date:
        return min(d for d in self.days.values() if d)


def published_until(days_by_film: dict[int, set[date]], today: date) -> date | None:
    """The last day a cinema has really published (None: it shows nothing today)."""
    today_films = sum(1 for days in days_by_film.values() if today in days)
    if not today_films:
        return None
    films_on: dict[date, int] = defaultdict(int)
    for days in days_by_film.values():
        for d in days:
            films_on[d] += 1
    return max(d for d, n in films_on.items() if d >= today and 2 * n >= today_films)


def leaving_films(db: Session, today: date) -> list[LeavingFilm]:
    """The films leaving at least one cinema, the soonest to leave first."""
    days: dict[int, dict[int, set[date]]] = defaultdict(lambda: defaultdict(set))  # cinema -> film -> days
    for film_id, cinema_id, day in db.query(Showtime.film_id, Showtime.cinema_id, Showtime.date).filter(
        Showtime.date >= today
    ):
        days[cinema_id][film_id].add(day)

    slugs = {c.id: c.slug for c in db.query(Cinema)}
    pictures: dict[int, dict[str, date | None]] = defaultdict(dict)
    for cinema_id, by_film in days.items():
        until = published_until(by_film, today)
        for film_id, film_days in by_film.items():
            last = max(film_days)
            # None: still there on the last published day, or no way to tell
            pictures[film_id][slugs[cinema_id]] = last if until is not None and last < until else None

    leaving = [film_id for film_id, picture in pictures.items() if any(picture.values())]
    films = db.query(Film).filter(Film.id.in_(leaving), Film.status == "in_sala", Film.is_event.is_(False))
    found = [LeavingFilm(f, pictures[f.id]) for f in films]
    return sorted(found, key=lambda lf: (lf.first_to_go, lf.film.raw_title.lower()))


def record_leaving(db: Session, today: date) -> list[LeavingFilm]:
    """Find the films leaving some cinema and keep each picture that changed (for the check and
    the notices)."""
    found = leaving_films(db, today)
    ids = {c.slug: c.id for c in db.query(Cinema)}
    next_batch = (db.query(func.max(LeavingGuess.batch)).scalar() or 0) + 1
    for lf in found:
        known = past_pictures(lf.film)
        if known and known[0].days == lf.days:
            lf.batch, lf.notified = known[0].batch, known[0].notified
            continue
        lf.batch = next_batch
        next_batch += 1
        db.add_all([
            LeavingGuess(film_id=lf.film.id, cinema_id=ids[slug], batch=lf.batch, found_on=today, last_day=last)
            for slug, last in lf.days.items()
        ])
    db.commit()
    return found


@dataclass
class PastPicture:
    batch: int
    found_on: date
    notified: bool
    days: dict[str, date | None]


def past_pictures(film: Film) -> list[PastPicture]:
    """What was kept of the film, the latest first."""
    pictures: dict[int, PastPicture] = {}
    for g in film.leaving:
        picture = pictures.setdefault(g.batch, PastPicture(g.batch, g.found_on, g.notified, {}))
        picture.days[g.cinema.slug] = g.last_day
    return sorted(pictures.values(), key=lambda p: p.batch, reverse=True)


@dataclass
class GuessCheck:
    title: str
    cinema: str
    found_on: date
    last_day: date
    real_last_day: date | None  # the last show it really had there (None: none at all)

    @property
    def right(self) -> bool:
        return self.real_last_day is not None and self.real_last_day <= self.last_day


def check_guesses(db: Session, today: date) -> list[GuessCheck]:
    """The guesses whose last day is over, compared with the shows the film really had at that
    cinema. The same guess in more pictures counts once, from the first day."""
    checks: dict[tuple, GuessCheck] = {}
    guesses = db.query(LeavingGuess).filter(LeavingGuess.last_day < today)
    for guess in guesses.order_by(LeavingGuess.found_on, LeavingGuess.id):
        film = guess.film
        key = (film.id, guess.cinema_id, guess.last_day)
        if key in checks:
            continue
        shows = [s.date for s in film.showtimes if s.cinema_id == guess.cinema_id and s.date >= guess.found_on]
        title = film.tmdb_title if film.is_tmdb_confirmed and film.tmdb_title else film.raw_title
        checks[key] = GuessCheck(title, guess.cinema.name, guess.found_on, guess.last_day, max(shows, default=None))
    return list(checks.values())
