"""Tests for TMDB matching and duplicate merging (TMDB is replaced by a fake searcher)."""

from __future__ import annotations

from datetime import date, datetime, time, timedelta, timezone

import httpx
import pytest

from app.config import CinemaConfig
from app.db.models import DailySnapshot, Film, FilmAlias, FilmMerge, Showtime
from app.scrapers.base import ShowtimeData
from app.services.matching import match_pending_films
from app.services.merging import merge_same_titles
from app.services.sync import run_sync
from app.services.tmdb import TmdbClient, TmdbMovie
from app.services.titles import normalize_title
from app.services.tmdb_search import (
    STATUS_MATCHED,
    STATUS_NOT_FOUND,
    STATUS_REVIEW,
    MatchReport,
    build_search_query,
    decide,
    score_candidates,
    search_candidates,
)

TODAY = date(2026, 10, 23)

MAMMINA = TmdbMovie(1400837, "Mammina", "Other Mommy", date(2026, 10, 8), 199.5)
MAMMINA_CARA = TmdbMovie(15660, "Mammina cara", "Mommie Dearest", date(1981, 9, 16), 3.5)
RAGIONE_2026 = TmdbMovie(1503762, "Ragione e sentimento", "Sense and Sensibility", date(2026, 10, 22), 122.3)
RAGIONE_1996 = TmdbMovie(4584, "Ragione e sentimento", "Sense and Sensibility", date(1996, 2, 23), 13.6)
TRAINSPOTTING = TmdbMovie(627, "Trainspotting", "Trainspotting", date(1996, 10, 3), 14.9)
T2 = TmdbMovie(180863, "T2 Trainspotting", "T2 Trainspotting", date(2017, 2, 23), 8.0)
MATRIX = TmdbMovie(603, "Matrix", "The Matrix", date(1999, 5, 7), 45.5)
MATRIX_1971 = TmdbMovie(411948, "Matrix", "Matrix", date(1971, 5, 18), 1.3)


class FakeTmdb:
    """Fake searcher: maps lowercase queries to results and records every call."""

    def __init__(self, results: dict[str, list[TmdbMovie]], fail: bool = False) -> None:
        self.results = results
        self.fail = fail
        self.calls: list[tuple[str, int | None]] = []

    async def search_movies(self, query: str, year: int | None = None) -> list[TmdbMovie]:
        self.calls.append((query, year))
        if self.fail:
            raise httpx.ConnectError("offline")
        movies = self.results.get(query.lower(), [])
        if year:
            movies = [m for m in movies if m.year == year]
        return movies


CINEMAS = [
    CinemaConfig(slug="andromeda", name="Andromeda", url="https://example.com", scraper="stub"),
    CinemaConfig(slug="garden", name="Garden", url="https://example.com", scraper="stub"),
]


def show(cinema: str, title: str, day: date, hour: int = 20) -> ShowtimeData:
    return ShowtimeData(cinema=cinema, raw_title=title, date=day, time=time(hour, 0))


# ------------------------------------------------------------------
# Query building
# ------------------------------------------------------------------


@pytest.mark.parametrize(
    ("title", "queries", "year_hint", "is_reissue"),
    [
        ("MATRIX 4K", ["MATRIX"], None, True),
        ("TRAINSPOTTING 30° ANNIVERSARIO", ["TRAINSPOTTING"], 1996, True),
        ("FAST & FURIOUS – 25TH ANNIVERSARY", ["FAST & FURIOUS"], 2001, True),
        ("TRAINSPOTTING (RIED.)", ["TRAINSPOTTING"], None, True),
        ("SHREK 25ESIMO ANNIVERSARIO", ["SHREK"], 2001, True),
        ("SHREK (25esimo Anniversario)", ["SHREK"], 2001, True),
        ("SHREK 25ESIMO", ["SHREK 25ESIMO"], None, False),
        ("SE DOMANI NON TORNO - OGGI SOSPESO", ["SE DOMANI NON TORNO"], None, False),
        ("SE DOMANI NON TORNO (oggi sospeso)", ["SE DOMANI NON TORNO"], None, False),
        ("IL SOSPESO", ["IL SOSPESO"], None, False),
        ("SHEEP IN THE BOX - V. O.", ["SHEEP IN THE BOX"], None, False),
        ("mammina (other mommy)", ["mammina", "other mommy"], None, False),
        ("DUNE – PARTE TRE", ["DUNE – PARTE TRE"], None, False),
    ],
)
def test_build_search_query(title, queries, year_hint, is_reissue):
    sq = build_search_query(title, reference_date=TODAY)
    assert sq.queries == queries
    assert sq.year_hint == year_hint
    assert sq.is_reissue is is_reissue


