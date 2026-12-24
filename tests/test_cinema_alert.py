"""The warning when a cinema stops giving its programme (app/cinema_alert.py)."""

from __future__ import annotations

import asyncio
from datetime import date, datetime, time, timedelta

import pytest
from sqlalchemy.orm import sessionmaker

from app import cinema_alert
from app.cinema_alert import last_outcomes, main, summary
from app.config import CinemaConfig
from app.db.models import Cinema, Showtime, SyncRun
from app.scrapers.base import ShowtimeData
from app.services.sync import run_sync

DAY = date(2026, 12, 24)
CINEMAS = [
    CinemaConfig(slug="garden", name="Garden", url="https://garden.example", scraper="stub"),
    CinemaConfig(slug="unical", name="Unical", url="https://unical.example", scraper="stub"),
]


def _shows(slug: str) -> list[ShowtimeData]:
    return [ShowtimeData(cinema=slug, raw_title="Dune", date=DAY + timedelta(days=3), time=time(21, 0), sala="1")]


def _sync(db, *, garden: bool = True, error: str | None = None) -> None:
    asyncio.run(
        run_sync(
            db,
            as_of_date=DAY,
            cinemas=CINEMAS,
            scraper_results={"garden": _shows("garden") if garden else [], "unical": _shows("unical")},
            scraper_errors={"garden": RuntimeError(error)} if error else None,
        )
    )


@pytest.fixture()
def run_main(db, monkeypatch, tmp_path):
    """The command on the test database: returns its exit code; the summary goes in a file."""
    monkeypatch.setattr(cinema_alert, "init_db", lambda: None)
    monkeypatch.setattr(cinema_alert, "SessionLocal", sessionmaker(bind=db.get_bind()))
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(tmp_path / "summary.md"))
    return main


def test_one_warning_for_each_fault(db, run_main, capsys):
    _sync(db)
    assert run_main() == 0
    codes = []
    for _ in range(4):
        _sync(db, garden=False)
        codes.append(run_main())
    assert codes == [0, 1, 0, 0]  # at the second run in a row, then no more
    assert capsys.readouterr().out.count("::error::Garden: zero film") == 1

    _sync(db)  # it works again: the next fault is a new one
    assert run_main() == 0
    codes = []
    for _ in range(2):
        _sync(db, garden=False)
        codes.append(run_main())
    assert codes == [0, 1]


def test_the_shows_of_a_cinema_that_gives_none_stay(db):
    _sync(db)
    for _ in range(2):
        _sync(db, garden=False)
    garden = db.query(Cinema).filter_by(slug="garden").one()
    assert db.query(Showtime).filter_by(cinema_id=garden.id).count() == 1


def test_a_site_that_does_not_answer_counts_with_the_empty_ones(db, run_main):
    _sync(db)
    _sync(db, error="timeout | del sito\nriprova")
    assert run_main() == 0
    _sync(db, garden=False)
    assert run_main() == 1


def test_the_summary_says_how_each_cinema_went(db, run_main, tmp_path):
    _sync(db)
    _sync(db, error="timeout | del sito\nriprova")
    run_main()
    text = (tmp_path / "summary.md").read_text(encoding="utf-8")
    assert "| Garden | sito non letto | come prima | timeout / del sito riprova |" in text
    assert "| Unical | letto | 1 |  |" in text


def test_a_cinema_no_longer_in_cnv_is_not_reported(db):
    _sync(db)
    old = Cinema(slug="chiuso", name="Chiuso", url="")
    db.add(old)
    db.flush()
    for hour in (1, 2):
        db.add(SyncRun(sync_date=DAY, cinema_id=old.id, status="error", created_at=datetime(2026, 1, 1, hour)))
    db.commit()
    assert [o.name for o in last_outcomes(db)] == ["Garden", "Unical"]
    assert "Chiuso" not in summary(last_outcomes(db))


def test_no_sync_yet(db, run_main):
    assert run_main() == 0
