"""Sync service – orchestrates scraping, DB upsert, snapshots, and lifecycle status updates."""

from __future__ import annotations

import asyncio
from dataclasses import dataclass, field
from datetime import date, datetime, time, timezone
import logging

from sqlalchemy import func
from sqlalchemy.orm import Session

from app.config import CinemaConfig, ComingSoonSourceConfig, settings
from app.db.models import Cinema, Film, Showtime, SyncRun
from app.scrapers import SCRAPER_REGISTRY
from app.scrapers.base import ShowtimeData
from app.services.coming_soon import ComingSoonBatch, apply_coming_soon, fetch_coming_soon
from app.services.film_details import fill_film_details
from app.services.film_status import SyncChange, films_kept_by_failed_cinemas, update_statuses
from app.services.matching import match_pending_films
from app.services.merging import merge_same_titles
from app.services.overrides import apply_overrides
from app.services.schedule import show_datetime
from app.services.showtimes import record_snapshots, store_showtimes
from app.services.tmdb import MovieSearcher
from app.services.tmdb_search import MatchReport

logger = logging.getLogger(__name__)

# A page that gives less than a quarter of the shows still to come looks broken. Over the 141
# runs up to 2 January 2027 no cinema ever went below half of the run before.
DROP_FROM = 5  # with fewer shows to come, losing most of them is normal
DROP_TO = 0.25


@dataclass
class SyncResult:
    """Summary of a sync execution."""

    films: int = 0
    showtimes: int = 0
    new_films: list[Film] = field(default_factory=list)
    status_changes: list[SyncChange] = field(default_factory=list)
    errors: dict[str, str] = field(default_factory=dict)
    snapshots_created: int = 0
    snapshots_updated: int = 0
    showtimes_removed: int = 0  # cancelled or moved by the cinemas
    matching: MatchReport | None = None  # None when TMDB matching was not run
    coming_soon: dict[str, int] = field(default_factory=dict)  # source -> announced films kept

    def __getitem__(self, item: str):
        return getattr(self, item)

    def get(self, item: str, default=None):
        return getattr(self, item, default)


# ------------------------------------------------------------------
# Internal helpers
# ------------------------------------------------------------------


def _get_or_create_cinema(db: Session, cfg: CinemaConfig) -> Cinema:
    cinema = db.query(Cinema).filter_by(slug=cfg.slug).first()
    if cinema is None:
        cinema = Cinema(slug=cfg.slug, name=cfg.name, url=cfg.url)
        db.add(cinema)
        db.flush()
    return cinema


# ------------------------------------------------------------------
# Public API
# ------------------------------------------------------------------


async def _read_programmes(
    target_cinemas: list[CinemaConfig],
    scraper_results: dict[str, list[ShowtimeData]] | None,
    scraper_errors: dict[str, Exception] | None,
    delay_between_cinemas: float,
) -> tuple[dict[str, list[ShowtimeData]], dict[str, str]]:
    """Network: read every cinema's programme (no database writes while waiting).

    Returns the shows by cinema slug and the error message of each cinema that failed.
    """
    fetched: dict[str, list[ShowtimeData]] = {}
    fetch_errors: dict[str, str] = {}
    for idx, cfg in enumerate(target_cinemas):
        if scraper_errors and cfg.slug in scraper_errors:
            fetch_errors[cfg.slug] = str(scraper_errors[cfg.slug])
            continue
        if scraper_results is not None:
            fetched[cfg.slug] = scraper_results.get(cfg.slug, [])
            continue

        scraper_cls = SCRAPER_REGISTRY.get(cfg.scraper)
        if scraper_cls is None:
            # Misconfiguration: treat like a failed scraper so its films are not considered missing
            fetch_errors[cfg.slug] = f"Scraper sconosciuto '{cfg.scraper}' in cinemas.yaml"
            continue
        if idx > 0 and delay_between_cinemas > 0:
            await asyncio.sleep(delay_between_cinemas)
        try:
            fetched[cfg.slug] = await scraper_cls(cinema_slug=cfg.slug, url=cfg.url).scrape()
        except Exception as err:
            fetch_errors[cfg.slug] = str(err) or err.__class__.__name__
    return fetched, fetch_errors