# ------------------------------------------------------------------
# Scoring and decision
# ------------------------------------------------------------------


def _decide(title: str, movies: list[TmdbMovie], reference_date: date = TODAY):
    sq = build_search_query(title, reference_date=TODAY)
    return decide(score_candidates(movies, sq, reference_date))


def test_same_title_prefers_the_film_released_now():
    decision = _decide("RAGIONE E SENTIMENTO", [RAGIONE_1996, RAGIONE_2026])
    assert decision.status == STATUS_MATCHED
    assert decision.best.movie.id == RAGIONE_2026.id


@pytest.mark.parametrize("title", ["PESCIOLINO E SUPERVERME", "PESCIOLINO & SUPERVERME"])
@pytest.mark.parametrize("on_tmdb", ["Pesciolino & Superverme", "Pesciolino e Superverme"])
def test_e_and_ampersand_are_the_same_word(title, on_tmdb):
    decision = _decide(title, [TmdbMovie(1, on_tmdb, "Superworm", TODAY, 5.0)])
    assert decision.status == STATUS_MATCHED
    assert decision.best.similarity == 1.0


@pytest.mark.asyncio
@pytest.mark.parametrize(
    ("title", "on_tmdb"),
    [("PESCIOLINO E SUPERVERME", "pesciolino & superverme"), ("PESCIOLINO & SUPERVERME", "pesciolino e superverme")],
)
async def test_search_tries_e_and_ampersand(title, on_tmdb):
    movie = TmdbMovie(1826483, "Pesciolino & Superverme", "Superworm", TODAY, 5.0)
    found = await search_candidates(FakeTmdb({on_tmdb: [movie]}), build_search_query(title, reference_date=TODAY))
    assert found == [movie]


@pytest.mark.asyncio
async def test_search_does_not_ask_twice_when_the_title_is_found():
    tmdb = FakeTmdb({"ragione e sentimento": [RAGIONE_2026]})
    await search_candidates(tmdb, build_search_query("RAGIONE E SENTIMENTO", reference_date=TODAY))
    assert tmdb.calls == [("RAGIONE E SENTIMENTO", None)]


def test_anniversary_prefers_the_original_year():
    decision = _decide("TRAINSPOTTING 30° ANNIVERSARIO", [T2, TRAINSPOTTING])
    assert decision.status == STATUS_MATCHED
    assert decision.best.movie.id == TRAINSPOTTING.id


def test_reissue_exact_title_beats_partial_title():
    decision = _decide("TRAINSPOTTING (RIED.)", [TRAINSPOTTING, T2])
    assert decision.status == STATUS_MATCHED
    assert decision.best.movie.id == TRAINSPOTTING.id


def test_reissue_with_homonyms_uses_popularity():
    decision = _decide("MATRIX 4K", [MATRIX_1971, MATRIX])
    assert decision.status == STATUS_MATCHED
    assert decision.best.movie.id == MATRIX.id


def test_ambiguous_candidates_go_to_review():
    twin_a = TmdbMovie(1, "Il Ritorno", "The Return", date(2026, 10, 1), 10.0)
    twin_b = TmdbMovie(2, "Il Ritorno", "Il Ritorno", date(2026, 9, 20), 9.5)
    decision = _decide("IL RITORNO", [twin_a, twin_b])
    assert decision.status == STATUS_REVIEW


def test_low_similarity_goes_to_review():
    decision = _decide("UN TITOLO MAI VISTO", [MAMMINA_CARA])
    assert decision.status == STATUS_REVIEW


def test_no_candidates_is_not_found():
    assert _decide("SCONOSCIUTO", []).status == STATUS_NOT_FOUND


