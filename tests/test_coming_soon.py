"""Tests for coming-soon ("prossimamente") parsing and sync."""

from __future__ import annotations

from datetime import date, datetime, time, timedelta
from pathlib import Path

import pytest

from app.config import CinemaConfig
from app.db.models import Cinema, ComingSoon, Film
from app.scrapers.base import ComingSoonData, ShowtimeData
from app.scrapers.cosenzacinema import parse_home_html, parse_label_date
from app.scrapers.stub import StubScraper
from app.services.coming_soon import ComingSoonBatch, resolve_cinema as _resolve_cinema
from app.services.sync import run_sync
from app.services.titles import is_placeholder_title
from app.services.tmdb import TmdbMovie

FIXTURES = Path(__file__).parent / "fixtures"
TODAY = date(2026, 10, 23)

CINEMAS = [
    CinemaConfig(slug="andromeda-river", name="Andromeda River (Zumpano)", url="https://example.com", scraper="stub"),
    CinemaConfig(slug="citrigno", name="Cinema Citrigno (Cosenza)", url="https://example.com", scraper="stub",
                 aliases=["Cinema Citrigno", "Citrigno"]),
    CinemaConfig(slug="unical", name="Cinema Unical (Rende)", url="https://example.com", scraper="stub",
                 aliases=["Cinema Sale Unical"]),
    CinemaConfig(slug="italia-tieri", name="Cinema Teatro Italia A. Tieri (Cosenza)", url="https://example.com",
                 scraper="stub", aliases=["Cinema Italia/Tieri"]),
]


def item(title: str, cinema: str = "", release: date | None = None, tags: list[str] | None = None) -> ComingSoonData:
    return ComingSoonData(cinema=cinema, raw_title=title, release_date=release, tags=tags or [])


# ------------------------------------------------------------------
# Parsing
# ------------------------------------------------------------------


def test_cosenzacinema_home_lists_events_and_coming_soon_only():
    html = (FIXTURES / "cosenzacinema_home.html").read_text(encoding="utf-8")
    items = {i.raw_title: i for i in parse_home_html(html, reference_date=TODAY)}

    # "In Proiezione" films (already with showtimes on 18tickets) are skipped
    assert "Clayface" not in items and "Primetime" not in items
    assert items["Dracula di Bram Stoker"].cinema == "Cinema Sale Unical"
    assert items["Dracula di Bram Stoker"].release_date == date(2026, 10, 30)
    assert items["Sheep in the Box"].cinema == "Cinema Italia/Tieri"
    assert items["Sheep in the Box"].release_date == date(2026, 10, 27)
    assert items["Ice Cream Man"].cinema == "Cinema Citrigno"
    assert items["Ice Cream Man"].release_date is None
    # A presale start is not a release date
    assert items["Avengers: Doomsday"].release_date is None
    assert set(items) == {
        "Dracula di Bram Stoker", "Sheep in the Box", "RASSEGNA ALTRI SGUARDI",
        "Un Tranquillo Funerale di Famiglia", "Ice Cream Man",
        "Shaun, Vita da Pecora: Operazione Z.U.C.C.A.", "Avengers: Doomsday",
    }


@pytest.mark.parametrize(
    ("label", "expected"),
    [
        ("film evento dal 30 ottobre al 1 novembre - cinema unical", date(2026, 10, 30)),
        ("rassegna altri sguardi - martedi 27 ottobre", date(2026, 10, 27)),
        ("solo il 12 gennaio", date(2027, 1, 12)),
        ("prevendite aperte dal 5 ottobre", None),
        ("VM 18", None),
        ("", None),
    ],
)
def test_parse_label_date(label, expected):
    assert parse_label_date(label, TODAY) == expected


@pytest.mark.parametrize(
    ("title", "placeholder"),
    [
        ("PRIMA VISIONE 2", True),
        ("RASSEGNA ALTRI SGUARDI", True),
        ("#Prima visione 3", True),
        ("  ", True),
        ("DIO RIDE", False),
        ("1917", False),  # a real film
    ],
)
def test_placeholder_titles(title, placeholder):
    assert is_placeholder_title(title) is placeholder


