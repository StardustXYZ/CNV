"""TMDB integration – thin async client for The Movie Database search API."""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date
from typing import Protocol

import httpx

from app.config import settings

TMDB_API_URL = "https://api.themoviedb.org/3"
TMDB_POSTER_URL = "https://image.tmdb.org/t/p/w342"
CAST_SIZE = 5  # main actors kept, in the order of the credits


@dataclass
class TmdbMovie:
    """One search result from TMDB."""

    id: int
    title: str  # Italian title (language=it-IT)
    original_title: str
    release_date: date | None = None
    popularity: float = 0.0
    poster_path: str | None = None
    runtime: int | None = None  # minutes; only in the movie details, not in search results
    genres: tuple[str, ...] = ()  # Italian names, main genre first; only in the movie details
    has_details: bool = False  # built from the movie details (runtime and genres are known)
    overview: str = ""  # plot, in Italian when TMDB has it, else in English; only in the details
    directors: tuple[str, ...] = ()  # only in the details with credits
    cast: tuple[str, ...] = ()  # main actors, only in the details with credits

    @property
    def main_genre(self) -> str | None:
        return self.genres[0] if self.genres else None

    @property
    def year(self) -> int | None:
        return self.release_date.year if self.release_date else None

    @property
    def poster_url(self) -> str | None:
        return f"{TMDB_POSTER_URL}{self.poster_path}" if self.poster_path else None

    @classmethod
    def from_api(cls, hit: dict) -> TmdbMovie:
        release = None
        raw_date = hit.get("release_date") or ""
        try:
            release = date.fromisoformat(raw_date) if raw_date else None
        except ValueError:
            release = None
        return cls(
            id=hit["id"],
            title=hit.get("title") or hit.get("original_title") or "",
            original_title=hit.get("original_title") or hit.get("title") or "",
            release_date=release,
            popularity=float(hit.get("popularity") or 0.0),
            poster_path=hit.get("poster_path"),
            runtime=int(hit["runtime"]) if hit.get("runtime") else None,
            genres=tuple(g["name"] for g in hit.get("genres") or [] if g.get("name")),
            has_details="genres" in hit,
            overview=(hit.get("overview") or "").strip(),
            directors=_directors(hit.get("credits") or {}),
            cast=_cast(hit.get("credits") or {}),
        )


def _directors(credits: dict) -> tuple[str, ...]:
    names = [c.get("name") for c in credits.get("crew") or [] if c.get("job") == "Director"]
    return tuple(dict.fromkeys(n for n in names if n))  # once each, in TMDB's order


def _cast(credits: dict) -> tuple[str, ...]:
    actors = sorted(credits.get("cast") or [], key=lambda c: c.get("order", 999))
    return tuple(dict.fromkeys(c["name"] for c in actors if c.get("name")))[:CAST_SIZE]


class MovieSearcher(Protocol):
    """Anything that can search movies by title (the real client or a test fake)."""

    async def search_movies(self, query: str, year: int | None = None) -> list[TmdbMovie]: ...


class MovieDetails(Protocol):
    """Anything that can fetch one movie with its details (the real client or a test fake)."""

    async def get_movie(self, tmdb_id: int) -> TmdbMovie | None: ...


def _check(resp: httpx.Response) -> None:
    """Like raise_for_status, whose message has the whole address: the api_key is in it, and
    the errors go in the log and on GitHub's public pages."""
    if not resp.is_success:
        raise httpx.HTTPStatusError(
            f"TMDB ha risposto {resp.status_code} a {resp.request.url.path}", request=resp.request, response=resp
        )


class TmdbClient:
    """Async TMDB client. Use as ``async with TmdbClient() as tmdb: ...``."""

    def __init__(self, api_key: str | None = None, timeout: float = 10.0) -> None:
        self.api_key = api_key if api_key is not None else settings.TMDB_API_KEY
        if not self.api_key:
            raise ValueError("TMDB_API_KEY non configurata (aggiungila al file .env)")
        self._client = httpx.AsyncClient(base_url=TMDB_API_URL, timeout=timeout)

    async def __aenter__(self) -> TmdbClient:
        return self

    async def __aexit__(self, *exc) -> None:
        await self.aclose()

    async def aclose(self) -> None:
        await self._client.aclose()

    async def search_movies(self, query: str, year: int | None = None) -> list[TmdbMovie]:
        """Search movies by title in Italian, optionally restricted to a release year."""
        params: dict[str, str | int] = {
            "api_key": self.api_key,
            "query": query,
            "language": "it-IT",
            "region": "IT",
            "include_adult": "false",
        }
        if year:
            params["year"] = year
        resp = await self._client.get("/search/movie", params=params)
        _check(resp)
        return [TmdbMovie.from_api(hit) for hit in resp.json().get("results", [])]

    async def get_movie(self, tmdb_id: int) -> TmdbMovie | None:
        """Fetch one movie by TMDB id with its details and credits (None if it does not exist).

        Without an Italian plot, the English one is asked for.
        """
        params = {"api_key": self.api_key, "language": "it-IT", "append_to_response": "credits"}
        resp = await self._client.get(f"/movie/{tmdb_id}", params=params)
        if resp.status_code == 404:
            return None
        _check(resp)
        movie = TmdbMovie.from_api(resp.json())
        if not movie.overview:
            english = await self._client.get(f"/movie/{tmdb_id}", params={"api_key": self.api_key, "language": "en-US"})
            if english.is_success:
                movie.overview = (english.json().get("overview") or "").strip()
        return movie
