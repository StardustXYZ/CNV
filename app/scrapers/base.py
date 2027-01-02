"""Scraper interface – all scrapers must implement BaseScraper."""

from __future__ import annotations

from abc import ABC, abstractmethod
import asyncio
from dataclasses import dataclass, field
from datetime import date, time
from urllib.parse import urlsplit

import httpx

# How CNV introduces itself to the cinemas' sites: what it does, and a page with who to write to
DEFAULT_USER_AGENT = "CNV/1.2 (app con gli orari dei cinema di Cosenza; +https://stardustxyz.github.io/CNV/privacy.html)"
DEFAULT_TIMEOUT = 15.0
RETRY_DELAY = 30.0  # seconds before asking again a site that did not answer


def web_link(url: str | None) -> str:
    """The link if it is a page of the web, otherwise "": the app opens what the cinemas' sites
    give, and a site tampered with could give ``javascript:`` or ``intent:``."""
    url = (url or "").strip()
    try:
        parts = urlsplit(url)
    except ValueError:
        return ""
    readable = url.isprintable() and " " not in url
    return url if readable and parts.scheme in ("http", "https") and parts.hostname else ""


@dataclass
class ShowtimeData:
    """Normalized showtime coming from a scraper."""

    cinema: str  # slug from cinemas.yaml
    raw_title: str  # title exactly as found on the website
    date: date
    time: time
    sala: str | None = None
    tags: list[str] = field(default_factory=list)  # e.g. ["3D", "VO", "ATMOS"]
    source_url: str = ""  # URL of the movie details sheet
    booking_url: str = ""  # page where this screening can be bought, if the site has one

    def __post_init__(self) -> None:
        self.source_url, self.booking_url = web_link(self.source_url), web_link(self.booking_url)


@dataclass
class ComingSoonData:
    """Upcoming film without definite showtimes yet."""

    cinema: str  # slug from cinemas.yaml
    raw_title: str  # title as found on the website
    release_date: date | None = None  # release or preview date if known
    tags: list[str] = field(default_factory=list)
    source_url: str = ""  # URL of the movie details sheet

    def __post_init__(self) -> None:
        self.source_url = web_link(self.source_url)


class BaseScraper(ABC):
    """Base class for cinema scrapers.

    Each cinema source in ``config/cinemas.yaml`` maps to a concrete
    subclass via the ``scraper`` field.
    """

    user_agent = DEFAULT_USER_AGENT
    timeout = DEFAULT_TIMEOUT
    retry_delay = RETRY_DELAY

    def __init__(self, cinema_slug: str, url: str) -> None:
        self.cinema_slug = cinema_slug
        self.url = url

    def _client(self) -> httpx.AsyncClient:
        """What every scraper reads the sites with: CNV's name, a time limit, redirects followed."""
        return httpx.AsyncClient(headers={"User-Agent": self.user_agent}, timeout=self.timeout, follow_redirects=True)

    async def _get(self, client: httpx.AsyncClient, url: str) -> httpx.Response:
        """Read a page, asking once more if the site does not answer or has a fault of its own (5xx).

        If it still fails the error is raised: the sync then keeps what it knew of that cinema.
        A page that is not there (4xx) is not asked again.
        """
        try:
            resp = await client.get(url)
            if resp.status_code < 500:
                resp.raise_for_status()
                return resp
        except httpx.TransportError:
            pass
        await asyncio.sleep(self.retry_delay)
        resp = await client.get(url)
        resp.raise_for_status()
        return resp

    @abstractmethod
    async def scrape(self) -> list[ShowtimeData]:
        """Fetch the cinema's website and return normalised showtimes."""
        ...

    async def scrape_coming_soon(self) -> list[ComingSoonData]:
        """Fetch the cinema's coming soon section if available."""
        return []
