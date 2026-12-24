"""Two films of the database that are the same one: merged, with their shows, votes and titles."""

from __future__ import annotations

from datetime import date, datetime, timezone
import logging

from sqlalchemy.orm import Session

from app.db.models import ComingSoon, DailySnapshot, Film, FilmAlias, FilmAnnounced, FilmMerge, LeavingGuess, Showtime
from app.services.tmdb_search import (
    STATUS_MANUAL,
    STATUS_MATCHED,
    STATUS_NOT_FOUND,
    STATUS_REVIEW,
    MatchReport,
    build_search_query,
    comparable,
)

logger = logging.getLogger(__name__)


def _utc_naive(value: datetime | None) -> datetime | None:
    """UTC timestamps without tzinfo, as SQLite returns them: freshly created rows carry tzinfo."""
    if value is not None and value.tzinfo is not None:
        return value.astimezone(timezone.utc).replace(tzinfo=None)
    return value


def _latest(a: datetime | None, b: datetime | None) -> datetime | None:
    values = [v for v in (_utc_naive(a), _utc_naive(b)) if v is not None]
    return max(values, default=None)


def _earliest(a: datetime | None, b: datetime | None) -> datetime | None:
    values = [v for v in (_utc_naive(a), _utc_naive(b)) if v is not None]
    return min(values, default=None)


def merge_films(db: Session, survivor: Film, other: Film) -> None:
    """Move everything from ``other`` into ``survivor`` and delete ``other``.

    Showtimes and daily snapshots are moved (duplicates collapsed), and other's titles become aliases of survivor so future scrapes land on it.
    """
    db.flush()

    survivor_shows = {
        (s.cinema_id, s.date, s.time, s.sala): s for s in db.query(Showtime).filter_by(film_id=survivor.id)
    }
    for show in db.query(Showtime).filter_by(film_id=other.id).all():
        twin = survivor_shows.get((show.cinema_id, show.date, show.time, show.sala))
        if twin is not None:
            twin.last_seen = _latest(twin.last_seen, show.last_seen)
            db.delete(show)
        else:
            show.film_id = survivor.id

    survivor_coming = {
        (c.cinema_id, c.source): c for c in db.query(ComingSoon).filter_by(film_id=survivor.id)
    }
    for entry in db.query(ComingSoon).filter_by(film_id=other.id).all():
        twin = survivor_coming.get((entry.cinema_id, entry.source))
        if twin is not None:
            dates = [d for d in (twin.release_date, entry.release_date) if d]
            twin.release_date = min(dates) if dates else None
            twin.last_seen = _latest(twin.last_seen, entry.last_seen)
            db.delete(entry)
        else:
            entry.film_id = survivor.id

    survivor_snaps = {
        (s.sync_date, s.cinema_id): s for s in db.query(DailySnapshot).filter_by(film_id=survivor.id)
    }
    for snap in db.query(DailySnapshot).filter_by(film_id=other.id).all():
        twin = survivor_snaps.get((snap.sync_date, snap.cinema_id))
        if twin is not None:
            twin.showtimes_count += snap.showtimes_count
            db.delete(snap)
        else:
            snap.film_id = survivor.id

    # What the phones were told of either copy
    told = {cinema_id for (cinema_id,) in db.query(FilmAnnounced.cinema_id).filter_by(film_id=survivor.id)}
    for row in db.query(FilmAnnounced).filter_by(film_id=other.id).all():
        if row.cinema_id in told:
            db.delete(row)
        else:
            row.film_id = survivor.id
    for guess in db.query(LeavingGuess).filter_by(film_id=other.id).all():
        guess.film_id = survivor.id

    # Aliases: other's own title plus any alias it already had
    alias_titles = {other.normalized_title} | {a.normalized_title for a in other.aliases}
    alias_titles.discard(survivor.normalized_title)
    for alias in list(other.aliases):
        db.delete(alias)
    db.flush()
    for title in alias_titles:
        existing = db.query(FilmAlias).filter_by(normalized_title=title).first()
        if existing:
            existing.film_id = survivor.id
        else:
            db.add(FilmAlias(normalized_title=title, film_id=survivor.id))

    # Film fields
    survivor.first_seen = _earliest(survivor.first_seen, other.first_seen)
    survivor.last_seen = _latest(survivor.last_seen, other.last_seen)
    if other.last_seen_date and (survivor.last_seen_date is None or other.last_seen_date > survivor.last_seen_date):
        survivor.last_seen_date = other.last_seen_date
    survivor.last_announced_date = max(
        (d for d in (survivor.last_announced_date, other.last_announced_date) if d), default=None
    )
    # Only an event if both copies were events: a regular run must not get the short threshold
    survivor.is_event = survivor.is_event and other.is_event
    if survivor.status != "uscito" or other.status != "uscito":
        # Still programmed somewhere: the sync recomputes the status right after
        survivor.left_theaters_date = None
    if other.status == "in_sala" and survivor.status != "in_sala":
        survivor.status = "in_sala"

    # Remember the merge, also for films merged earlier into ``other``: the phone moves
    # votes given to a deleted copy onto the survivor
    for earlier in db.query(FilmMerge).filter_by(new_id=other.id):
        earlier.new_id = survivor.id
    db.add(FilmMerge(old_id=other.id, new_id=survivor.id))

    db.flush()
    db.expire(other)
    db.expire(survivor, ["showtimes", "snapshots", "aliases", "coming_soon", "announced", "leaving"])
    db.delete(other)
    db.flush()


