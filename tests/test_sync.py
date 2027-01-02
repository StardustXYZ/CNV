"""Tests for the sync service and lifecycle scenarios."""

from __future__ import annotations

from datetime import date, datetime, time, timedelta
import pytest

from app.config import CinemaConfig
from app.db.models import Cinema, DailySnapshot, Film, FilmAnnounced, Showtime, SyncRun
from app.scrapers.base import ComingSoonData, ShowtimeData
from app.services.film_status import is_event_film
from app.services.sync import SyncResult, run_sync
from app.services.titles import normalize_title


def test_normalize_basic():
    assert normalize_title("  Il Gladiatore II  ") == "il gladiatore ii"


def test_normalize_accents():
    assert normalize_title("Città di Dio") == "citta di dio"


def test_normalize_punctuation():
    assert normalize_title("Napoli – New York") == "napoli new york"


def test_normalize_apostrophe():
    # Apostrophe and similar chars are stripped
    result = normalize_title("L'Amore è Bello")
    assert "lamore" in result
    assert "bello" in result


# ------------------------------------------------------------------
# Simulated Scenario Tests
# ------------------------------------------------------------------


@pytest.mark.asyncio
async def test_scenario_prevendita_che_diventa_in_sala(db):
    """Scenario 1: Advance pre-sale in the future starts as 'in_uscita'.

    When the date reaches the screening, it transitions to 'in_sala'.
    """
    cinemas = [
        CinemaConfig(slug="andromeda", name="Andromeda River", url="https://example.com", scraper="stub"),
    ]

    # Day 1: 18 October 2026. Showtime is in December 2026 (> today).
    oct_shows = [
        ShowtimeData(
            cinema="andromeda",
            raw_title="AVENGERS: DOOMSDAY - DAL 16 DICEMBRE",
            date=date(2026, 12, 16),
            time=time(20, 30),
            sala="Sala 1",
            source_url="https://example.com/avengers",
        )
    ]
    res_oct = await run_sync(
        db,
        as_of_date=date(2026, 10, 18),
        cinemas=cinemas,
        scraper_results={"andromeda": oct_shows},
    )

    film = db.query(Film).first()
    assert film.raw_title == "AVENGERS: DOOMSDAY"
    assert film.status == "in_uscita"
    assert film.status == "in_uscita"
    assert film.left_theaters_date is None

    # Day 60: 16 December 2026. Showtime is today.
    dec_shows = [
        ShowtimeData(
            cinema="andromeda",
            raw_title="AVENGERS: DOOMSDAY",
            date=date(2026, 12, 16),
            time=time(20, 30),
            sala="Sala 1",
            source_url="https://example.com/avengers",
        )
    ]
    res_dec = await run_sync(
        db,
        as_of_date=date(2026, 12, 16),
        cinemas=cinemas,
        scraper_results={"andromeda": dec_shows},
    )

    db.refresh(film)
    assert film.status == "in_sala"
    assert film.status == "in_sala"

    # Verify state transition was logged
    changes = [c for c in res_dec.status_changes if c.film_id == film.id]
    assert any(c.old_status == "in_uscita" and c.new_status == "in_sala" for c in changes)


@pytest.mark.asyncio
async def test_scenario_sparizione_breve_tolleranza_buchi(db):
    """Scenario 2: Film disappears for 2 days and reappears.

    It should NOT be marked 'uscito', and remain 'in_sala'.
    """
    cinemas = [
        CinemaConfig(slug="andromeda", name="Andromeda River", url="https://example.com", scraper="stub"),
    ]

    # Day 1 (18/10): Film in theater
    day1_shows = [
        ShowtimeData(
            cinema="andromeda",
            raw_title="Parthenope",
            date=date(2026, 10, 18),
            time=time(18, 0),
            sala="Sala 2",
            source_url="https://example.com/parthenope",
        )
    ]
    await run_sync(db, as_of_date=date(2026, 10, 18), cinemas=cinemas, scraper_results={"andromeda": day1_shows})

    film = db.query(Film).first()
    assert film.status == "in_sala"
    assert film.consecutive_missing_days == 0

    # Day 2 (19/10): Missing for 1 day, cinema is open with other films
    other_day2 = [ShowtimeData(cinema="andromeda", raw_title="Altro Film", date=date(2026, 10, 19), time=time(18, 0))]
    await run_sync(db, as_of_date=date(2026, 10, 19), cinemas=cinemas, scraper_results={"andromeda": other_day2})
    db.refresh(film)
    assert film.status == "in_sala"
    assert film.consecutive_missing_days == 1

    # Day 3 (20/10): Missing for 2 days
    other_day3 = [ShowtimeData(cinema="andromeda", raw_title="Altro Film", date=date(2026, 10, 20), time=time(18, 0))]
    await run_sync(db, as_of_date=date(2026, 10, 20), cinemas=cinemas, scraper_results={"andromeda": other_day3})
    db.refresh(film)
    assert film.status == "in_sala"
    assert film.consecutive_missing_days == 2
    assert film.left_theaters_date is None

    # Day 4 (21/10): Reappears!
    day4_shows = [
        ShowtimeData(
            cinema="andromeda",
            raw_title="Parthenope",
            date=date(2026, 10, 21),
            time=time(20, 0),
            sala="Sala 2",
            source_url="https://example.com/parthenope",
        )
    ]
    await run_sync(db, as_of_date=date(2026, 10, 21), cinemas=cinemas, scraper_results={"andromeda": day4_shows})
    db.refresh(film)
    assert film.status == "in_sala"
    assert film.consecutive_missing_days == 0
    assert film.left_theaters_date is None


