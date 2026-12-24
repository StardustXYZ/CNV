"""The announced films ("prossimamente"): read from the cinemas' sites and saved for each cinema."""

from __future__ import annotations

import asyncio
from dataclasses import dataclass
from datetime import date, datetime
import logging
import re

from sqlalchemy.orm import Session

from app.config import CinemaConfig, ComingSoonSourceConfig
from app.db.models import Cinema, ComingSoon, Film
from app.scrapers import SCRAPER_REGISTRY
from app.scrapers.base import ComingSoonData, clean_title
from app.services.films import find_film, new_film_id
from app.services.titles import normalize_title

logger = logging.getLogger(__name__)

# Coming-soon titles that are not films (film-club slots, festival names, ...)
PLACEHOLDER_TITLES = re.compile(
    r"^(?:rassegna|prima visione|film a sorpresa|titolo da definire|da definire)\b", flags=re.IGNORECASE
)

# A "prossimamente" page that answers without films is more likely broken than empty: its
# announcements stay for this many days after the page last listed them
EMPTY_PAGE_GRACE_DAYS = 3


@dataclass
class ComingSoonBatch:
    """The coming-soon list read from one page.

    ``cinema_slug`` is set for a cinema's own page; for multi-cinema sites it is None and
    each item's ``cinema`` holds the cinema name printed on the site.
    """

    source: str
    items: list[ComingSoonData]
    cinema_slug: str | None = None


def is_placeholder_title(raw_title: str) -> bool:
    """True for coming-soon entries that are not films, e.g. "PRIMA VISIONE 2" or "RASSEGNA ALTRI SGUARDI".

    Checked on the title as published: cleaning would turn "PRIMA VISIONE 2" into "2".
    """
    title = raw_title.strip().lstrip("#")
    return not title or bool(PLACEHOLDER_TITLES.match(title))


def resolve_cinema(name: str, configs: list[CinemaConfig], cinema_map: dict[str, Cinema]) -> Cinema | None:
    """Map a cinema name used by another site to a configured cinema (slug, name or alias)."""
    wanted = normalize_title(name)
    for cfg in configs:
        if wanted in {normalize_title(n) for n in (cfg.slug, cfg.name, *cfg.aliases)}:
            return cinema_map.get(cfg.slug)
    return None


async def fetch_coming_soon(
    cinemas: list[CinemaConfig],
    sources: list[ComingSoonSourceConfig],
    delay: float,
) -> tuple[list[ComingSoonBatch], dict[str, str]]:
    """Read the coming-soon pages of each cinema and of the multi-cinema sites.

    A page that fails is reported and left out, so its known releases are kept.
    """
    jobs = [(cfg.slug, cfg.scraper, cfg.url, cfg.slug) for cfg in cinemas]
    jobs += [(src.slug, src.scraper, src.url, None) for src in sources]
    batches: list[ComingSoonBatch] = []
    errors: dict[str, str] = {}
    for source, scraper_name, url, cinema_slug in jobs:
        scraper_cls = SCRAPER_REGISTRY.get(scraper_name)
        if scraper_cls is None:
            continue
        if delay > 0:
            await asyncio.sleep(delay)
        try:
            items = await scraper_cls(cinema_slug=source, url=url).scrape_coming_soon()
        except Exception as err:
            logger.warning("Pagina 'prossimamente' di %s non disponibile: %s", source, err)
            errors[f"{source} (prossimamente)"] = str(err) or err.__class__.__name__
            continue
        batches.append(ComingSoonBatch(source=source, items=items, cinema_slug=cinema_slug))
    return batches, errors


def apply_coming_soon(
    db: Session,
    batches: list[ComingSoonBatch],
    configs: list[CinemaConfig],
    cinema_map: dict[str, Cinema],
    today: date,
    now: datetime,
) -> tuple[list[Film], dict[str, int]]:
    """Save announced films per cinema; drop announcements a page no longer lists.

    A page without a single film keeps its announcements for EMPTY_PAGE_GRACE_DAYS, except
    those whose release date is past.

    Returns the films created from announcements and the number of entries per source.
    """
    new_films: list[Film] = []
    counts: dict[str, int] = {}
    for batch in batches:
        kept: set[int] = set()
        for item in batch.items:
            if batch.cinema_slug:
                cinema = cinema_map.get(batch.cinema_slug)
            else:
                cinema = resolve_cinema(item.cinema, configs, cinema_map)
            if cinema is None:
                logger.warning("Cinema '%s' di %s non riconosciuto: aggiungilo agli alias", item.cinema, batch.source)
                continue

            cleaned = clean_title(item.raw_title, reference_date=today)
            if is_placeholder_title(item.raw_title) or not cleaned:
                continue
            norm = normalize_title(cleaned)
            film = find_film(db, norm)
            if film is None:
                film = Film(
                    id=new_film_id(db),
                    raw_title=cleaned,
                    normalized_title=norm,
                    status="in_uscita",
                    first_seen=now,
                    last_seen=now,
                    consecutive_missing_days=0,
                )
                db.add(film)
                db.flush()
                new_films.append(film)

            entry = db.query(ComingSoon).filter_by(film_id=film.id, cinema_id=cinema.id, source=batch.source).first()
            release = item.release_date or cleaned.release_from
            if entry is None:
                entry = ComingSoon(film_id=film.id, cinema_id=cinema.id, source=batch.source, first_seen=now)
                db.add(entry)
                entry.release_date = release
            elif entry.id in kept:
                # Same film listed twice on the page (V.O., IMAX, ...): keep the earliest date
                dates = [d for d in (entry.release_date, release) if d]
                entry.release_date = min(dates) if dates else None
            else:
                entry.release_date = release
            entry.tags = ", ".join(item.tags)[:200] or None
            entry.source_url = item.source_url or ""
            entry.last_seen = datetime.combine(today, now.time())  # the day of the sync: the grace days count from it
            film.last_announced_date = today
            db.flush()
            kept.add(entry.id)

        stale = db.query(ComingSoon).filter(ComingSoon.source == batch.source)
        if kept:
            stale = stale.filter(ComingSoon.id.notin_(kept))
        waiting = 0
        for entry in stale.all():
            listed_recently = (today - entry.last_seen.date()).days < EMPTY_PAGE_GRACE_DAYS
            release_past = entry.release_date is not None and entry.release_date < today
            if not kept and listed_recently and not release_past:
                waiting += 1
                continue
            db.delete(entry)
        if waiting:
            logger.warning("Pagina 'prossimamente' di %s vuota: tengo per ora i suoi %d annunci", batch.source, waiting)
        counts[batch.source] = len(kept)
    db.flush()
    return new_films, counts