# ------------------------------------------------------------------
# Matching pass on the database
# ------------------------------------------------------------------


@pytest.mark.asyncio
async def test_sync_with_matcher_merges_duplicates(db):
    tmdb = FakeTmdb({"mammina": [MAMMINA, MAMMINA_CARA], "other mommy": [MAMMINA]})

    # Day 1: the two cinemas write the same film differently; the user votes the first one
    day1 = {
        "andromeda": [show("andromeda", "MAMMINA (1H32')", TODAY)],
        "garden": [show("garden", "mammina (other mommy)", TODAY, 18)],
    }
    await run_sync(db, as_of_date=TODAY, cinemas=CINEMAS, scraper_results=day1)
    assert db.query(Film).count() == 2
    first = db.query(Film).filter_by(normalized_title="mammina").one()

    res = await run_sync(db, as_of_date=TODAY, cinemas=CINEMAS, scraper_results=day1, matcher=tmdb)

    film = db.query(Film).one()
    assert film.id == first.id
    assert film.tmdb_id == MAMMINA.id
    assert film.tmdb_match_status == STATUS_MATCHED
    assert film.year == 2026
    assert film.status == "in_sala"
    assert db.query(Showtime).filter_by(film_id=film.id).count() == 2
    snaps = db.query(DailySnapshot).filter_by(sync_date=TODAY).all()
    assert {(s.film_id, s.showtimes_count) for s in snaps} == {(film.id, 1)}
    assert len(snaps) == 2  # one per cinema
    assert db.query(FilmAlias).one().normalized_title == "mammina other mommy"
    assert res.matching.merged_titles == [("mammina (other mommy)", "MAMMINA")]

    # Day 2: the alias sends the Garden title to the merged film, with no new TMDB search
    tmdb.calls.clear()
    day2 = {
        "andromeda": [show("andromeda", "MAMMINA", TODAY + timedelta(days=1))],
        "garden": [show("garden", "mammina (other mommy)", TODAY + timedelta(days=1), 18)],
    }
    res2 = await run_sync(db, as_of_date=TODAY + timedelta(days=1), cinemas=CINEMAS, scraper_results=day2, matcher=tmdb)
    assert db.query(Film).count() == 1
    assert res2.new_films == []
    assert tmdb.calls == []


@pytest.mark.asyncio
async def test_merge_collapses_snapshots_of_the_same_cinema(db):
    tmdb = FakeTmdb({"trainspotting": [TRAINSPOTTING, T2]})
    shows = {
        "garden": [
            show("garden", "TRAINSPOTTING 30° ANNIVERSARIO", TODAY, 18),
            show("garden", "TRAINSPOTTING (RIED.)", TODAY, 21),
        ]
    }
    await run_sync(db, as_of_date=TODAY, cinemas=CINEMAS, scraper_results=shows, matcher=tmdb)

    film = db.query(Film).one()
    assert film.tmdb_id == TRAINSPOTTING.id
    snap = db.query(DailySnapshot).one()
    assert snap.showtimes_count == 2
    # The anniversary screening is an event, the re-release is not: the merged film is not
    assert film.is_event is False


@pytest.mark.asyncio
async def test_review_and_not_found_are_saved(db):
    twin_a = TmdbMovie(1, "Il Ritorno", "The Return", date(2026, 10, 1), 10.0)
    twin_b = TmdbMovie(2, "Il Ritorno", "Il Ritorno", date(2026, 9, 20), 9.5)
    tmdb = FakeTmdb({"il ritorno": [twin_a, twin_b]})
    shows = {"andromeda": [show("andromeda", "IL RITORNO", TODAY), show("andromeda", "FILM FANTASMA", TODAY, 22)]}
    res = await run_sync(db, as_of_date=TODAY, cinemas=CINEMAS, scraper_results=shows, matcher=tmdb)

    ritorno = db.query(Film).filter_by(normalized_title="il ritorno").one()
    fantasma = db.query(Film).filter_by(normalized_title="film fantasma").one()
    assert ritorno.tmdb_match_status == STATUS_REVIEW
    assert ritorno.tmdb_id == twin_a.id  # stored as a suggestion
    assert ritorno.is_tmdb_confirmed is False
    assert fantasma.tmdb_match_status == STATUS_NOT_FOUND
    assert fantasma.tmdb_id is None
    assert [f.raw_title for f in res.matching.to_review] == ["IL RITORNO"]
    assert [f.raw_title for f in res.matching.not_found] == ["FILM FANTASMA"]

    # Neither is searched again tomorrow; "non_trovato" is retried after a week
    tmdb.calls.clear()
    report = await match_pending_films(db, tmdb, today=TODAY + timedelta(days=1))
    assert tmdb.calls == []
    fantasma.tmdb_checked_at = datetime.now(timezone.utc) - timedelta(days=8)
    db.flush()
    report = await match_pending_films(db, tmdb, today=TODAY + timedelta(days=8))
    assert [q for q, _ in tmdb.calls] == ["FILM FANTASMA"]
    assert [f.raw_title for f in report.not_found] == ["FILM FANTASMA"]