@pytest.mark.asyncio
async def test_scenario_sparizione_definitiva_7_giorni(db):
    """Scenario 3: Film disappears for 7 consecutive days (default threshold).

    It transitions to 'uscito' and records left_theaters_date.
    """
    cinemas = [
        CinemaConfig(slug="andromeda", name="Andromeda River", url="https://example.com", scraper="stub"),
    ]

    # Day 1 (01/10): Film in theater with standard 7-day weekly programming
    day1_shows = [
        ShowtimeData(
            cinema="andromeda",
            raw_title="Saw X",
            date=date(2026, 10, i),
            time=time(21, 0),
            sala="Sala 1",
            source_url="https://example.com/saw",
        )
        for i in range(1, 8)
    ]
    await run_sync(db, as_of_date=date(2026, 10, 1), cinemas=cinemas, scraper_results={"andromeda": day1_shows})

    film = db.query(Film).first()
    assert film.status == "in_sala"
    assert is_event_film(film) is False

    # Missing from Day 2 to Day 7 (6 days missing -> still in_sala)
    for day_num in range(2, 8):
        current_d = date(2026, 10, day_num)
        # Two shows: a single one, against the six still to come, would be taken for a broken site
        other_shows = [ShowtimeData(cinema="andromeda", raw_title="Altro Film", date=current_d, time=time(h, 0)) for h in (18, 21)]
        await run_sync(db, as_of_date=current_d, cinemas=cinemas, scraper_results={"andromeda": other_shows})
        db.refresh(film)
        assert film.status == "in_sala"
        assert film.consecutive_missing_days == day_num - 1

    # Day 8: 7 consecutive missing syncs reached (threshold N=7)!
    day8 = date(2026, 10, 8)
    other_day8 = [ShowtimeData(cinema="andromeda", raw_title="Altro Film", date=day8, time=time(18, 0))]
    res = await run_sync(db, as_of_date=day8, cinemas=cinemas, scraper_results={"andromeda": other_day8})
    db.refresh(film)
    assert film.status == "uscito"
    # Left on the day of its last screening (the later ones were removed from the site)
    assert film.left_theaters_date == date(2026, 10, 1)

    changes = [c for c in res.status_changes if c.film_id == film.id]
    assert any(c.new_status == "uscito" for c in changes)


@pytest.mark.asyncio
async def test_scenario_evento_3_giorni(db):
    """Scenario 4: Film marked as an EVENT has threshold N=3 days."""
    cinemas = [
        CinemaConfig(slug="andromeda", name="Andromeda River", url="https://example.com", scraper="stub"),
    ]

    # Day 1: Film with EVENTO tag
    day1_shows = [
        ShowtimeData(
            cinema="andromeda",
            raw_title="EVENTO 8 TRAINSPOTTING 30° ANNIVERSARIO",
            date=date(2026, 10, 1),
            time=time(20, 30),
            sala="Sala 1",
            tags=["EVENTO 8"],
            source_url="https://example.com/trainspotting",
        )
    ]
    await run_sync(db, as_of_date=date(2026, 10, 1), cinemas=cinemas, scraper_results={"andromeda": day1_shows})

    film = db.query(Film).first()
    assert film.status == "in_sala"
    assert is_event_film(film) is True
    assert film.is_event is True

    # Day 2: Missing day 1
    other_day2 = [ShowtimeData(cinema="andromeda", raw_title="Altro Film", date=date(2026, 10, 2), time=time(18, 0))]
    await run_sync(db, as_of_date=date(2026, 10, 2), cinemas=cinemas, scraper_results={"andromeda": other_day2})
    db.refresh(film)
    assert film.status == "in_sala"
    assert film.consecutive_missing_days == 1

    # Day 3: Missing day 2
    other_day3 = [ShowtimeData(cinema="andromeda", raw_title="Altro Film", date=date(2026, 10, 3), time=time(18, 0))]
    await run_sync(db, as_of_date=date(2026, 10, 3), cinemas=cinemas, scraper_results={"andromeda": other_day3})
    db.refresh(film)
    assert film.status == "in_sala"
    assert film.consecutive_missing_days == 2

    # Day 4: Missing day 3 -> threshold N=3 reached for event!
    day4 = date(2026, 10, 4)
    other_day4 = [ShowtimeData(cinema="andromeda", raw_title="Altro Film", date=day4, time=time(18, 0))]
    await run_sync(db, as_of_date=day4, cinemas=cinemas, scraper_results={"andromeda": other_day4})
    db.refresh(film)
    assert film.status == "uscito"
    assert film.left_theaters_date == date(2026, 10, 1)  # day of its last screening



@pytest.mark.asyncio
async def test_scenario_scraper_rotto_non_considera_spariti(db):
    """Scenario 5: If a scraper fails or returns 0 shows anomalously,

    films from that cinema are NOT considered missing and not marked 'uscito'.
    """
    cinemas = [
        CinemaConfig(slug="citrigno", name="Cinema Citrigno", url="https://citrigno.example.com", scraper="18tickets"),
        CinemaConfig(slug="andromeda", name="Andromeda River", url="https://andromeda.example.com", scraper="18tickets"),
    ]

    # Day 1: Film 'Zustissia' is playing exclusively at Citrigno
    day1_shows = {
        "citrigno": [
            ShowtimeData(
                cinema="citrigno",
                raw_title="Zustissia",
                date=date(2026, 10, 1),
                time=time(18, 0),
                sala="Sala 1",
                source_url="https://citrigno.example.com/zustissia",
            )
        ],
        "andromeda": [
            ShowtimeData(
                cinema="andromeda",
                raw_title="Another Film",
                date=date(2026, 10, 1),
                time=time(20, 0),
                sala="Sala A",
                source_url="https://andromeda.example.com/another",
            )
        ],
    }
    await run_sync(db, as_of_date=date(2026, 10, 1), cinemas=cinemas, scraper_results=day1_shows)

    film_zustissia = db.query(Film).filter_by(normalized_title="zustissia").first()
    assert film_zustissia.status == "in_sala"

    # Day 2: Citrigno scraper crashes with RuntimeError, while Andromeda succeeds
    day2_andromeda = {
        "andromeda": [
            ShowtimeData(
                cinema="andromeda",
                raw_title="Another Film",
                date=date(2026, 10, 2),
                time=time(20, 0),
                sala="Sala A",
                source_url="https://andromeda.example.com/another",
            )
        ]
    }
    errors = {"citrigno": RuntimeError("503 Service Unavailable")}

    res_day2 = await run_sync(
        db,
        as_of_date=date(2026, 10, 2),
        cinemas=cinemas,
        scraper_results=day2_andromeda,
        scraper_errors=errors,
    )

    db.refresh(film_zustissia)
    # The film must NOT have its missing counter incremented, must remain in_sala
    assert film_zustissia.status == "in_sala"
    assert film_zustissia.consecutive_missing_days == 0
    assert "citrigno" in res_day2.errors

    # Verify audit SyncRun table logged the failure
    citrigno_cinema = db.query(Cinema).filter_by(slug="citrigno").first()
    sync_run = db.query(SyncRun).filter_by(sync_date=date(2026, 10, 2), cinema_id=citrigno_cinema.id).first()
    assert sync_run is not None
    assert sync_run.status == "error"