def test_resolve_cinema_by_alias(db):
    cinema_map = {}
    for cfg in CINEMAS:
        c = Cinema(slug=cfg.slug, name=cfg.name, url=cfg.url)
        db.add(c)
        cinema_map[cfg.slug] = c
    assert _resolve_cinema("Cinema Sale Unical", CINEMAS, cinema_map).slug == "unical"
    assert _resolve_cinema("cinema italia/tieri", CINEMAS, cinema_map).slug == "italia-tieri"
    assert _resolve_cinema("citrigno", CINEMAS, cinema_map).slug == "citrigno"
    assert _resolve_cinema("Cinema Inventato", CINEMAS, cinema_map) is None


# ------------------------------------------------------------------
# Sync
# ------------------------------------------------------------------


async def sync(db, day=TODAY, shows=None, coming=None, **kwargs):
    return await run_sync(
        db, as_of_date=day, cinemas=CINEMAS, scraper_results=shows or {}, coming_soon=coming or [], **kwargs
    )


@pytest.mark.asyncio
async def test_sync_saves_announced_films_per_cinema(db):
    andromeda = ComingSoonBatch(
        source="andromeda-river",
        cinema_slug="andromeda-river",
        items=[
            item("IT ENDS (1H30')", release=date(2026, 10, 28)),
            item("SE DOMANI NON TORNO (1H46')", release=date(2026, 11, 5)),
            item("SE DOMANI NON TORNO (1H46')", release=date(2026, 11, 4), tags=["OSPITI IN SALA"]),
            item("PRIMA VISIONE 2", release=date(2026, 12, 1), tags=["ModCineClub"]),
        ],
    )
    cosenza = ComingSoonBatch(
        source="cosenzacinema",
        items=[
            item("Ice Cream Man", "Cinema Citrigno"),
            item("Dracula di Bram Stoker", "Cinema Sale Unical", date(2026, 10, 30)),
            item("RASSEGNA ALTRI SGUARDI", "Cinema Italia/Tieri"),
            item("Film Misterioso", "Cinema Inventato"),
        ],
    )
    res = await sync(db, coming=[andromeda, cosenza])

    titles = {f.raw_title: f for f in db.query(Film).all()}
    assert set(titles) == {"IT ENDS", "SE DOMANI NON TORNO", "Ice Cream Man", "Dracula di Bram Stoker"}
    assert all(f.status == "in_uscita" for f in titles.values())
    se_domani = db.query(ComingSoon).filter_by(film_id=titles["SE DOMANI NON TORNO"].id).one()
    assert se_domani.release_date == date(2026, 11, 4)  # earliest of the two listings
    assert db.query(ComingSoon).filter_by(film_id=titles["Ice Cream Man"].id).one().cinema.slug == "citrigno"
    assert res.coming_soon == {"andromeda-river": 2, "cosenzacinema": 2}
    assert len(res.new_films) == 4


@pytest.mark.asyncio
async def test_sync_drops_announcements_no_longer_listed(db):
    first = ComingSoonBatch("cosenzacinema", [item("Ice Cream Man", "Citrigno"), item("Dracula", "Cinema Sale Unical")])
    await sync(db, coming=[first])
    assert db.query(ComingSoon).count() == 2

    # The source lists only Dracula now
    await sync(db, day=TODAY + timedelta(days=1), coming=[ComingSoonBatch("cosenzacinema", [item("Dracula", "Cinema Sale Unical")])])
    assert [e.film.raw_title for e in db.query(ComingSoon).all()] == ["Dracula"]

    # A source that failed (no batch) keeps what it had
    await sync(db, day=TODAY + timedelta(days=2), coming=[])
    assert db.query(ComingSoon).count() == 1


