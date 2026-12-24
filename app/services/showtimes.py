"""The shows read today: saved, with the cancelled ones taken off, and the daily snapshots."""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date, datetime, timedelta
import logging
import re

from sqlalchemy.orm import Session

from app.db.models import Cinema, DailySnapshot, Film, Showtime
from app.scrapers.base import ShowtimeData, clean_title
from app.services.coming_soon import is_placeholder_title
from app.services.film_status import SyncChange, has_event_keyword
from app.services.films import find_film, get_or_create_film
from app.services.schedule import show_datetime
from app.services.titles import normalize_title

logger = logging.getLogger(__name__)


def _is_placeholder_show(raw_title: str, cleaned: str) -> bool:
    """Like is_placeholder_title, for a show: "PRIMA VISIONE - DUNE" is Dune with a label in front."""
    if not cleaned:
        return True
    after_label, labels = re.subn(r"^\s*#?\s*prima visione\b[\s:–—-]*", "", raw_title, flags=re.IGNORECASE)
    if labels and after_label.strip().isdigit():  # "PRIMA VISIONE 2"; without the label "1917" is a film
        return True
    return is_placeholder_title(after_label)


def _remove_cancelled_showtimes(db: Session, cinema_id: int, listed_ids: set[int], local_now: datetime) -> int:
    """Delete this cinema's shows that have not started yet and are no longer on its site.

    Called only after a successful scrape of the cinema: a show missing from the page was
    cancelled or moved (another time or sala). Shows already started stay as history.
    """
    removed = 0
    candidates = db.query(Showtime).filter(Showtime.cinema_id == cinema_id, Showtime.date >= local_now.date())
    for show in candidates.all():
        if show.id not in listed_ids and show_datetime(show.date, show.time) >= local_now:
            db.delete(show)
            removed += 1
    return removed


@dataclass
class StoredShows:
    """What storing the day's shows produced."""

    seen_film_ids: set[int]
    cinema_films: dict[int, dict[int, int]]  # cinema id -> film id -> number of shows today
    new_films: list[Film]
    changes: list[SyncChange]
    processed: int
    removed: int


