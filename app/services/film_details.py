"""Runtime, genre, plot, director and cast of the films matched to TMDB."""

from __future__ import annotations

import logging

import httpx
from sqlalchemy import or_
from sqlalchemy.orm import Session

from app.db.models import Film
from app.services.tmdb import MovieDetails, TmdbMovie
from app.services.tmdb_search import STATUS_MANUAL, STATUS_MATCHED, MatchReport

logger = logging.getLogger(__name__)

DETAILS_PER_SYNC = 60  # films whose TMDB details are fetched in one sync: the rest go to the next one


def apply_details(film: Film, movie: TmdbMovie) -> None:
    film.runtime = movie.runtime
    film.genre = movie.main_genre
    film.details_tmdb_id = movie.id
    film.overview = movie.overview or None
    film.director = ", ".join(movie.directors) or None
    film.cast_names = ", ".join(movie.cast) or None
    film.credits_tmdb_id = movie.id


async def fill_film_details(db: Session, fetcher: MovieDetails, report: MatchReport | None = None) -> int:
    """Fetch runtime, main genre, plot, director and cast of confirmed films that miss them.

    A film whose TMDB match changed is fetched again, and so are the films that had only
    runtime and genre (from before plot and cast), a batch per sync. Films that left
    theaters come last. Saves after each film; returns how many got details.
    """
    films = (
        db.query(Film)
        .filter(
            Film.tmdb_id.isnot(None),
            Film.tmdb_match_status.in_((STATUS_MATCHED, STATUS_MANUAL)),
            or_(
                Film.details_tmdb_id.is_(None),
                Film.details_tmdb_id != Film.tmdb_id,
                Film.credits_tmdb_id.is_(None),
                Film.credits_tmdb_id != Film.tmdb_id,
            ),
        )
        .order_by(Film.status == "uscito", Film.id)
        .limit(DETAILS_PER_SYNC)
        .all()
    )
    filled = 0
    for film in films:
        try:
            movie = await fetcher.get_movie(film.tmdb_id)
        except httpx.HTTPError as err:
            logger.warning("Dettagli TMDB di '%s' non disponibili: %s", film.raw_title, err)
            if report is not None:
                report.errors.append(f"Dettagli TMDB di '{film.raw_title}': {err}")
            break  # TMDB is not answering: the next sync tries again
        if movie is None:
            # No longer on TMDB: nothing to show, and no point asking every day
            film.runtime, film.genre, film.details_tmdb_id = None, None, film.tmdb_id
            film.overview, film.director, film.cast_names, film.credits_tmdb_id = None, None, None, film.tmdb_id
        else:
            apply_details(film, movie)
            filled += 1
        db.commit()
    return filled