@pytest.mark.asyncio
async def test_scenario_ricomparsa_dopo_uscito_azzera_data(db):
    """Scenario 6: Film marked 'uscito' returns to theaters.

    Transitions back to 'in_sala' and resets left_theaters_date to None.
    """
    cinemas = [
        CinemaConfig(slug="garden", name="Cinema Garden", url="https://example.com", scraper="garden"),
    ]

    # Pre-existing film that was marked uscito
    film = Film(
        raw_title="Cinecittà",
        normalized_title="cinecitta",
        status="uscito",
        left_theaters_date=date(2026, 9, 30),
        consecutive_missing_days=10,
    )
    db.add(film)
    db.commit()

    # Film reappears with new showtimes today
    today = date(2026, 10, 18)
    garden_shows = [
        ShowtimeData(
            cinema="Cinema Garden",
            raw_title="Cinecittà",
            date=today,
            time=time(21, 0),
            sala="Sala Garden",
            source_url="https://example.com/cinecitta",
        )
    ]
    res = await run_sync(
        db,
        as_of_date=today,
        cinemas=cinemas,
        scraper_results={"garden": garden_shows},
    )

    db.refresh(film)
    assert film.status == "in_sala"
    assert film.left_theaters_date is None
    assert film.left_theaters_date is None
    assert film.consecutive_missing_days == 0

    reappeared_changes = [c for c in res.status_changes if c.change_type == "reappeared"]
    assert len(reappeared_changes) == 1
    assert reappeared_changes[0].film_id == film.id


@pytest.mark.asyncio
async def test_scenario_daily_snapshots(db):
    """Scenario 7: Daily snapshots table accurately records film presence per cinema."""
    cinemas = [
        CinemaConfig(slug="garden", name="Cinema Garden", url="https://example.com", scraper="garden"),
        CinemaConfig(slug="citrigno", name="Cinema Citrigno", url="https://example.com", scraper="18tickets"),
    ]

    sync_d = date(2026, 10, 18)
    scraped = {
        "garden": [
            ShowtimeData(cinema="Cinema Garden", raw_title="Film 1", date=sync_d, time=time(18, 0)),
            ShowtimeData(cinema="Cinema Garden", raw_title="Film 1", date=sync_d, time=time(20, 30)),
        ],
        "citrigno": [
            ShowtimeData(cinema="citrigno", raw_title="Film 2", date=sync_d, time=time(19, 0)),
        ],
    }

    res = await run_sync(db, as_of_date=sync_d, cinemas=cinemas, scraper_results=scraped)
    assert res.snapshots_created == 2

    # Verify query on DailySnapshot table
    snaps = db.query(DailySnapshot).filter_by(sync_date=sync_d).all()
    assert len(snaps) == 2

    garden_snap = [s for s in snaps if s.cinema.slug == "garden"][0]
    assert garden_snap.film.raw_title == "Film 1"
    assert garden_snap.showtimes_count == 2

    citrigno_snap = [s for s in snaps if s.cinema.slug == "citrigno"][0]
    assert citrigno_snap.film.raw_title == "Film 2"
    assert citrigno_snap.showtimes_count == 1

    # Second sync on same day: snapshots are updated, not created
    res2 = await run_sync(db, as_of_date=sync_d, cinemas=cinemas, scraper_results=scraped)
    assert res2.snapshots_created == 0
    assert res2.snapshots_updated == 2

    # Verify at most one snapshot per (sync_date, cinema_id, film_id)
    all_snaps = db.query(DailySnapshot).filter_by(sync_date=sync_d).all()
    keys = [(s.sync_date, s.cinema_id, s.film_id) for s in all_snaps]
    assert len(keys) == len(set(keys))

    # If Film 1 is purged or no longer present today, its snapshot is cleaned up
    scraped_only_film2 = {
        "garden": [ShowtimeData(cinema="Cinema Garden", raw_title="Altro Film", date=sync_d, time=time(18, 0))],
        "citrigno": [ShowtimeData(cinema="citrigno", raw_title="Film 2", date=sync_d, time=time(19, 0))],
    }
    await run_sync(db, as_of_date=sync_d, cinemas=cinemas, scraper_results=scraped_only_film2)
    snaps_after = db.query(DailySnapshot).filter_by(sync_date=sync_d).all()
    film1_snaps = [s for s in snaps_after if s.film.raw_title == "Film 1"]
    assert len(film1_snaps) == 0


@pytest.mark.asyncio
async def test_scenario_avengers_scarta_spettacoli_precedenti_release_from(db):
    """Problem 1: 'DAL 16 DICEMBRE' extracts release_from, and sync discards earlier showtimes."""
    cinemas = [
        CinemaConfig(slug="garden", name="Cinema Garden", url="https://example.com", scraper="garden"),
    ]

    # Garden has showtimes on Oct 23, Oct 24 (phantom shows), and Dec 16 (real release)
    shows = [
        ShowtimeData(
            cinema="garden",
            raw_title="AVENGERS: DOOMSDAY - DAL 16 DICEMBRE",
            date=date(2026, 10, 23),
            time=time(21, 30),
            sala="Sala Garden",
        ),
        ShowtimeData(
            cinema="garden",
            raw_title="AVENGERS: DOOMSDAY - DAL 16 DICEMBRE",
            date=date(2026, 10, 24),
            time=time(18, 45),
            sala="Sala A",
        ),
        ShowtimeData(
            cinema="garden",
            raw_title="AVENGERS: DOOMSDAY - DAL 16 DICEMBRE",
            date=date(2026, 12, 16),
            time=time(21, 0),
            sala="Sala Garden",
        ),
    ]

    res = await run_sync(
        db,
        as_of_date=date(2026, 10, 18),
        cinemas=cinemas,
        scraper_results={"garden": shows},
    )

    film = db.query(Film).first()
    assert film.raw_title == "AVENGERS: DOOMSDAY"
    # Showtimes prior to Dec 16 were discarded: only 1 showtime remaining (Dec 16)
    saved_shows = db.query(Showtime).filter_by(film_id=film.id).all()
    assert len(saved_shows) == 1
    assert saved_shows[0].date == date(2026, 12, 16)

    # Film is strictly in the future compared to 18/10 -> in_uscita!
    assert film.status == "in_uscita"
    assert film.status == "in_uscita"