def store_showtimes(
    db: Session,
    scraped_data: dict[str, list[ShowtimeData]],
    cinema_map: dict[str, Cinema],
    today: date,
    now: datetime,
    local_now: datetime,
) -> StoredShows:
    """Create or refresh the shows read today, and drop those the cinemas took off."""
    seen_film_ids_today: set[int] = set()
    cinema_films_today: dict[int, dict[int, int]] = {}
    new_films: list[Film] = []
    status_changes: list[SyncChange] = []
    total_showtimes_processed = 0
    showtimes_removed = 0

    for slug, items in scraped_data.items():
        cinema = cinema_map[slug]
        if cinema.id not in cinema_films_today:
            cinema_films_today[cinema.id] = {}
        listed_shows: list[Showtime] = []  # shows on the cinema's page right now

        for item in items:
            cleaned = clean_title(item.raw_title, reference_date=today)
            if _is_placeholder_show(item.raw_title, cleaned):
                logger.debug("Scartato segnaposto '%s' al cinema %s", item.raw_title, slug)
                continue

            # Purge eventuali spettacoli salvati in precedenza prima di release_from.
            # Solo per questo cinema: la data "DAL ..." scritta da un cinema non vale per gli
            # altri (es. un'anteprima del 15/12 altrove deve restare).
            if cleaned.release_from:
                f_existing = find_film(db, normalize_title(cleaned))
                if f_existing:
                    early = db.query(Showtime).filter(
                        Showtime.film_id == f_existing.id,
                        Showtime.cinema_id == cinema.id,
                        Showtime.date >= local_now.date() - timedelta(days=1),
                        Showtime.date < cleaned.release_from,
                    )
                    for show in early:
                        # Quelli già iniziati (un'anteprima) ci sono stati davvero
                        if show_datetime(show.date, show.time) >= local_now:
                            db.delete(show)
                    db.flush()

            # Scarta spettacoli precedenti a release_from
            if cleaned.release_from and item.date < cleaned.release_from:
                logger.debug(
                    "Scartato spettacolo di '%s' al cinema %s del %s (inferiore a release_from: %s)",
                    item.raw_title,
                    slug,
                    item.date,
                    cleaned.release_from,
                )
                continue

            film, is_new = get_or_create_film(db, item.raw_title, today=today)

            if is_new:
                new_films.append(film)
                status_changes.append(
                    SyncChange(
                        film_id=film.id,
                        title=film.raw_title,
                        change_type="new_film",
                        new_status="in_uscita",
                        details="Nuovo film inserito nel database",
                    )
                )

            # Tags of this screening. An event written only in the title ("EVENTO 8 ...")
            # becomes a tag too: whether the film is an event is decided from its shows.
            show_tags = [t for t in item.tags if t]
            if has_event_keyword(item.raw_title) and not any(has_event_keyword(t) for t in show_tags):
                show_tags.append("EVENTO")

            # Upsert showtime
            existing_show = (
                db.query(Showtime)
                .filter_by(
                    film_id=film.id,
                    cinema_id=cinema.id,
                    date=item.date,
                    time=item.time,
                    sala=item.sala,
                )
                .first()
            )
            if existing_show:
                existing_show.last_seen = now
                existing_show.tags = ",".join(show_tags) or None
                if item.source_url:
                    existing_show.source_url = item.source_url
                existing_show.booking_url = item.booking_url or None
                listed_shows.append(existing_show)
            else:
                new_show = Showtime(
                    film_id=film.id,
                    cinema_id=cinema.id,
                    date=item.date,
                    time=item.time,
                    sala=item.sala,
                    tags=",".join(show_tags) or None,
                    source_url=item.source_url,
                    booking_url=item.booking_url or None,
                    last_seen=now,
                    scraped_at=now,
                )
                db.add(new_show)
                listed_shows.append(new_show)

            total_showtimes_processed += 1
            seen_film_ids_today.add(film.id)
            cinema_films_today[cinema.id][film.id] = cinema_films_today[cinema.id].get(film.id, 0) + 1

        db.flush()
        showtimes_removed += _remove_cancelled_showtimes(
            db, cinema.id, {show.id for show in listed_shows}, local_now
        )
    db.flush()
    return StoredShows(
        seen_film_ids=seen_film_ids_today,
        cinema_films=cinema_films_today,
        new_films=new_films,
        changes=status_changes,
        processed=total_showtimes_processed,
        removed=showtimes_removed,
    )


def record_snapshots(
    db: Session, cinema_films_today: dict[int, dict[int, int]], today: date, now: datetime
) -> tuple[int, int]:
    """Daily snapshots of what each cinema shows. Returns how many were created and updated."""
    snapshots_created = 0
    snapshots_updated = 0
    for cinema_id, film_counts in cinema_films_today.items():
        # Remove stale snapshots for today where the film is no longer present
        existing_snaps = (
            db.query(DailySnapshot)
            .filter_by(sync_date=today, cinema_id=cinema_id)
            .all()
        )
        for snap in existing_snaps:
            if snap.film_id not in film_counts:
                db.delete(snap)

        for film_id, count in film_counts.items():
            existing_snap = (
                db.query(DailySnapshot)
                .filter_by(sync_date=today, cinema_id=cinema_id, film_id=film_id)
                .first()
            )
            if existing_snap:
                if existing_snap.showtimes_count != count:
                    existing_snap.showtimes_count = count
                snapshots_updated += 1
            else:
                db.add(
                    DailySnapshot(
                        sync_date=today,
                        cinema_id=cinema_id,
                        film_id=film_id,
                        showtimes_count=count,
                        created_at=now,
                    )
                )
                snapshots_created += 1
    db.flush()
    return snapshots_created, snapshots_updated