@pytest.mark.asyncio
async def test_empty_page_keeps_its_announcements_for_a_few_days(db):
    first = ComingSoonBatch("cosenzacinema", [item("Ice Cream Man", "Citrigno"), item("Dracula", "Cinema Sale Unical")])
    other = ComingSoonBatch("citrigno", [item("Dune")], cinema_slug="citrigno")
    await sync(db, coming=[first, other])

    # The page answers without a single film: more likely broken than really empty
    empty = ComingSoonBatch("cosenzacinema", [])
    for days in (1, 2):
        await sync(db, day=TODAY + timedelta(days=days), coming=[empty, other])
        assert db.query(ComingSoon).filter_by(source="cosenzacinema").count() == 2

    # Still empty on the third day: it is true, and only this page is affected
    await sync(db, day=TODAY + timedelta(days=3), coming=[empty, other])
    assert [e.film.raw_title for e in db.query(ComingSoon).all()] == ["Dune"]


@pytest.mark.asyncio
async def test_page_with_only_placeholders_counts_as_empty(db):
    await sync(db, coming=[ComingSoonBatch("cosenzacinema", [item("Ice Cream Man", "Citrigno")])])
    slots = ComingSoonBatch("cosenzacinema", [item("RASSEGNA ALTRI SGUARDI", "Citrigno")])
    await sync(db, day=TODAY + timedelta(days=1), coming=[slots])
    assert db.query(ComingSoon).count() == 1


@pytest.mark.asyncio
async def test_empty_page_does_not_keep_releases_already_past(db):
    first = ComingSoonBatch("citrigno", [
        item("DRACULA", release=TODAY), item("DUNE", release=TODAY + timedelta(days=1)),
    ], cinema_slug="citrigno")
    await sync(db, coming=[first])
    await sync(db, day=TODAY + timedelta(days=1), coming=[ComingSoonBatch("citrigno", [], cinema_slug="citrigno")])
    assert [e.film.raw_title for e in db.query(ComingSoon).all()] == ["DUNE"]


@pytest.mark.asyncio
async def test_page_back_after_being_empty_starts_the_count_again(db):
    full = ComingSoonBatch("citrigno", [item("DUNE")], cinema_slug="citrigno")
    empty = ComingSoonBatch("citrigno", [], cinema_slug="citrigno")
    for days, batch in ((0, full), (2, empty), (3, full), (5, empty)):
        await sync(db, day=TODAY + timedelta(days=days), coming=[batch])
    assert db.query(ComingSoon).count() == 1


@pytest.mark.asyncio
async def test_placeholder_shows_do_not_become_films(db):
    titles = ["RASSEGNA ALTRI SGUARDI", "PRIMA VISIONE 2", "#Prima visione", "FILM A SORPRESA", "PRIMA VISIONE - DUNE", "1917"]
    shows = [ShowtimeData("citrigno", t, TODAY, time(15 + i, 0)) for i, t in enumerate(titles)]
    res = await sync(db, shows={"citrigno": shows})
    # "PRIMA VISIONE" before a title is only a label: that film is real
    assert {f.raw_title for f in db.query(Film).all()} == {"DUNE", "1917"}
    assert res.showtimes == 2


@pytest.mark.asyncio
async def test_failed_coming_soon_page_is_reported_and_kept(db, monkeypatch):
    await sync(db, coming=[ComingSoonBatch("andromeda-river", [item("IT ENDS")], cinema_slug="andromeda-river")])

    async def broken(self):
        raise RuntimeError("timeout")

    monkeypatch.setattr(StubScraper, "scrape_coming_soon", broken)
    res = await run_sync(db, as_of_date=TODAY, cinemas=CINEMAS[:1], delay_between_cinemas=0)
    assert "andromeda-river (prossimamente)" in res.errors
    assert db.query(ComingSoon).count() == 1


@pytest.mark.asyncio
async def test_announced_film_is_never_marked_uscito(db):
    shows = {"andromeda-river": [ShowtimeData("andromeda-river", "FAST & FURIOUS", TODAY, time(21, 0))]}
    await sync(db, shows=shows)
    film = db.query(Film).one()
    assert film.status == "in_sala"

    # Gone from Andromeda for 10 days, but the Garden-like source announces it again
    later = TODAY + timedelta(days=10)
    other = {"andromeda-river": [ShowtimeData("andromeda-river", "ALTRO", later, time(21, 0))]}
    batch = ComingSoonBatch("citrigno", [item("FAST & FURIOUS")], cinema_slug="citrigno")
    res = await sync(db, day=later, shows=other, coming=[batch])
    db.refresh(film)
    assert film.status == "in_uscita"
    assert film.left_theaters_date is None
    assert any("annunciato di nuovo" in c.details for c in res.status_changes if c.film_id == film.id)


