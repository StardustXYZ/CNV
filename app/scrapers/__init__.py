"""Scrapers package for CNV (Chi Ni Vidimu)."""

from app.scrapers.base import (
    BaseScraper,
    ComingSoonData,
    ShowtimeData,
)
from app.scrapers.cosenzacinema import CosenzaCinemaScraper
from app.scrapers.eighteen_tickets import EighteenTicketsScraper
from app.scrapers.garden import CinemaGardenScraper, GardenScraper
from app.scrapers.stub import StubScraper

# Registry: maps the ``scraper`` value in cinemas.yaml to its class.
SCRAPER_REGISTRY: dict[str, type[BaseScraper]] = {
    "stub": StubScraper,
    "18tickets": EighteenTicketsScraper,
    "eighteen_tickets": EighteenTicketsScraper,
    "garden": CinemaGardenScraper,
    "cinema_garden": CinemaGardenScraper,
    "cinema-garden": CinemaGardenScraper,
    "cosenzacinema": CosenzaCinemaScraper,
}

__all__ = [
    "BaseScraper",
    "ComingSoonData",
    "ShowtimeData",
    "EighteenTicketsScraper",
    "CinemaGardenScraper",
    "GardenScraper",
    "StubScraper",
    "CosenzaCinemaScraper",
    "SCRAPER_REGISTRY",
]
