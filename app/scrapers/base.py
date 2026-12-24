"""Scraper interface – all scrapers must implement BaseScraper."""

from __future__ import annotations

from abc import ABC, abstractmethod
from dataclasses import dataclass, field
from datetime import date, time

import httpx

DEFAULT_USER_AGENT = "CNV/0.1.0 (+https://github.com/StardustXYZ/CNV; personal cinema tracker)"
DEFAULT_TIMEOUT = 15.0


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


@dataclass
class ComingSoonData:
    """Upcoming film without definite showtimes yet."""

    cinema: str  # slug from cinemas.yaml
    raw_title: str  # title as found on the website
    release_date: date | None = None  # release or preview date if known
    tags: list[str] = field(default_factory=list)
    source_url: str = ""  # URL of the movie details sheet


class BaseScraper(ABC):
    """Base class for cinema scrapers.

    Each cinema source in ``config/cinemas.yaml`` maps to a concrete
    subclass via the ``scraper`` field.
    """

    user_agent = DEFAULT_USER_AGENT
    timeout = DEFAULT_TIMEOUT

    def __init__(self, cinema_slug: str, url: str) -> None:
        self.cinema_slug = cinema_slug
        self.url = url

    def _client(self) -> httpx.AsyncClient:
        """What every scraper reads the sites with: CNV's name, a time limit, redirects followed."""
        return httpx.AsyncClient(headers={"User-Agent": self.user_agent}, timeout=self.timeout, follow_redirects=True)

    @abstractmethod
    async def scrape(self) -> list[ShowtimeData]:
        """Fetch the cinema's website and return normalised showtimes."""
        ...

    async def scrape_coming_soon(self) -> list[ComingSoonData]:
        """Fetch the cinema's coming soon section if available."""
        return []
