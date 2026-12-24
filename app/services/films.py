"""The films of the database, found or made from the title a cinema writes."""

from __future__ import annotations

from datetime import date, datetime, timezone

from sqlalchemy import func
from sqlalchemy.orm import Session

from app.db.models import Film, FilmAlias, FilmMerge
from app.scrapers.base import clean_title
from app.services.titles import normalize_title


def find_film(db: Session, norm: str) -> Film | None:
    """Find a film by normalized title, following aliases left by merged duplicates."""
    film = db.query(Film).filter_by(normalized_title=norm).first()
    if film is None:
        alias = db.query(FilmAlias).filter_by(normalized_title=norm).first()
        film = alias.film if alias else None
    return film


def new_film_id(db: Session) -> int:
    """Id for a new film, never the id of a merged (deleted) one.

    SQLite would reuse the highest id after a merge deleted that film, and a vote kept
    on the phone for the deleted copy would land on an unrelated new film.
    """
    last_film = db.query(func.max(Film.id)).scalar() or 0
    last_merged = db.query(func.max(FilmMerge.old_id)).scalar() or 0
    return max(last_film, last_merged) + 1


def get_or_create_film(db: Session, raw_title: str, today: date | None = None) -> tuple[Film, bool]:
    cleaned = clean_title(raw_title, reference_date=today)
    norm = normalize_title(cleaned or raw_title)
    film = find_film(db, norm)
    now = datetime.now(timezone.utc)
    if film is None:
        film = Film(
            id=new_film_id(db),
            raw_title=cleaned or raw_title,
            normalized_title=norm,
            status="in_uscita",
            first_seen=now,
            last_seen=now,
            last_seen_date=today,
            consecutive_missing_days=0,
        )
        db.add(film)
        db.flush()
        return film, True
    else:
        film.last_seen = now
        if today and (film.last_seen_date is None or today > film.last_seen_date):
            film.last_seen_date = today
        return film, False