def _judge_cinemas(
    db: Session,
    target_cinemas: list[CinemaConfig],
    cinema_map: dict[str, Cinema],
    fetched: dict[str, list[ShowtimeData]],
    fetch_errors: dict[str, str],
    today: date,
    now: datetime,
    local_now: datetime,
) -> tuple[dict[str, list[ShowtimeData]], set[str], dict[str, str]]:
    """Record how each cinema went. Returns the shows of the cinemas that can be trusted,
    the slugs of those that failed (their films are protected) and the errors by slug."""
    scraped_data: dict[str, list[ShowtimeData]] = {}
    failed_cinema_slugs: set[str] = set()
    sync_errors: dict[str, str] = {}

    for cfg in target_cinemas:
        cinema = cinema_map[cfg.slug]
        if cfg.slug in fetch_errors:
            err_msg = fetch_errors[cfg.slug]
            logger.error("Scraper for %s (%s) failed: %s", cfg.name, cfg.slug, err_msg)
            failed_cinema_slugs.add(cfg.slug)
            sync_errors[cfg.slug] = err_msg
            db.add(SyncRun(sync_date=today, cinema_id=cinema.id, status="error", error_message=err_msg, created_at=now))
            continue

        items = fetched[cfg.slug]
        # Anomaly: no showtimes, or hardly any, from a cinema that had shows still to come. A cinema
        # with no upcoming shows that returns 0 is simply closed (e.g. summer), not broken.
        upcoming_count = sum(
            1
            for show in db.query(Showtime).filter(Showtime.cinema_id == cinema.id, Showtime.date >= local_now.date())
            if show_datetime(show.date, show.time) >= local_now
        )
        listed = sum(1 for item in items if show_datetime(item.date, item.time) >= local_now)
        dropped = upcoming_count >= DROP_FROM and listed < upcoming_count * DROP_TO
        if (upcoming_count and not items) or dropped:
            err_msg = f"{listed} spettacoli restituiti in modo anomalo (ne erano in programma {upcoming_count})"
            logger.error("Cinema %s (%s): %s", cfg.name, cfg.slug, err_msg)
            failed_cinema_slugs.add(cfg.slug)
            sync_errors[cfg.slug] = err_msg
            db.add(SyncRun(sync_date=today, cinema_id=cinema.id, status="drop_anomaly" if items else "empty_anomaly", error_message=err_msg, created_at=now))
            continue

        scraped_data[cfg.slug] = items
        db.add(SyncRun(sync_date=today, cinema_id=cinema.id, status="ok", showtimes_count=len(items), created_at=now))
    return scraped_data, failed_cinema_slugs, sync_errors