@pytest.mark.asyncio
async def test_scenario_due_sync_stesso_giorno_non_aumentano_assenza(db):
    """Problem 2A: Two syncs executed on the same day do not increase consecutive missing days."""
    cinemas = [
        CinemaConfig(slug="andromeda", name="Andromeda", url="https://example.com", scraper="stub"),
    ]

    # Day 1 (01/10): Film is seen
    day1_shows = [ShowtimeData(cinema="andromeda", raw_title="Il Gladiatore", date=date(2026, 10, 1), time=time(20, 0))]
    await run_sync(db, as_of_date=date(2026, 10, 1), cinemas=cinemas, scraper_results={"andromeda": day1_shows})

    film = db.query(Film).first()
    assert film.consecutive_missing_days == 0
    assert film.last_seen_date == date(2026, 10, 1)

    # Day 2 (02/10), Sync 1: Film is absent -> absence is 1 day
    other_shows = [ShowtimeData(cinema="andromeda", raw_title="Altro Film", date=date(2026, 10, 2), time=time(20, 0))]
    await run_sync(db, as_of_date=date(2026, 10, 2), cinemas=cinemas, scraper_results={"andromeda": other_shows})
    db.refresh(film)
    assert film.consecutive_missing_days == 1
    assert film.last_seen_date == date(2026, 10, 1)

    # Day 2 (02/10), Sync 2 (second sync on the SAME day):
    # Absence MUST remain 1 day, NOT increase to 2!
    await run_sync(db, as_of_date=date(2026, 10, 2), cinemas=cinemas, scraper_results={"andromeda": other_shows})
    db.refresh(film)
    assert film.consecutive_missing_days == 1
    assert film.status == "in_sala"


@pytest.mark.asyncio
async def test_scenario_sync_ogni_3_giorni_calcolo_corretto(db):
    """Problem 2B: A sync every 3 days calculates 3 calendar days of absence, not 1 sync."""
    cinemas = [
        CinemaConfig(slug="andromeda", name="Andromeda", url="https://example.com", scraper="stub"),
    ]

    # Day 1 (01/10): Film Regular and Film Event are both present
    day1_shows = [
        ShowtimeData(cinema="andromeda", raw_title="Film Regolare", date=date(2026, 10, 1), time=time(18, 0)),
        ShowtimeData(
            cinema="andromeda",
            raw_title="Film Evento Speciale",
            tags=["ANTEPRIMA"],
            date=date(2026, 10, 1),
            time=time(21, 0),
        ),
    ]
    await run_sync(db, as_of_date=date(2026, 10, 1), cinemas=cinemas, scraper_results={"andromeda": day1_shows})

    film_reg = db.query(Film).filter_by(raw_title="Film Regolare").one()
    film_evt = db.query(Film).filter_by(raw_title="Film Evento Speciale").one()
    assert is_event_film(film_reg) is False
    assert is_event_film(film_evt) is True

    # Next sync is on Day 4 (04/10) — 3 calendar days later without sync in between!
    day4_shows = [ShowtimeData(cinema="andromeda", raw_title="Altro Film", date=date(2026, 10, 4), time=time(18, 0))]
    await run_sync(db, as_of_date=date(2026, 10, 4), cinemas=cinemas, scraper_results={"andromeda": day4_shows})

    db.refresh(film_reg)
    db.refresh(film_evt)

    # Both films have 3 days of absence (04/10 - 01/10 = 3 days)
    assert film_reg.consecutive_missing_days == 3
    assert film_evt.consecutive_missing_days == 3

    # Film Event reached threshold 3 -> 'uscito'
    assert film_evt.status == "uscito"
    assert film_evt.left_theaters_date == date(2026, 10, 1)  # day of its last screening

    # Film Regular (threshold 7) -> still 'in_sala'
    assert film_reg.status == "in_sala"
    assert film_reg.left_theaters_date is None


@pytest.mark.asyncio
async def test_scenario_rimozione_euristica_programmazione_breve(db):
    """Problem 3: A film with a short run (<= 4 days) without explicit event tags is NOT an event."""
    cinemas = [
        CinemaConfig(slug="andromeda", name="Andromeda", url="https://example.com", scraper="stub"),
    ]

    # Film only programmed for 2 days, but has NO tags like EVENTO, film evento, ANTEPRIMA
    day1_shows = [
        ShowtimeData(cinema="andromeda", raw_title="Cineforum Normale", date=date(2026, 10, 1), time=time(18, 0)),
        ShowtimeData(cinema="andromeda", raw_title="Cineforum Normale", date=date(2026, 10, 2), time=time(18, 0)),
    ]
    await run_sync(db, as_of_date=date(2026, 10, 1), cinemas=cinemas, scraper_results={"andromeda": day1_shows})

    film = db.query(Film).first()
    # It must NOT be marked as an event
    assert is_event_film(film) is False
    assert film.is_event is False

    # Day 5 (05/10): 4 days after last seen date (01/10)
    day5_shows = [ShowtimeData(cinema="andromeda", raw_title="Altro Film", date=date(2026, 10, 5), time=time(18, 0))]
    await run_sync(db, as_of_date=date(2026, 10, 5), cinemas=cinemas, scraper_results={"andromeda": day5_shows})

    db.refresh(film)
    assert film.consecutive_missing_days == 4
    # Because threshold is 7 (not 3), it must STILL be in_sala!
    assert film.status == "in_sala"


@pytest.mark.asyncio
async def test_scenario_titolo_con_dal_non_scarta_spettacoli(db):
    """A title containing 'DAL' (e.g. 'LONTANO DAL MARE') keeps all its showtimes."""
    cinemas = [
        CinemaConfig(slug="andromeda", name="Andromeda", url="https://example.com", scraper="stub"),
    ]
    shows = [
        ShowtimeData(cinema="andromeda", raw_title="LONTANO DAL MARE", date=date(2026, 10, 23), time=time(18, 0)),
        ShowtimeData(cinema="andromeda", raw_title="PRADA 2", date=date(2026, 10, 23), time=time(21, 0)),
    ]
    res = await run_sync(db, as_of_date=date(2026, 10, 23), cinemas=cinemas, scraper_results={"andromeda": shows})

    assert res.showtimes == 2
    assert db.query(Showtime).count() == 2
    assert {f.status for f in db.query(Film).all()} == {"in_sala"}


