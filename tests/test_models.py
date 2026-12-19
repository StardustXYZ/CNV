"""Tests for ORM models."""

from __future__ import annotations

from datetime import date, datetime, time, timezone

from app.db.models import Cinema, Film, Showtime


def test_create_film(db):
    film = Film(
        raw_title="Test Film",
        normalized_title="test film",
        first_seen=datetime.now(timezone.utc),
        last_seen=datetime.now(timezone.utc),
    )
    db.add(film)
    db.commit()

    assert film.id is not None


def test_create_cinema_and_showtime(db):
    cinema = Cinema(slug="test-cinema", name="Test Cinema", url="https://example.com")
    film = Film(
        raw_title="Test",
        normalized_title="test",
        first_seen=datetime.now(timezone.utc),
        last_seen=datetime.now(timezone.utc),
    )
    db.add_all([cinema, film])
    db.flush()

    showtime = Showtime(
        film_id=film.id,
        cinema_id=cinema.id,
        date=date.today(),
        time=time(20, 0),
        source_url="https://example.com",
        scraped_at=datetime.now(timezone.utc),
    )
    db.add(showtime)
    db.commit()

    assert showtime.id is not None
    assert len(film.showtimes) == 1
    assert film.showtimes[0].cinema.slug == "test-cinema"


def test_daily_snapshot_and_sync_run(db):
    from app.db.models import DailySnapshot, SyncRun

    cinema = Cinema(slug="garden", name="Cinema Garden", url="https://example.com")
    film = Film(raw_title="Dune", normalized_title="dune")
    db.add_all([cinema, film])
    db.flush()

    snapshot = DailySnapshot(
        sync_date=date(2026, 10, 18),
        cinema_id=cinema.id,
        film_id=film.id,
        showtimes_count=3,
    )
    sync_run = SyncRun(
        sync_date=date(2026, 10, 18),
        cinema_id=cinema.id,
        status="ok",
        showtimes_count=3,
    )
    db.add_all([snapshot, sync_run])
    db.commit()

    assert snapshot.id is not None
    assert snapshot.film.raw_title == "Dune"
    assert snapshot.cinema.slug == "garden"
    assert sync_run.status == "ok"




def test_init_db_drops_what_the_removed_local_app_kept(tmp_path, monkeypatch):
    """An old database has NOT NULL columns that new films no longer set: they must go."""
    import importlib
    import sqlite3

    from sqlalchemy import create_engine
    from sqlalchemy.orm import sessionmaker

    engine_module = importlib.import_module("app.db.engine")
    path = tmp_path / "vecchio.db"
    engine = create_engine(f"sqlite:///{path.as_posix()}")
    monkeypatch.setattr(engine_module, "engine", engine)
    engine_module.init_db()  # the current schema...
    with sessionmaker(bind=engine)() as db:
        db.add(Film(raw_title="Dune", normalized_title="dune", status="in_sala"))
        db.commit()
    with engine.begin() as conn:  # ...plus the columns of the old one, filled for the film that is there
        for ddl in (
            "ALTER TABLE films ADD COLUMN vote VARCHAR(1)",
            "ALTER TABLE films ADD COLUMN letterboxd_exported BOOLEAN NOT NULL DEFAULT 0",
            "ALTER TABLE films ADD COLUMN exported_at DATETIME",
            "ALTER TABLE films ADD COLUMN in_sala_noticed BOOLEAN DEFAULT 0",
            "ALTER TABLE films ADD COLUMN seen_on DATE",
            "ALTER TABLE films ADD COLUMN seen_cinema_id INTEGER REFERENCES cinemas(id)",
            "ALTER TABLE films ADD COLUMN diary_exported BOOLEAN DEFAULT 0",
            "UPDATE films SET vote = 'V'",
        ):
            conn.exec_driver_sql(ddl)

    engine_module.init_db()  # next start of CNV

    columns = {row[1] for row in sqlite3.connect(path).execute("PRAGMA table_info(films)")}
    assert not columns & set(engine_module.LEGACY_FILM_COLUMNS)
    with sessionmaker(bind=engine)() as db:
        assert [f.raw_title for f in db.query(Film)] == ["Dune"]  # the film is still there
        db.add(Film(raw_title="Nuovo", normalized_title="nuovo"))  # and new films can be added
        db.commit()
    engine.dispose()


def test_init_db_turns_the_old_notices_into_one_per_cinema(tmp_path, monkeypatch):
    """The films already announced must not be announced again when the new version starts."""
    import importlib
    from datetime import date

    from sqlalchemy import create_engine, inspect, text
    from sqlalchemy.orm import sessionmaker

    from app.db.models import FilmAnnounced, LeavingGuess

    engine_module = importlib.import_module("app.db.engine")
    engine = create_engine(f"sqlite:///{(tmp_path / 'cnv.db').as_posix()}")
    monkeypatch.setattr(engine_module, "engine", engine)
    engine_module.init_db()
    with engine.begin() as conn:  # as the version before left it, on 19 December
        conn.execute(text("ALTER TABLE films ADD COLUMN in_sala_pushed BOOLEAN DEFAULT 0"))
        conn.execute(text("CREATE TABLE last_days (id INTEGER PRIMARY KEY, film_id INTEGER, last_day DATE, "
                          "found_on DATE, notified BOOLEAN)"))
        for cinema_id, slug in ((1, "andromeda"), (2, "garden")):
            conn.execute(text("INSERT INTO cinemas (id, slug, name, url) VALUES (:i, :s, :s, '')"), {"i": cinema_id, "s": slug})
        for film_id, title, pushed in ((1, "dune", 1), (2, "nuovo", 0)):
            conn.execute(
                text("INSERT INTO films (id, raw_title, normalized_title, status, first_seen, last_seen, is_event, "
                     "consecutive_missing_days, in_sala_pushed) VALUES (:i, :t, :t, 'in_sala', '2026-12-01', "
                     "'2026-12-19', 0, 0, :p)"), {"i": film_id, "t": title, "p": pushed})
        shows = ((1, 1, "2026-12-18"), (1, 1, "2026-12-20"), (1, 2, "2026-12-20"), (2, 1, "2026-12-19"))
        for film_id, cinema_id, day in shows:  # dune reaches the Garden only tomorrow
            conn.execute(text("INSERT INTO showtimes (film_id, cinema_id, date, time, sala, tags, source_url, scraped_at, "
                              "last_seen) VALUES (:f, :c, :d, '21:00:00.000000', '', '', '', '2026-12-19', '2026-12-19')"),
                         {"f": film_id, "c": cinema_id, "d": day})
        conn.execute(text("INSERT INTO daily_snapshots (sync_date, film_id, cinema_id, showtimes_count, created_at) "
                          "VALUES ('2026-12-19', 1, 1, 1, '2026-12-19')"))
        conn.execute(text("INSERT INTO last_days VALUES (5, 1, '2026-12-20', '2026-12-18', 1)"))

    for _ in range(2):  # the second start changes nothing
        engine_module.init_db()
        with sessionmaker(bind=engine)() as db:
            assert [(a.film_id, a.cinema_id) for a in db.query(FilmAnnounced)] == [(1, 1)]
            rows = [(g.film_id, g.cinema_id, g.last_day, g.found_on, g.notified) for g in db.query(LeavingGuess)]
            day = date(2026, 12, 20)
            assert sorted(rows) == [(1, 1, day, date(2026, 12, 18), True), (1, 2, day, date(2026, 12, 18), True)]
    assert "last_days" not in inspect(engine).get_table_names()
    assert "in_sala_pushed" not in {c["name"] for c in inspect(engine).get_columns("films")}
    engine.dispose()