async def run_sync(
    db: Session,
    as_of_date: date | None = None,
    cinemas: list[CinemaConfig] | None = None,
    scraper_results: dict[str, list[ShowtimeData]] | None = None,
    scraper_errors: dict[str, Exception] | None = None,
    delay_between_cinemas: float = 0.5,
    matcher: MovieSearcher | None = None,
    coming_soon: list[ComingSoonBatch] | None = None,
    coming_soon_sources: list[ComingSoonSourceConfig] | None = None,
    local_now: datetime | None = None,
) -> SyncResult:
    """Run scrapers, update database, record snapshots, and transition film statuses.

    All the websites are read first and the database is written only afterwards, in a
    short transaction: while the sync waits on the network the database stays free for other writers.

    Args:
        db: SQLAlchemy database session.
        as_of_date: Reference current date (defaults to date.today()).
        cinemas: Optional cinema list (defaults to settings.CINEMAS).
        scraper_results: Optional pre-scraped data by cinema slug (used for tests/simulations).
        scraper_errors: Optional injected scraper errors by cinema slug (used for tests).
        delay_between_cinemas: Pause in seconds between cinema requests.
        matcher: TMDB searcher (e.g. TmdbClient). When given, films not yet checked are
            matched to TMDB and duplicates with the same TMDB id are merged.
        coming_soon: Pre-read coming-soon lists (tests). When None they are fetched live,
            but only if showtimes are fetched live too (``scraper_results`` is None).
        coming_soon_sources: Multi-cinema coming-soon sites. Default: those in
            cinemas.yaml when using the configured cinemas, none for a custom cinema list.
        local_now: Local time used to tell started shows from upcoming ones. Default: now,
            or the start of ``as_of_date`` when simulating another day.

    Returns:
        SyncResult detailing films, showtimes, status changes, and any errors.
    """
    today = as_of_date or date.today()
    now = datetime.now(timezone.utc)
    if local_now is None:
        local_now = datetime.now() if today == date.today() else datetime.combine(today, time.min)

    target_cinemas = cinemas if cinemas is not None else settings.CINEMAS

    # 1. Network: the cinemas' programmes
    fetched, fetch_errors = await _read_programmes(target_cinemas, scraper_results, scraper_errors, delay_between_cinemas)

    # 1b. Network: coming-soon pages ("prossimamente") of each cinema and of multi-cinema sites
    coming_errors: dict[str, str] = {}
    if coming_soon is None and scraper_results is None:
        if coming_soon_sources is None:
            coming_soon_sources = settings.COMING_SOON_SOURCES if cinemas is None else []
        coming_soon, coming_errors = await fetch_coming_soon(
            target_cinemas, coming_soon_sources, delay_between_cinemas
        )

    # From here on: database only
    cinema_map: dict[str, Cinema] = {}
    for cfg in target_cinemas:
        cinema_map[cfg.slug] = _get_or_create_cinema(db, cfg)

    scraped_data, failed_cinema_slugs, sync_errors = _judge_cinemas(
        db, target_cinemas, cinema_map, fetched, fetch_errors, today, now, local_now
    )
    sync_errors.update(coming_errors)

    # 2. Process showtimes for successful scrapers
    stored = store_showtimes(db, scraped_data, cinema_map, today, now, local_now)
    seen_film_ids_today = stored.seen_film_ids
    new_films = stored.new_films
    status_changes = stored.changes

    # 2b. Announced films: entries per cinema, new films for titles never seen
    coming_counts: dict[str, int] = {}
    if coming_soon:
        announced, coming_counts = apply_coming_soon(db, coming_soon, target_cinemas, cinema_map, today, now)
        for film in announced:
            new_films.append(film)
            status_changes.append(
                SyncChange(
                    film_id=film.id,
                    title=film.raw_title,
                    change_type="new_film",
                    new_status="in_uscita",
                    details="Nuovo film annunciato (prossimamente)",
                )
            )

    # 3. Record daily snapshots
    snapshots_created, snapshots_updated = record_snapshots(db, stored.cinema_films, today, now)

    # 3b. TMDB matching: link new films to TMDB and merge duplicates before computing statuses
    match_report: MatchReport | None = None
    if matcher is not None:
        new_film_ids = [f.id for f in new_films]
        # Save before talking to TMDB: the database must not stay locked during the requests
        db.commit()
        match_report = await match_pending_films(db, matcher, today=today)
        await apply_overrides(db, matcher, report=match_report)  # matches chosen by hand (config/abbinamenti.yaml)
        merge_same_titles(db, today, match_report)  # after the hand-made matches: they may settle a doubt
        db.commit()
        if hasattr(matcher, "get_movie"):
            # Runtime and genre, for the end time of the shows
            match_report.details_filled = await fill_film_details(db, matcher, match_report)
        merges = match_report.merges
        if merges:
            seen_film_ids_today = {merges.get(fid, fid) for fid in seen_film_ids_today}
            new_films = [f for f, fid in zip(new_films, new_film_ids) if fid not in merges]
            status_changes = [c for c in status_changes if c.film_id not in merges]

    # 4. Status determination for all films
    protected_ids = films_kept_by_failed_cinemas(db, failed_cinema_slugs, cinema_map, today)
    status_changes += update_statuses(db, today, now, seen_film_ids_today, protected_ids)

    db.commit()

    total_films_count = db.query(Film).count()
    return SyncResult(
        films=total_films_count,
        showtimes=stored.processed,
        new_films=new_films,
        status_changes=status_changes,
        errors=sync_errors,
        snapshots_created=snapshots_created,
        snapshots_updated=snapshots_updated,
        showtimes_removed=stored.removed,
        matching=match_report,
        coming_soon=coming_counts,
    )


def cinemas_not_updated(db: Session) -> list[tuple[Cinema, date | None]]:
    """Cinemas whose site failed at the last sync, with the day of their last good one.

    Their shows are the ones read that day and may have changed since.
    """
    result = []
    for cinema in db.query(Cinema).order_by(Cinema.name):
        last = db.query(SyncRun).filter_by(cinema_id=cinema.id).order_by(SyncRun.created_at.desc(), SyncRun.id.desc()).first()
        if last is None or last.status == "ok":
            continue
        last_ok = (
            db.query(func.max(SyncRun.sync_date)).filter(SyncRun.cinema_id == cinema.id, SyncRun.status == "ok").scalar()
        )
        result.append((cinema, last_ok))
    return result