@pytest.mark.asyncio
async def test_scenario_scraper_rotto_non_resuscita_film_usciti(db):
    """A failing scraper protects only its latest programming, not films that already left."""
    cinemas = [
        CinemaConfig(slug="andromeda", name="Andromeda", url="https://example.com", scraper="stub"),
    ]

    # 01/09: 'Vecchio Film' is playing
    day1 = [ShowtimeData(cinema="andromeda", raw_title="Vecchio Film", date=date(2026, 9, 1), time=time(18, 0))]
    await run_sync(db, as_of_date=date(2026, 9, 1), cinemas=cinemas, scraper_results={"andromeda": day1})

    # 21/09: only 'Altro Film' is playing -> 'Vecchio Film' missing for 20 days -> 'uscito'
    day2 = [ShowtimeData(cinema="andromeda", raw_title="Altro Film", date=date(2026, 9, 21), time=time(18, 0))]
    await run_sync(db, as_of_date=date(2026, 9, 21), cinemas=cinemas, scraper_results={"andromeda": day2})

    vecchio = db.query(Film).filter_by(normalized_title="vecchio film").one()
    altro = db.query(Film).filter_by(normalized_title="altro film").one()
    assert vecchio.status == "uscito"

    # 22/09: the scraper fails
    res = await run_sync(
        db,
        as_of_date=date(2026, 9, 22),
        cinemas=cinemas,
        scraper_errors={"andromeda": RuntimeError("timeout")},
    )

    db.refresh(vecchio)
    db.refresh(altro)
    # 'Vecchio Film' stays 'uscito' with its original exit date
    assert vecchio.status == "uscito"
    assert vecchio.left_theaters_date == date(2026, 9, 1)  # day of its last screening
    assert not any(c.change_type == "reappeared" for c in res.status_changes)
    # 'Altro Film' (latest programming of the failed cinema) is still protected
    assert altro.status == "in_sala"
    assert altro.consecutive_missing_days == 0


@pytest.mark.asyncio
async def test_run_sync_uses_scraper_registry(db, monkeypatch):
    """Without injected results, run_sync instantiates the scraper registered in cinemas.yaml."""
    from app.scrapers.garden import CinemaGardenScraper

    fake_shows = [
        ShowtimeData(
            cinema="garden",
            raw_title="AVENGERS: DOOMSDAY (2H30')",
            date=date(2026, 10, 23),
            time=time(21, 0),
            sala="Sala Garden",
            source_url="https://www.cinemagarden.net/sala.aspx?p=3042",
        )
    ]

    async def fake_scrape(self):
        return fake_shows

    monkeypatch.setattr(CinemaGardenScraper, "scrape", fake_scrape)
    cinemas = [CinemaConfig(slug="garden", name="Cinema Garden", url="https://example.com", scraper="garden")]

    res = await run_sync(db, as_of_date=date(2026, 10, 23), cinemas=cinemas, delay_between_cinemas=0, coming_soon=[])

    assert res.errors == {}
    assert res.showtimes == 1
    film = db.query(Film).one()
    assert film.raw_title == "AVENGERS: DOOMSDAY"
    assert film.status == "in_sala"


@pytest.mark.asyncio
async def test_run_sync_scraper_sconosciuto_registrato_come_errore(db):
    """An unknown scraper name is reported as an error and its films are not considered missing."""
    good = [CinemaConfig(slug="andromeda", name="Andromeda", url="https://example.com", scraper="stub")]
    day1 = [ShowtimeData(cinema="andromeda", raw_title="Film A", date=date(2026, 10, 1), time=time(18, 0))]
    await run_sync(db, as_of_date=date(2026, 10, 1), cinemas=good, scraper_results={"andromeda": day1})

    broken = [CinemaConfig(slug="andromeda", name="Andromeda", url="https://example.com", scraper="inesistente")]
    # 4 days later: within the 7-day protection of a failing cinema
    res = await run_sync(db, as_of_date=date(2026, 10, 5), cinemas=broken, delay_between_cinemas=0, coming_soon=[])

    assert "inesistente" in res.errors["andromeda"]
    sync_run = db.query(SyncRun).filter_by(sync_date=date(2026, 10, 5)).one()
    assert sync_run.status == "error"
    film = db.query(Film).one()
    assert film.status == "in_sala"
    assert film.consecutive_missing_days == 0


@pytest.mark.asyncio
async def test_run_sync_non_inizializza_il_db_globale(db, monkeypatch):
    """run_sync works only on the session it receives and never touches the app database."""
    import importlib

    # app.db re-exports the `engine` object, which shadows the submodule as an attribute
    engine_module = importlib.import_module("app.db.engine")

    def fail_init_db():
        raise AssertionError("run_sync must not call init_db")

    monkeypatch.setattr(engine_module, "init_db", fail_init_db)
    cinemas = [CinemaConfig(slug="andromeda", name="Andromeda", url="https://example.com", scraper="stub")]
    shows = [ShowtimeData(cinema="andromeda", raw_title="Film A", date=date(2026, 10, 1), time=time(18, 0))]

    res = await run_sync(db, as_of_date=date(2026, 10, 1), cinemas=cinemas, scraper_results={"andromeda": shows})
    assert res.showtimes == 1


# ------------------------------------------------------------------
# Cancelled or moved shows, and "DAL <data>" limited to its cinema
# ------------------------------------------------------------------

TWO_CINEMAS = [
    CinemaConfig(slug="andromeda", name="Andromeda", url="https://example.com", scraper="stub"),
    CinemaConfig(slug="garden", name="Garden", url="https://example.com", scraper="stub"),
]


def _shows(db, slug):
    return sorted(
        (str(s.date), s.time.strftime("%H:%M"), s.sala)
        for s in db.query(Showtime).join(Cinema).filter(Cinema.slug == slug)
    )


