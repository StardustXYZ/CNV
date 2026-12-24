"""A cinema's site that does not answer is read again, once."""

from __future__ import annotations

import httpx
import pytest

from app.scrapers.base import BaseScraper
from app.scrapers.cosenzacinema import CosenzaCinemaScraper
from app.scrapers.eighteen_tickets import EighteenTicketsScraper
from app.scrapers.garden import CinemaGardenScraper

SCRAPERS = [EighteenTicketsScraper, CinemaGardenScraper, CosenzaCinemaScraper]


def _site(monkeypatch, answers: list) -> list[str]:
    """A site that gives these answers in turn (the last one for good). Returns the calls."""
    calls: list[str] = []

    def handler(request: httpx.Request) -> httpx.Response:
        answer = answers[min(len(calls), len(answers) - 1)]
        calls.append(str(request.url))
        if isinstance(answer, Exception):
            raise answer
        return httpx.Response(answer, text="<html></html>", request=request)

    client = httpx.AsyncClient
    monkeypatch.setattr(httpx, "AsyncClient", lambda **kw: client(**kw | {"transport": httpx.MockTransport(handler)}))
    return calls


@pytest.mark.asyncio
@pytest.mark.parametrize("scraper", SCRAPERS)
@pytest.mark.parametrize("fault", [503, httpx.ConnectError("down"), httpx.ReadTimeout("slow")])
async def test_the_second_try_is_enough(monkeypatch, scraper, fault):
    calls = _site(monkeypatch, [fault, 200])
    await scraper(cinema_slug="x", url="https://cinema.test/").scrape_coming_soon()
    assert len(calls) == 2


@pytest.mark.asyncio
@pytest.mark.parametrize("scraper", SCRAPERS[:2])
async def test_a_site_still_down_fails_after_two_tries(monkeypatch, scraper):
    calls = _site(monkeypatch, [503])
    with pytest.raises(httpx.HTTPStatusError):
        await scraper(cinema_slug="x", url="https://cinema.test/").scrape()
    assert len(calls) == 2


@pytest.mark.asyncio
async def test_a_page_that_is_gone_is_not_asked_again(monkeypatch):
    calls = _site(monkeypatch, [404])
    with pytest.raises(httpx.HTTPStatusError):
        await EighteenTicketsScraper(cinema_slug="x", url="https://cinema.test/").scrape()
    assert len(calls) == 1


@pytest.mark.asyncio
async def test_it_waits_before_the_second_try(monkeypatch):
    waits = []

    async def sleep(seconds):
        waits.append(seconds)

    monkeypatch.setattr("asyncio.sleep", sleep)
    monkeypatch.setattr(BaseScraper, "retry_delay", 30.0)
    _site(monkeypatch, [503, 200])
    await EighteenTicketsScraper(cinema_slug="x", url="https://cinema.test/").scrape()
    assert waits == [30.0]