@pytest.mark.asyncio
async def test_film_no_cinema_took_leaves_after_the_threshold(db):
    batch = ComingSoonBatch("citrigno", [item("ICE CREAM MAN")], cinema_slug="citrigno")
    await sync(db, coming=[batch])
    film = db.query(Film).one()
    assert film.last_announced_date == TODAY

    # Still announced ten days later: it is coming, whatever the wait
    await sync(db, day=TODAY + timedelta(days=10), coming=[batch])
    db.refresh(film)
    assert film.status == "in_uscita"
    assert film.last_announced_date == TODAY + timedelta(days=10)

    # The page drops it and no cinema screens it: still "in uscita" for a few days...
    empty = ComingSoonBatch("citrigno", [], cinema_slug="citrigno")
    await sync(db, day=TODAY + timedelta(days=16), coming=[empty])
    db.refresh(film)
    assert film.status == "in_uscita"

    # ...then it leaves like the others, with no exit day: it never arrived
    res = await sync(db, day=TODAY + timedelta(days=17), coming=[empty])
    db.refresh(film)
    assert film.status == "uscito"
    assert film.left_theaters_date is None
    assert any("Mai arrivato in sala" in c.details for c in res.status_changes if c.film_id == film.id)

    # Announced again: coming back
    await sync(db, day=TODAY + timedelta(days=30), coming=[batch])
    db.refresh(film)
    assert film.status == "in_uscita"


@pytest.mark.asyncio
async def test_film_no_cinema_took_arrives_late_and_is_news(db):
    batch = ComingSoonBatch("citrigno", [item("ICE CREAM MAN")], cinema_slug="citrigno")
    await sync(db, coming=[batch])
    film = db.query(Film).one()
    await sync(db, day=TODAY + timedelta(days=8), coming=[ComingSoonBatch("citrigno", [], cinema_slug="citrigno")])
    db.refresh(film)
    assert film.status == "uscito"

    later = TODAY + timedelta(days=20)
    shows = {"citrigno": [ShowtimeData("citrigno", "ICE CREAM MAN", later, time(21, 0))]}
    await sync(db, day=later, shows=shows)
    db.refresh(film)
    assert film.status == "in_sala"
    assert not film.announced  # the phone is told it arrived


@pytest.mark.asyncio
async def test_film_never_announced_since_the_update_counts_from_its_last_news(db):
    # Films from before last_announced_date existed: the day CNV last read about them
    film = Film(raw_title="MINOTAUR", normalized_title="minotaur", status="in_uscita",
                first_seen=datetime(2026, 9, 1), last_seen=datetime(2026, 9, 1))
    db.add(film)
    db.commit()
    await sync(db)
    db.refresh(film)
    assert film.status == "uscito"
    assert film.left_theaters_date is None


class FakeTmdb:
    def __init__(self, results):
        self.results = results

    async def search_movies(self, query, year=None):
        return self.results.get(query.lower(), [])


@pytest.mark.asyncio
async def test_merge_moves_announcements(db):
    movie = TmdbMovie(1, "Se domani non torno", "Se domani non torno", date(2026, 11, 5), 10.0)
    tmdb = FakeTmdb({"se domani non torno": [movie]})
    batches = [
        ComingSoonBatch("andromeda-river", [item("SE DOMANI NON TORNO (1H46')", release=date(2026, 11, 5))], "andromeda-river"),
        ComingSoonBatch("citrigno", [item("Se Domani Non Torno!")], "citrigno"),
    ]
    await sync(db, coming=batches, matcher=tmdb)

    film = db.query(Film).one()
    assert {e.cinema.slug for e in db.query(ComingSoon).filter_by(film_id=film.id)} == {"andromeda-river", "citrigno"}


def test_label_date_around_new_year():
    assert parse_label_date("film evento dal 30 dicembre", date(2027, 1, 2)) == date(2026, 12, 30)
    assert parse_label_date("solo il 5 gennaio", date(2026, 12, 28)) == date(2027, 1, 5)