@pytest.mark.asyncio
async def test_cancelled_and_moved_shows_are_removed(db):
    day1 = {
        "andromeda": [
            ShowtimeData("andromeda", "CLAYFACE", date(2026, 10, 22), time(21, 0), sala="Sala 1"),
            ShowtimeData("andromeda", "CLAYFACE", date(2026, 10, 23), time(21, 0), sala="Sala 1"),
            ShowtimeData("andromeda", "MAMMINA", date(2026, 10, 24), time(18, 0), sala="Sala 2"),
        ],
        "garden": [ShowtimeData("garden", "ZUSTISSIA", date(2026, 10, 22), time(18, 30), sala="Sala B")],
    }
    await run_sync(db, as_of_date=date(2026, 10, 20), cinemas=TWO_CINEMAS, scraper_results=day1, coming_soon=[])

    # Next day Andromeda moved the 22/10 show to Sala 2 and cancelled Mammina; Garden is unchanged
    day2 = {
        "andromeda": [
            ShowtimeData("andromeda", "CLAYFACE", date(2026, 10, 22), time(21, 0), sala="Sala 2"),
            ShowtimeData("andromeda", "CLAYFACE", date(2026, 10, 23), time(21, 0), sala="Sala 1"),
        ],
        "garden": day1["garden"],
    }
    res = await run_sync(db, as_of_date=date(2026, 10, 21), cinemas=TWO_CINEMAS, scraper_results=day2, coming_soon=[])

    assert _shows(db, "andromeda") == [("2026-10-22", "21:00", "Sala 2"), ("2026-10-23", "21:00", "Sala 1")]
    assert _shows(db, "garden") == [("2026-10-22", "18:30", "Sala B")]
    assert res.showtimes_removed == 2


@pytest.mark.asyncio
async def test_started_shows_stay_and_late_shows_count_as_upcoming(db):
    cinemas = TWO_CINEMAS[:1]
    day = date(2026, 10, 21)
    listed = [
        ShowtimeData("andromeda", "CLAYFACE", day, time(18, 0)),
        ShowtimeData("andromeda", "CLAYFACE", day, time(22, 0)),
        ShowtimeData("andromeda", "CLAYFACE", day, time(0, 30)),  # tonight after midnight
        ShowtimeData("andromeda", "ALTRO", day + timedelta(days=1), time(21, 0)),
    ]
    await run_sync(db, as_of_date=day, cinemas=cinemas, scraper_results={"andromeda": listed}, coming_soon=[])

    # At 20:00 the page no longer lists any Clayface show of today
    res = await run_sync(
        db, as_of_date=day, cinemas=cinemas, scraper_results={"andromeda": listed[3:]}, coming_soon=[],
        local_now=datetime(2026, 10, 21, 20, 0),
    )
    # 18:00 already took place and stays as history; 22:00 and 00:30 were cancelled
    assert _shows(db, "andromeda") == [("2026-10-21", "18:00", None), ("2026-10-22", "21:00", None)]
    assert res.showtimes_removed == 2


@pytest.mark.asyncio
async def test_failed_cinema_keeps_its_shows(db):
    shows = {"andromeda": [ShowtimeData("andromeda", "CLAYFACE", date(2026, 10, 25), time(21, 0))]}
    await run_sync(db, as_of_date=date(2026, 10, 20), cinemas=TWO_CINEMAS[:1], scraper_results=shows, coming_soon=[])

    await run_sync(
        db, as_of_date=date(2026, 10, 21), cinemas=TWO_CINEMAS[:1], scraper_results={}, coming_soon=[],
        scraper_errors={"andromeda": RuntimeError("timeout")},
    )
    assert _shows(db, "andromeda") == [("2026-10-25", "21:00", None)]


@pytest.mark.asyncio
async def test_release_date_in_title_only_applies_to_its_cinema(db):
    shows = {
        # Andromeda has an early screening on 15/12
        "andromeda": [ShowtimeData("andromeda", "AVENGERS: DOOMSDAY", date(2026, 12, 15), time(20, 0))],
        # Garden writes "DAL 16 DICEMBRE" and also lists a show before that date
        "garden": [
            ShowtimeData("garden", "AVENGERS: DOOMSDAY - DAL 16 DICEMBRE", date(2026, 12, 10), time(21, 0)),
            ShowtimeData("garden", "AVENGERS: DOOMSDAY - DAL 16 DICEMBRE", date(2026, 12, 17), time(21, 0)),
        ],
    }
    await run_sync(db, as_of_date=date(2026, 12, 1), cinemas=TWO_CINEMAS, scraper_results=shows, coming_soon=[])

    assert _shows(db, "andromeda") == [("2026-12-15", "20:00", None)]
    assert _shows(db, "garden") == [("2026-12-17", "21:00", None)]
    assert db.query(Film).count() == 1


@pytest.mark.asyncio
async def test_release_date_in_title_keeps_the_shows_already_run(db):
    """A preview really shown on the 15th stays when the title becomes "DAL 16 DICEMBRE"."""
    cinemas = TWO_CINEMAS[1:]
    preview = ShowtimeData("garden", "AVENGERS: DOOMSDAY", date(2026, 12, 15), time(20, 0))
    phantom = ShowtimeData("garden", "AVENGERS: DOOMSDAY", date(2026, 12, 17), time(20, 0))
    await run_sync(db, as_of_date=date(2026, 12, 15), cinemas=cinemas,
                   scraper_results={"garden": [preview, phantom]}, coming_soon=[])
    later = [ShowtimeData("garden", "AVENGERS: DOOMSDAY - DAL 18 DICEMBRE", date(2026, 12, 18), time(21, 0))]
    await run_sync(db, as_of_date=date(2026, 12, 16), cinemas=cinemas,
                   scraper_results={"garden": later}, coming_soon=[])
    assert _shows(db, "garden") == [("2026-12-15", "20:00", None), ("2026-12-18", "21:00", None)]


# ------------------------------------------------------------------
# Status from recent shows, events, closed or broken cinemas
# ------------------------------------------------------------------

ONE_CINEMA = TWO_CINEMAS[:1]


async def _sync_day(db, day, shows, **kwargs):
    return await run_sync(
        db, as_of_date=day, cinemas=ONE_CINEMA, scraper_results={"andromeda": shows}, coming_soon=[], **kwargs
    )