def _one_letter_apart(a: str, b: str) -> bool:
    """One letter missing, added or changed."""
    if a == b or abs(len(a) - len(b)) > 1:
        return False
    if len(a) > len(b):
        a, b = b, a
    start = next((i for i, (x, y) in enumerate(zip(a, b)) if x != y), len(a))
    return a[start:] == b[start + 1 :] or a[start + 1 :] == b[start + 1 :]


def _is_typo(a: str, b: str) -> bool:
    """"jumanji open word" and "jumanji open world": one long word has a letter missing or added.

    A changed letter is not enough ("a roma" / "a como", "marta" / "marco"), and neither are
    numbers and sequels ("ii" / "iii"): those are different films.
    """
    x, y = a.split(), b.split()
    if len(x) != len(y) or len(x) < 3:
        return False
    different = [(v, w) for v, w in zip(x, y) if v != w]
    if len(different) != 1:
        return False
    v, w = different[0]
    return min(len(v), len(w)) >= 4 and len(v) != len(w) and (v + w).isalpha() and _one_letter_apart(v, w)


def merge_same_titles(db: Session, today: date, report: MatchReport) -> int:
    """Merge the films TMDB did not confirm into a current film with the same title.

    A cinema that writes "JUMANJI: OPEN WORD", or adds the original title in brackets, would
    otherwise make a second film with its own shows and votes. Only one possible film, sure
    on TMDB and not gone from theaters, is accepted. Returns how many were merged.
    """
    active = db.query(Film).filter(Film.status != "uscito").order_by(Film.id).all()
    sure = [f for f in active if f.tmdb_id and f.tmdb_match_status in (STATUS_MATCHED, STATUS_MANUAL)]
    unsure = [f for f in active if f.tmdb_match_status in (STATUS_NOT_FOUND, STATUS_REVIEW)]

    def names(film: Film) -> set[str]:
        found = set(build_search_query(film.raw_title, reference_date=today).compare_titles)
        if film.tmdb_title and film.tmdb_match_status != STATUS_REVIEW:  # a suggestion is not its title
            found.add(comparable(film.tmdb_title))
        return found - {""}

    names_by_id = {f.id: names(f) for f in sure}
    merged = 0
    for film in unsure:
        mine = names(film)
        twins = [f for f in sure if mine & names_by_id[f.id]]
        if not twins:
            twins = [f for f in sure if any(_is_typo(a, b) for a in mine for b in names_by_id[f.id])]
        if len(twins) != 1:
            continue
        twin, old_id, old_title = twins[0], film.id, film.raw_title
        logger.info("Stesso film con due titoli: %s -> %s", old_title, twin.raw_title)
        for films in (report.to_review, report.not_found):
            if film in films:
                films.remove(film)
        merge_films(db, twin, film)
        db.flush()
        report.merges = {gone: twin.id if kept == old_id else kept for gone, kept in report.merges.items()}
        report.merges[old_id] = twin.id
        report.merged_titles.append((old_title, twin.raw_title))
        merged += 1
    return merged