@pytest.mark.asyncio
async def test_tmdb_errors_leave_films_pending(db):
    tmdb = FakeTmdb({}, fail=True)
    shows = {"andromeda": [show("andromeda", f"FILM {i}", TODAY, 10 + i) for i in range(5)]}
    res = await run_sync(db, as_of_date=TODAY, cinemas=CINEMAS, scraper_results=shows, matcher=tmdb)

    assert len(tmdb.calls) == 3  # stops after 3 consecutive errors
    assert "interrotto" in res.matching.errors[-1]
    assert all(f.tmdb_match_status is None for f in db.query(Film).all())
    assert res.showtimes == 5  # the sync itself still completes


@pytest.mark.asyncio
async def test_merge_new_film_into_one_already_saved(db):
    """A film saved earlier (naive datetimes from SQLite) merges with one created now (aware)."""
    tmdb = FakeTmdb({"mammina": [MAMMINA], "other mommy": [MAMMINA]})
    await run_sync(db, as_of_date=TODAY, cinemas=CINEMAS,
                   scraper_results={"andromeda": [show("andromeda", "MAMMINA", TODAY)]}, matcher=tmdb)
    db.expire_all()  # reload from SQLite like a later run would

    next_day = TODAY + timedelta(days=1)
    res = await run_sync(db, as_of_date=next_day, cinemas=CINEMAS, matcher=tmdb, scraper_results={
        "andromeda": [show("andromeda", "MAMMINA", next_day)],
        "garden": [show("garden", "mammina (other mommy)", next_day, 18)],
    })

    assert db.query(Film).count() == 1
    assert res.matching.merged_titles == [("mammina (other mommy)", "MAMMINA")]


@pytest.mark.asyncio
async def test_unexpected_tmdb_error_skips_only_that_film(db):
    class OddTmdb(FakeTmdb):
        async def search_movies(self, query, year=None):
            if query.lower() == "film rotto":
                raise KeyError("id")  # e.g. a TMDB answer without the expected fields
            return await super().search_movies(query, year)

    tmdb = OddTmdb({"mammina": [MAMMINA]})
    shows = {"andromeda": [show("andromeda", "FILM ROTTO", TODAY), show("andromeda", "MAMMINA", TODAY, 18)]}
    res = await run_sync(db, as_of_date=TODAY, cinemas=CINEMAS, scraper_results=shows, matcher=tmdb)

    assert res.showtimes == 2  # the sync itself completed and was saved
    assert res.matching.errors == ["FILM ROTTO: KeyError"]
    rotto = db.query(Film).filter_by(normalized_title="film rotto").one()
    assert rotto.tmdb_match_status is None  # retried next time
    assert db.query(Film).filter_by(normalized_title="mammina").one().tmdb_id == MAMMINA.id