@pytest.mark.asyncio
async def test_film_back_in_presale_is_coming_soon_not_in_theaters(db):
    await _sync_day(db, date(2026, 10, 1), [ShowtimeData("andromeda", "DUNE", date(2026, 10, 1), time(21, 0))])
    await _sync_day(db, date(2026, 10, 20), [ShowtimeData("andromeda", "ALTRO", date(2026, 10, 20), time(21, 0))])
    dune = db.query(Film).filter_by(normalized_title="dune").one()
    assert dune.status == "uscito"

    res = await _sync_day(db, date(2026, 11, 1), [
        ShowtimeData("andromeda", "DUNE", date(2026, 12, 10), time(21, 0)),
        ShowtimeData("andromeda", "ALTRO", date(2026, 11, 1), time(21, 0)),
    ])
    db.refresh(dune)
    assert dune.status == "in_uscita"
    assert dune.left_theaters_date is None
    change = next(c for c in res.status_changes if c.film_id == dune.id)
    assert change.details == "Torna in programmazione dal 10/12"

    # On 10/12 it is in theaters again
    await _sync_day(db, date(2026, 12, 10), [ShowtimeData("andromeda", "DUNE", date(2026, 12, 10), time(21, 0))])
    db.refresh(dune)
    assert dune.status == "in_sala"


@pytest.mark.asyncio
async def test_a_preview_does_not_make_the_whole_film_an_event(db):
    await _sync_day(db, date(2026, 12, 15), [
        ShowtimeData("andromeda", "DUNE", date(2026, 12, 15), time(20, 0), tags=["#ANTEPRIMA"]),
        ShowtimeData("andromeda", "DUNE", date(2026, 12, 16), time(21, 0)),
    ])
    dune = db.query(Film).one()
    assert dune.is_event is False

    # A 4-day gap: with the 7-day threshold of a regular film it is still in theaters
    await _sync_day(db, date(2026, 12, 20), [ShowtimeData("andromeda", "ALTRO", date(2026, 12, 20), time(21, 0))])
    db.refresh(dune)
    assert dune.status == "in_sala"


@pytest.mark.asyncio
async def test_event_only_in_the_title_is_still_an_event(db):
    await _sync_day(db, date(2026, 10, 19), [
        ShowtimeData("andromeda", "EVENTO 8 TRAINSPOTTING", date(2026, 10, 19), time(21, 45)),
    ])
    film = db.query(Film).one()
    assert film.is_event is True
    assert "EVENTO" in db.query(Showtime).one().tags


@pytest.mark.asyncio
async def test_event_flag_follows_the_current_programme(db):
    # Event screenings in October, then a regular run in November
    await _sync_day(db, date(2026, 10, 19), [
        ShowtimeData("andromeda", "TRAINSPOTTING", date(2026, 10, 19), time(21, 45), tags=["EVENTO 8"]),
    ])
    film = db.query(Film).one()
    assert film.is_event is True

    await _sync_day(db, date(2026, 11, 10), [
        ShowtimeData("andromeda", "TRAINSPOTTING", date(2026, 11, 10), time(21, 30)),
        ShowtimeData("andromeda", "TRAINSPOTTING", date(2026, 11, 11), time(21, 30)),
    ])
    db.refresh(film)
    assert film.is_event is False


@pytest.mark.asyncio
async def test_closed_cinema_is_not_an_error_and_its_films_leave(db):
    await _sync_day(db, date(2026, 6, 1), [ShowtimeData("andromeda", "FILM ESTIVO", date(2026, 6, 1), time(21, 0))])

    # Summer closure: no shows, and none were scheduled
    res = await _sync_day(db, date(2026, 6, 10), [])
    assert res.errors == {}
    assert db.query(SyncRun).filter_by(sync_date=date(2026, 6, 10)).one().status == "ok"
    assert db.query(Film).one().status == "uscito"


@pytest.mark.asyncio
async def test_zero_shows_with_shows_still_scheduled_is_an_anomaly(db):
    await _sync_day(db, date(2026, 10, 20), [ShowtimeData("andromeda", "CLAYFACE", date(2026, 10, 25), time(21, 0))])

    res = await _sync_day(db, date(2026, 10, 21), [])
    assert "ne erano in programma 1" in res.errors["andromeda"]
    assert db.query(Showtime).count() == 1  # nothing removed from a page that looks broken
    assert db.query(Film).one().status == "in_uscita"


def _evenings(title, first, count):
    return [ShowtimeData("andromeda", title, first + timedelta(days=i), time(21, 0)) for i in range(count)]


@pytest.mark.asyncio
async def test_hardly_any_shows_left_of_many_is_an_anomaly(db):
    await _sync_day(db, date(2026, 10, 20), _evenings("CLAYFACE", date(2026, 10, 21), 9))

    res = await _sync_day(db, date(2026, 10, 21), _evenings("MENU", date(2026, 10, 21), 2))
    assert "2 spettacoli" in res.errors["andromeda"] and "ne erano in programma 9" in res.errors["andromeda"]
    assert db.query(Showtime).count() == 9  # the good ones stay, the wrong ones do not come in
    assert db.query(SyncRun).order_by(SyncRun.id.desc()).first().status == "drop_anomaly"

    res = await _sync_day(db, date(2026, 10, 22), _evenings("CLAYFACE", date(2026, 10, 22), 8))
    assert not res.errors  # the site is back


@pytest.mark.asyncio
async def test_fewer_shows_are_believed_when_it_can_be_true(db):
    await _sync_day(db, date(2026, 10, 20), _evenings("CLAYFACE", date(2026, 10, 21), 8))
    res = await _sync_day(db, date(2026, 10, 20), _evenings("CLAYFACE", date(2026, 10, 21), 2))  # a quarter
    assert not res.errors and db.query(Showtime).count() == 2
    await _sync_day(db, date(2026, 10, 20), _evenings("CLAYFACE", date(2026, 10, 21), 4))
    res = await _sync_day(db, date(2026, 10, 20), _evenings("CLAYFACE", date(2026, 10, 21), 1)[:1])  # few from the start
    assert not res.errors


