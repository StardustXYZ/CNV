"""The data.json contract between the backend and the app.

This test writes data.json from a small database with every field filled in, and keeps
it in mobile/test/fixtures/contract.json. The Flutter test data_contract_test.dart reads
the same file and checks that the app understands every record. So a change to
build_data() fails here until the file is written again, and then fails on the app side
if the app cannot read it.

After a deliberate change to data.json, write the file again with
    CNV_UPDATE_CONTRACT=1 pytest tests/test_data_contract.py
then run the Flutter tests (from mobile/: flutter test test/data_contract_test.dart).
"""

from __future__ import annotations

from datetime import date, datetime, time, timezone
import json
import os

import pytest

from app.config import ROOT_DIR, CinemaConfig, settings
from app.db.models import Cinema, ComingSoon, Film, FilmMerge, Showtime, SyncRun
from app.export_static import SCHEMA_VERSION, build_data

CONTRACT = ROOT_DIR / "mobile" / "test" / "fixtures" / "contract.json"
TODAY = date(2026, 10, 30)
NOW = datetime(2026, 10, 30, 3, 0, tzinfo=timezone.utc)


@pytest.fixture(autouse=True)
def _places(monkeypatch):
    """Where the cinemas are comes from config/cinemas.yaml, not from the database."""
    monkeypatch.setattr(settings, "CINEMAS", [
        CinemaConfig(slug="andromeda", name="Andromeda", url="", scraper="stub", lat=39.31499, lon=16.2634),
        CinemaConfig(slug="garden", name="Garden", url="", scraper="stub"),  # place not known
    ])
    monkeypatch.setattr(settings, "MAP_TILES", "https://mappa.example/{z}/{x}/{y}.png")
    monkeypatch.setattr(settings, "MAP_CREDIT", "© Mappa di prova")


def _seed(db) -> None:
    andromeda = Cinema(slug="andromeda", name="Andromeda River (Zumpano)", url="https://andromeda.example")
    garden = Cinema(slug="garden", name="Cinema Garden (Rende)", url="https://garden.example")
    db.add_all([andromeda, garden])
    db.flush()
    clay = Film(
        raw_title="CLAYFACE V.O.", normalized_title="clayface", status="in_sala",
        tmdb_id=1, tmdb_title="Clayface", tmdb_match_status="abbinato", poster_url="https://img/clay.jpg", year=2026,
        runtime=115, genre="Horror", details_tmdb_id=1,
        overview="Trama", director="Ada Rossi", cast_names="Uno, Due", credits_tmdb_id=1,
        last_seen_date=TODAY, is_event=False,
    )
    concert = Film(raw_title="CONCERTO", normalized_title="concerto", status="in_sala", is_event=True,
                   last_seen_date=TODAY)
    soon = Film(raw_title="DUNE 3", normalized_title="dune 3", status="in_uscita")
    gone = Film(raw_title="VECCHIO", normalized_title="vecchio", status="uscito",
                last_seen_date=date(2026, 10, 1), left_theaters_date=date(2026, 10, 8))
    db.add_all([clay, concert, soon, gone])
    db.flush()
    db.add_all([
        Showtime(film_id=clay.id, cinema_id=andromeda.id, date=TODAY, time=time(21, 0), sala="Sala 1",
                 tags="V.O. SOTT.,14+", source_url="https://andromeda.example/film/1",
                 booking_url="https://andromeda.example/buy/1"),
        Showtime(film_id=clay.id, cinema_id=garden.id, date=date(2026, 10, 31), time=time(0, 30),
                 source_url="https://garden.example/clay"),
        Showtime(film_id=concert.id, cinema_id=garden.id, date=TODAY, time=time(20, 0),
                 source_url="https://garden.example/concerto"),
        Showtime(film_id=gone.id, cinema_id=garden.id, date=date(2026, 10, 1), time=time(18, 0),
                 source_url="https://garden.example/vecchio"),
        ComingSoon(film_id=soon.id, cinema_id=andromeda.id, source="andromeda", release_date=date(2026, 12, 17),
                   source_url="https://andromeda.example/dune"),
        ComingSoon(film_id=soon.id, cinema_id=garden.id, source="cosenzacinema", release_date=None),
        FilmMerge(old_id=50, new_id=clay.id),
        SyncRun(sync_date=TODAY, cinema_id=garden.id, status="error", created_at=datetime(2026, 10, 30, 2)),
        # Andromeda failed today after a good sync yesterday: not_updated has its day
        SyncRun(sync_date=date(2026, 10, 29), cinema_id=andromeda.id, status="ok", created_at=datetime(2026, 10, 29, 2)),
        SyncRun(sync_date=TODAY, cinema_id=andromeda.id, status="error", created_at=datetime(2026, 10, 30, 2)),
    ])
    db.commit()


def _contract(db) -> str:
    _seed(db)
    data = build_data(db, today=TODAY, now=NOW)
    return json.dumps(data, ensure_ascii=False, indent=1, sort_keys=True) + "\n"


def test_the_contract_file_matches_build_data(db):
    text = _contract(db)
    if os.environ.get("CNV_UPDATE_CONTRACT") == "1":
        CONTRACT.write_bytes(text.encode("utf-8"))  # same bytes on Windows and Linux
    assert CONTRACT.read_text(encoding="utf-8") == text, (
        "data.json è cambiato: riscrivi mobile/test/fixtures/contract.json con "
        "CNV_UPDATE_CONTRACT=1 pytest tests/test_data_contract.py e fai girare i test di Flutter"
    )


def test_the_contract_fills_every_field(db):
    """The sample must use every field, or the app side would not check it."""
    data = json.loads(_contract(db))
    assert data["schema_version"] == SCHEMA_VERSION
    for key in ("cinemas", "films", "shows", "coming", "pages", "merged", "not_updated", "settings"):
        assert data[key], key
    film_fields = {k for f in data["films"] for k, v in f.items() if v not in (None, False)}
    assert film_fields == set(data["films"][0]), set(data["films"][0]) - film_fields
    show_fields = {k for s in data["shows"] for k in s}
    assert {"f", "c", "d", "t", "s", "u", "vo", "age"} <= show_fields
    assert any(c["d"] for c in data["coming"]) and any(c["d"] is None for c in data["coming"])
    assert set(data["not_updated"].values()) == {"2026-10-29", None}


def test_a_cinema_has_its_place_only_when_it_is_known(db):
    """The apps already installed ignore the new fields: the layout version stays the same."""
    _seed(db)
    data = build_data(db, today=TODAY, now=NOW)
    andromeda, garden = data["cinemas"]
    assert (andromeda["lat"], andromeda["lon"]) == (39.31499, 16.2634)
    assert "lat" not in garden and "lon" not in garden
    assert data["map"] == {"tiles": "https://mappa.example/{z}/{x}/{y}.png", "credit": "© Mappa di prova"}
    assert data["schema_version"] == 1


def test_each_film_has_its_first_and_latest_day_at_every_cinema(db):
    _seed(db)
    films = {f["title"]: f for f in build_data(db, today=TODAY, now=NOW)["films"]}
    assert films["Clayface"]["at"] == {"andromeda": ["2026-10-30", "2026-10-30"], "garden": ["2026-10-31", None]}
    assert films["VECCHIO"]["at"] == {"garden": ["2026-10-01", "2026-10-01"]}
    assert films["DUNE 3"]["at"] == {}  # only announced