def test_merge_is_recorded_and_ids_are_not_reused(db):
    from app.services.merging import merge_films
    from app.services.films import get_or_create_film as _get_or_create_film

    first, _ = _get_or_create_film(db, "PRIMO", TODAY)
    second, _ = _get_or_create_film(db, "SECONDO", TODAY)
    third, _ = _get_or_create_film(db, "TERZO", TODAY)
    merge_films(db, second, third)
    merge_films(db, first, second)

    # Earlier merges follow the film that absorbed them
    assert {(m.old_id, m.new_id) for m in db.query(FilmMerge)} == {(third.id, first.id), (second.id, first.id)}
    # The highest id was deleted: a new film must not take it, or a phone vote would move to it
    new, created = _get_or_create_film(db, "QUARTO", TODAY)
    assert created and new.id == third.id + 1


# ------------------------------------------------------------------ runtime and genre


def test_tmdb_details_have_runtime_and_genres_search_results_do_not():
    details = TmdbMovie.from_api({"id": 1, "title": "Mammina", "runtime": 92,
                                  "genres": [{"id": 27, "name": "Horror"}, {"id": 53, "name": "Thriller"}]})
    assert (details.runtime, details.main_genre, details.has_details) == (92, "Horror", True)
    hit = TmdbMovie.from_api({"id": 1, "title": "Mammina", "genre_ids": [27]})
    assert (hit.runtime, hit.main_genre, hit.has_details) == (None, None, False)
    assert TmdbMovie.from_api({"id": 2, "title": "X", "runtime": 0, "genres": []}).runtime is None


def test_tmdb_details_have_plot_directors_and_the_main_cast():
    movie = TmdbMovie.from_api({
        "id": 1, "title": "Mammina", "genres": [], "overview": "  Una madre. ",
        "credits": {
            "crew": [{"name": "Ada Rossi", "job": "Director"}, {"name": "Bea Neri", "job": "Writer"},
                     {"name": "Ada Rossi", "job": "Director"}, {"name": "Carlo Blu", "job": "Director"}],
            "cast": [{"name": f"Attore {n}", "order": n} for n in (6, 2, 0, 1, 5, 3, 4)],
        },
    })
    assert movie.overview == "Una madre."
    assert movie.directors == ("Ada Rossi", "Carlo Blu")
    assert movie.cast == ("Attore 0", "Attore 1", "Attore 2", "Attore 3", "Attore 4")  # the first five billed
    bare = TmdbMovie.from_api({"id": 2, "title": "X"})
    assert (bare.overview, bare.directors, bare.cast) == ("", (), ())


@pytest.mark.asyncio
async def test_get_movie_asks_credits_in_italian_and_the_english_plot_when_missing():
    asked = []

    def handler(request: httpx.Request) -> httpx.Response:
        asked.append(dict(request.url.params))
        italian = request.url.params["language"] == "it-IT"
        body = {"id": 7, "title": "Film", "genres": [], "overview": "" if italian else "An English plot."}
        if italian:
            body["credits"] = {"crew": [{"name": "Ada Rossi", "job": "Director"}], "cast": []}
        return httpx.Response(200, json=body)

    tmdb = TmdbClient(api_key="test")
    tmdb._client = httpx.AsyncClient(base_url="https://tmdb.test", transport=httpx.MockTransport(handler))
    async with tmdb:
        movie = await tmdb.get_movie(7)
    assert movie.overview == "An English plot."
    assert movie.directors == ("Ada Rossi",)
    assert asked[0]["append_to_response"] == "credits"
    assert [a["language"] for a in asked] == ["it-IT", "en-US"]


class FakeDetails:
    def __init__(self, movies: dict[int, TmdbMovie | None], fail_on: int | None = None) -> None:
        self.movies = movies
        self.fail_on = fail_on
        self.calls: list[int] = []

    async def get_movie(self, tmdb_id: int) -> TmdbMovie | None:
        self.calls.append(tmdb_id)
        if tmdb_id == self.fail_on:
            raise httpx.ConnectError("offline")
        return self.movies.get(tmdb_id)


def _details(tmdb_id: int, runtime: int, genre: str) -> TmdbMovie:
    return TmdbMovie(tmdb_id, "x", "x", runtime=runtime, genres=(genre,), has_details=True,
                     overview=f"Trama {tmdb_id}", directors=("Ada Rossi",), cast=("Uno", "Due"))