@pytest.mark.parametrize("url, kept", [
    ("https://x.it/film?id=1&d=2", True), ("http://x.it/", True), (" https://x.it/a ", True),
    ("javascript:alert(1)", False), ("intent://x#Intent;end", False), ("/film/1", False), ("https://", False),
    ("https://x.it/a\nb", False), ("https://[x", False), ("", False),
])
def test_only_links_of_the_web_come_in_from_the_sites(url, kept):
    expected = url.strip() if kept else ""
    show = ShowtimeData("a", "F", date(2026, 10, 1), time(21, 0), source_url=url, booking_url=url)
    assert (show.source_url, show.booking_url) == (expected, expected)
    assert ComingSoonData("a", "F", source_url=url).source_url == expected


@pytest.mark.asyncio
async def test_protection_of_a_broken_cinema_ends_after_the_threshold(db):
    await _sync_day(db, date(2026, 10, 1), [ShowtimeData("andromeda", "FILM A", date(2026, 10, 1), time(18, 0))])
    film = db.query(Film).one()

    broken = {"andromeda": RuntimeError("sito cambiato")}
    await _sync_day(db, date(2026, 10, 6), [], scraper_errors=broken)
    db.refresh(film)
    assert film.status == "in_sala"  # 5 days of failures: still protected
    assert film.last_seen_date == date(2026, 10, 1)  # but not "seen" while the site is down

    await _sync_day(db, date(2026, 10, 9), [], scraper_errors=broken)
    db.refresh(film)
    assert film.status == "uscito"  # 8 days: protection over, not seen since 1/10


@pytest.mark.asyncio
async def test_booking_link_is_saved_and_updated(db):
    show = ShowtimeData("andromeda", "CLAYFACE", date(2026, 10, 22), time(21, 0), booking_url="https://x/1")
    await _sync_day(db, date(2026, 10, 20), [show])
    assert db.query(Showtime).one().booking_url == "https://x/1"

    show.booking_url = "https://x/2"
    await _sync_day(db, date(2026, 10, 21), [show])
    db.expire_all()
    assert db.query(Showtime).one().booking_url == "https://x/2"


@pytest.mark.asyncio
async def test_leaving_theaters_makes_a_return_news_again(db):
    await _sync_day(db, date(2026, 10, 1), [ShowtimeData("andromeda", "DUNE", date(2026, 10, 1), time(21, 0))])
    dune = db.query(Film).filter_by(normalized_title="dune").one()
    cinema_id = dune.showtimes[0].cinema_id
    db.add(FilmAnnounced(film_id=dune.id, cinema_id=cinema_id))  # phone notified
    db.commit()

    await _sync_day(db, date(2026, 10, 20), [ShowtimeData("andromeda", "ALTRO", date(2026, 10, 20), time(21, 0))])
    db.refresh(dune)
    assert dune.status == "uscito" and not dune.announced

    await _sync_day(db, date(2026, 12, 10), [ShowtimeData("andromeda", "DUNE", date(2026, 12, 10), time(21, 0))])
    db.refresh(dune)
    assert dune.status == "in_sala" and not dune.announced  # the phone is told again


@pytest.mark.asyncio
async def test_a_film_back_at_one_cinema_is_news_there_again(db):
    """Dune leaves the Garden and stays at Andromeda: its return is news for who follows only the Garden."""
    def dune(slug, day):
        return ShowtimeData(slug, "DUNE", day, time(21, 0))

    async def told_after(day, **shows):
        await run_sync(db, as_of_date=day, cinemas=TWO_CINEMAS, scraper_results=shows, coming_soon=[])
        db.expire_all()
        film = db.query(Film).filter_by(normalized_title="dune").one()
        return film, sorted(a.cinema.slug for a in film.announced)

    first = date(2026, 10, 1)
    film, _ = await told_after(first, andromeda=[dune("andromeda", first)], garden=[dune("garden", first)])
    db.add_all([FilmAnnounced(film_id=film.id, cinema_id=s.cinema_id) for s in film.showtimes])
    db.commit()

    for day, told in ((date(2026, 10, 8), ["andromeda", "garden"]),  # a week without it: not gone yet
                      (date(2026, 10, 9), ["andromeda"])):
        other = [ShowtimeData("garden", "ALTRO", day, time(21, 0))]
        assert (await told_after(day, andromeda=[dune("andromeda", day)], garden=other))[1] == told


def test_cinemas_not_updated(db):
    from app.db.models import Cinema, SyncRun
    from app.services.sync import cinemas_not_updated

    ok, broken, never, empty = (Cinema(slug=s, name=s, url="https://x") for s in ("ok", "broken", "never", "empty"))
    db.add_all([ok, broken, never, empty])
    db.flush()
    day = date(2026, 11, 9)
    db.add_all([
        SyncRun(sync_date=day - timedelta(days=1), cinema_id=ok.id, status="error", created_at=datetime(2026, 11, 8, 2)),
        SyncRun(sync_date=day, cinema_id=ok.id, status="ok", created_at=datetime(2026, 11, 9, 2)),  # fine again
        SyncRun(sync_date=day - timedelta(days=2), cinema_id=broken.id, status="ok", created_at=datetime(2026, 11, 7, 2)),
        SyncRun(sync_date=day, cinema_id=broken.id, status="error", created_at=datetime(2026, 11, 9, 2)),
        SyncRun(sync_date=day, cinema_id=never.id, status="error", created_at=datetime(2026, 11, 9, 2)),
        SyncRun(sync_date=day, cinema_id=empty.id, status="empty_anomaly", created_at=datetime(2026, 11, 9, 2)),
    ])
    db.commit()

    assert [(c.slug, d) for c, d in cinemas_not_updated(db)] == [
        ("broken", day - timedelta(days=2)), ("empty", None), ("never", None),
    ]


def test_all_cinemas_failed_only_when_no_cinema_was_read():
    from app import sync as sync_cli
    from app.config import settings

    slugs = [cfg.slug for cfg in settings.CINEMAS]
    assert len(slugs) > 1
    assert sync_cli.all_cinemas_failed(SyncResult(errors={s: "timeout" for s in slugs})) is True
    assert sync_cli.all_cinemas_failed(SyncResult(errors={slugs[0]: "timeout"})) is False  # one site down
    assert sync_cli.all_cinemas_failed(SyncResult(errors={"cosenzacinema (prossimamente)": "x"})) is False
    assert sync_cli.all_cinemas_failed(SyncResult()) is False
