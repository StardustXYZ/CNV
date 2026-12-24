"""TMDB matching – links each film to a TMDB id and merges duplicates sharing the same id.

Flow for every film not yet checked:
  1. build_search_query() strips cinema noise (4K, V.O., RIED., "30° ANNIVERSARIO", ...)
     that makes TMDB return nothing, and keeps hints (re-release, anniversary year).
  2. Candidates from TMDB are scored on title similarity, release date and popularity.
  3. A clear winner becomes "abbinato"; an uncertain one is stored as a suggestion
     with status "da_verificare"; no result at all means "non_trovato" (retried later).
  4. When an "abbinato" film shares its TMDB id with another confirmed film, the two
     are merged and the old title is kept as a FilmAlias.
"""

from __future__ import annotations

from datetime import date, datetime, timedelta, timezone
import logging

import httpx
from sqlalchemy import or_
from sqlalchemy.orm import Session

from app.db.models import Film
from app.services.film_details import apply_details
from app.services.merging import merge_films
from app.services.tmdb import MovieSearcher, TmdbMovie
from app.services.tmdb_search import (
    STATUS_MANUAL,
    STATUS_MATCHED,
    STATUS_NOT_FOUND,
    STATUS_REVIEW,
    MatchDecision,
    MatchReport,
    build_search_query,
    decide,
    score_candidates,
    search_candidates,
)

logger = logging.getLogger(__name__)

NOT_FOUND_RETRY_DAYS = 7
MAX_CONSECUTIVE_API_ERRORS = 3


# ------------------------------------------------------------------
# Applying matches and merging duplicates
# ------------------------------------------------------------------


def _reference_date(db: Session, film: Film, today: date) -> date:
    """When the film is (or will be) on screen: first showtime, else announced release, else today."""
    first_show = min((s.date for s in film.showtimes), default=None)
    announced = min((c.release_date for c in film.coming_soon if c.release_date), default=None)
    return first_show or announced or today


def _apply_movie(film: Film, movie: TmdbMovie, status: str, confidence: float, now: datetime) -> None:
    film.tmdb_id = movie.id
    film.tmdb_title = movie.title
    film.year = movie.year
    film.poster_url = movie.poster_url
    film.tmdb_match_status = status
    film.tmdb_confidence = round(confidence, 3)
    film.tmdb_checked_at = now
    if movie.has_details:  # chosen by hand: the movie comes from the details, nothing to fetch later
        apply_details(film, movie)


def _find_confirmed_twin(db: Session, film: Film, tmdb_id: int) -> Film | None:
    return (
        db.query(Film)
        .filter(
            Film.id != film.id,
            Film.tmdb_id == tmdb_id,
            Film.tmdb_match_status.in_([STATUS_MATCHED, STATUS_MANUAL]),
        )
        .order_by(Film.id)
        .first()
    )


def _merge_into_older(db: Session, film: Film, twin: Film) -> tuple[Film, Film]:
    """Merge the newer of the two films into the older one; return (survivor, merged)."""
    survivor, other = (twin, film) if twin.id < film.id else (film, twin)
    logger.info("Unione di '%s' in '%s' (TMDB %s)", other.raw_title, survivor.raw_title, film.tmdb_id)
    merge_films(db, survivor, other)
    return survivor, other


def confirm_match(db: Session, film: Film, movie: TmdbMovie | None = None) -> Film:
    """Confirm a TMDB match chosen by the user ("manuale"), merging any duplicate.

    Without ``movie`` the current suggestion of a "da_verificare" film is confirmed.
    Returns the surviving film (``film`` itself unless it was merged into an older one).
    """
    now = datetime.now(timezone.utc)
    if movie is not None:
        _apply_movie(film, movie, STATUS_MANUAL, 1.0, now)
    elif film.tmdb_id is None:
        raise ValueError("Nessun suggerimento TMDB da confermare")
    else:
        film.tmdb_match_status = STATUS_MANUAL
        film.tmdb_confidence = 1.0
        film.tmdb_checked_at = now

    twin = _find_confirmed_twin(db, film, film.tmdb_id)
    if twin is None:
        db.flush()
        return film
    survivor, _ = _merge_into_older(db, film, twin)
    return survivor


def _pending_films(db: Session, now: datetime) -> list[Film]:
    retry_before = now - timedelta(days=NOT_FOUND_RETRY_DAYS)
    return (
        db.query(Film)
        .filter(
            or_(
                Film.tmdb_match_status.is_(None),
                (Film.tmdb_match_status == STATUS_NOT_FOUND)
                & or_(Film.tmdb_checked_at.is_(None), Film.tmdb_checked_at < retry_before),
            )
        )
        .order_by(Film.id)
        .all()
    )


async def match_film(db: Session, film: Film, searcher: MovieSearcher, today: date) -> MatchDecision:
    """Search TMDB for one film and return the decision, without saving it."""
    sq = build_search_query(film.raw_title, reference_date=today)
    movies = await search_candidates(searcher, sq)
    return decide(score_candidates(movies, sq, _reference_date(db, film, today)))


def _record_decision(db: Session, film: Film, decision: MatchDecision, report: MatchReport, now: datetime) -> None:
    """Save one film's TMDB decision, merging it with a confirmed twin if there is one."""
    if decision.status == STATUS_NOT_FOUND:
        film.tmdb_match_status = STATUS_NOT_FOUND
        film.tmdb_checked_at = now
        report.not_found.append(film)
        return

    best = decision.best
    _apply_movie(film, best.movie, decision.status, best.score, now)
    if decision.status == STATUS_REVIEW:
        report.to_review.append(film)
        return

    twin = _find_confirmed_twin(db, film, best.movie.id)
    if twin is None:
        report.matched.append(film)
        return

    older, newer = (twin, film) if twin.id < film.id else (film, twin)
    report.merged_titles.append((newer.raw_title, older.raw_title))
    other_id = newer.id
    if newer in report.matched:
        report.matched.remove(newer)
    survivor, _ = _merge_into_older(db, film, twin)
    report.merges[other_id] = survivor.id
    # Older merges into the deleted film now point at the survivor
    for merged_id, target in report.merges.items():
        if target == other_id:
            report.merges[merged_id] = survivor.id
    if survivor not in report.matched:
        report.matched.append(survivor)


async def match_pending_films(db: Session, searcher: MovieSearcher, today: date | None = None) -> MatchReport:
    """Match every film not yet checked (and retry old "non_trovato"), merging duplicates.

    Each film is saved right after its decision, so the database is never locked while
    waiting for TMDB and another process can still write to it during a sync.
    """
    today = today or date.today()
    now = datetime.now(timezone.utc)
    report = MatchReport()
    consecutive_errors = 0

    for film in _pending_films(db, now):
        if film.id in report.merges:
            continue
        title = film.raw_title
        try:
            decision = await match_film(db, film, searcher, today)
            _record_decision(db, film, decision, report, now)
            db.commit()
        except Exception as err:
            # Network errors and anything unexpected (e.g. an odd TMDB answer) skip only this
            # film: it stays pending and is retried at the next sync.
            db.rollback()
            if isinstance(err, httpx.HTTPError):
                logger.warning("Ricerca TMDB fallita per %s: %s", title, err.__class__.__name__)
            else:
                logger.exception("Errore imprevisto nel matching TMDB di %s", title)
            report.errors.append(f"{title}: {err.__class__.__name__}")
            consecutive_errors += 1
            if consecutive_errors >= MAX_CONSECUTIVE_API_ERRORS:
                report.errors.append("Troppi errori consecutivi da TMDB: matching interrotto")
                break
            continue
        consecutive_errors = 0

    return report