@pytest.mark.asyncio
async def test_fill_film_details(db):
    from app.services.film_details import fill_film_details

    def film(title, tmdb_id, status="abbinato", programme="in_sala", details_for=None, credits_for=None):
        f = Film(raw_title=title, normalized_title=title.lower(), tmdb_id=tmdb_id, tmdb_match_status=status,
                 status=programme, details_tmdb_id=details_for, credits_tmdb_id=credits_for)
        db.add(f)
        db.flush()
        return f

    gone = film("Uscito", 14, programme="uscito")  # left theaters: last, but fetched too (Watchlist, Visti)
    sure = film("Sicuro", 10)
    changed = film("Cambiato", 11, status="manuale", details_for=99, credits_for=99)  # match changed: fetch again
    done = film("Fatto", 12, details_for=12, credits_for=12)
    doubt = film("Incerto", 13, status="da_verificare")
    deleted = film("Sparito da TMDB", 15)
    old = film("Senza trama", 16, details_for=16)  # runtime and genre from before plot and cast
    db.commit()
    tmdb = FakeDetails({10: _details(10, 115, "Commedia"), 11: _details(11, 90, "Horror"),
                        14: _details(14, 100, "Dramma"), 16: _details(16, 80, "Giallo")})

    report = MatchReport()
    assert await fill_film_details(db, tmdb, report) == 4
    assert tmdb.calls == [10, 11, 15, 16, 14]
    assert (sure.runtime, sure.genre, sure.details_tmdb_id) == (115, "Commedia", 10)
    assert (sure.overview, sure.director, sure.cast_names, sure.credits_tmdb_id) == ("Trama 10", "Ada Rossi", "Uno, Due", 10)
    assert (changed.runtime, changed.genre) == (90, "Horror")
    assert (old.overview, old.runtime) == ("Trama 16", 80)
    assert gone.director == "Ada Rossi"
    assert deleted.details_tmdb_id == 15 and deleted.credits_tmdb_id == 15 and deleted.runtime is None  # not asked again
    assert done.runtime is None and doubt.details_tmdb_id is None
    assert sure.has_tmdb_details and sure.has_tmdb_credits and not doubt.has_tmdb_credits

    # Next time nothing is left to fetch
    tmdb.calls.clear()
    assert await fill_film_details(db, tmdb) == 0 and tmdb.calls == []


@pytest.mark.asyncio
async def test_fill_film_details_stops_when_tmdb_does_not_answer(db):
    from app.services.film_details import fill_film_details

    for tmdb_id in (20, 21):
        db.add(Film(raw_title=f"F{tmdb_id}", normalized_title=f"f{tmdb_id}", tmdb_id=tmdb_id,
                    tmdb_match_status="abbinato", status="in_sala"))
    db.commit()
    tmdb = FakeDetails({21: _details(21, 100, "Dramma")}, fail_on=20)
    report = MatchReport()

    assert await fill_film_details(db, tmdb, report) == 0
    assert tmdb.calls == [20]  # the next sync tries again
    assert report.errors and "F20" in report.errors[0]


def test_manual_match_from_the_details_needs_no_later_fetch(db):
    from app.services.matching import confirm_match

    f = Film(raw_title="Mammina", normalized_title="mammina", status="in_sala")
    db.add(f)
    db.flush()
    confirm_match(db, f, _details(1400837, 92, "Horror"))
    assert f.has_tmdb_details and (f.runtime, f.genre) == (92, "Horror")


@pytest.mark.parametrize("call", [lambda t: t.search_movies("Hope"), lambda t: t.get_movie(7)])
@pytest.mark.asyncio
async def test_tmdb_errors_never_show_the_key(call):
    tmdb = TmdbClient(api_key="chiave-segreta")
    tmdb._client = httpx.AsyncClient(
        base_url="https://tmdb.test", transport=httpx.MockTransport(lambda request: httpx.Response(401))
    )
    async with tmdb:
        with pytest.raises(httpx.HTTPError) as caught:
            await call(tmdb)
    assert "chiave-segreta" not in str(caught.value)
    assert "401" in str(caught.value)


def test_merge_keeps_what_was_already_announced(db):
    from datetime import date

    from app.db.models import Cinema, Film, FilmAnnounced, LeavingGuess
    from app.services.merging import merge_films

    cinemas = [Cinema(slug=s, name=s, url="") for s in ("andromeda", "garden")]
    old, new = (Film(raw_title=t, normalized_title=t, status="in_sala") for t in ("dune", "dune 3"))
    db.add_all([*cinemas, old, new])
    db.flush()
    db.add_all([FilmAnnounced(film_id=old.id, cinema_id=cinemas[0].id),
                FilmAnnounced(film_id=new.id, cinema_id=cinemas[0].id),
                FilmAnnounced(film_id=new.id, cinema_id=cinemas[1].id),
                LeavingGuess(film_id=new.id, cinema_id=cinemas[1].id, batch=1, found_on=date(2026, 12, 1),
                             last_day=date(2026, 12, 2), notified=True)])
    db.commit()
    merge_films(db, old, new)
    db.commit()
    assert sorted(a.cinema.slug for a in old.announced) == ["andromeda", "garden"]
    assert [g.film_id for g in db.query(LeavingGuess)] == [old.id]


# ------------------------------------------------------------------
# The same film under two titles
# ------------------------------------------------------------------


def _film(db, id: int, title: str, status: str = STATUS_NOT_FOUND, tmdb_id: int | None = None, state: str = "in_uscita") -> Film:
    film = Film(id=id, raw_title=title, normalized_title=normalize_title(title), status=state, tmdb_id=tmdb_id,
                tmdb_title=title if tmdb_id else None, tmdb_match_status=status)
    db.add(film)
    db.flush()
    return film


@pytest.mark.parametrize(
    ("unsure", "sure"),
    [
        ("JUMANJI: OPEN WORD", "Jumanji: Open World"),  # typing mistake of the cinema
        ("I DIAVOLI (THE DEVILS)", "I Diavoli"),  # original title in brackets
        ("IL GATTO & LA VOLPE", "Il gatto e la volpe"),
    ],
)
@pytest.mark.parametrize("unsure_first", [True, False])
def test_same_film_under_two_titles_is_merged(db, unsure, sure, unsure_first):
    copy = _film(db, 1 if unsure_first else 2, unsure)
    good = _film(db, 2 if unsure_first else 1, sure, STATUS_MATCHED, tmdb_id=99)
    copy_id, good_id = copy.id, good.id
    report = MatchReport()
    merge_same_titles(db, TODAY, report)
    assert [f.id for f in db.query(Film)] == [good_id]  # the one TMDB knows stays
    assert report.merges == {copy_id: good_id}
    assert db.query(FilmMerge).filter_by(old_id=copy_id).one().new_id == good_id
    # Tomorrow the wrong title lands on the right film
    assert db.query(FilmAlias).filter_by(normalized_title=normalize_title(unsure)).one().film_id == good_id


@pytest.mark.parametrize(
    ("unsure", "sure"),
    [
        ("TOY STORY 4", "Toy Story 5"),
        ("KILL BILL VOLUME II", "Kill Bill Volume III"),
        ("DUNE PARTE UNO", "Dune Parte Due"),
        ("ALIENS", "Alien"),
        ("IL CASO MARTA", "Il caso Marco"),
        ("HUNGER", "Hunger Games"),
        ("UNA NOTTE A ROMA", "Una notte a Como"),
    ],
)
def test_different_films_with_close_titles_stay_apart(db, unsure, sure):
    _film(db, 1, unsure)
    _film(db, 2, sure, STATUS_MATCHED, tmdb_id=99)
    merge_same_titles(db, TODAY, MatchReport())
    assert db.query(Film).count() == 2


def test_same_title_is_not_merged_when_in_doubt(db):
    _film(db, 1, "I DIAVOLI (THE DEVILS)")
    _film(db, 2, "I Diavoli", STATUS_MATCHED, tmdb_id=99)
    _film(db, 3, "The Devils", STATUS_MATCHED, tmdb_id=100)  # two candidates
    _film(db, 4, "NOSFERATU (RIED.)")
    _film(db, 5, "Nosferatu", STATUS_MATCHED, tmdb_id=101, state="uscito")  # gone: may be another version
    merge_same_titles(db, TODAY, MatchReport())
    assert db.query(Film).count() == 5
