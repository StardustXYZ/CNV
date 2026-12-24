"""Finding a film on TMDB from the title a cinema writes: the queries, the scores, the decision."""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date
from difflib import SequenceMatcher
import re

from app.db.models import Film
from app.services.titles import normalize_title
from app.services.tmdb import MovieSearcher, TmdbMovie

STATUS_MATCHED = "abbinato"
STATUS_REVIEW = "da_verificare"
STATUS_NOT_FOUND = "non_trovato"
STATUS_MANUAL = "manuale"

AUTO_MIN_SIMILARITY = 0.85  # below this the best candidate always goes to review
AUTO_MIN_MARGIN = 0.08  # score gap required between best and runner-up
MAX_RESULTS_PER_QUERY = 10

_ANNIVERSARY = re.compile(
    r"\b(?P<years>\d{1,3})\s*(?:°|º|th|st|nd|rd|esimo)?\s*anniversar(?:io|y)\b",
    flags=re.IGNORECASE,
)

# Markers of a re-release of an old film: removed from the query, they disable the
# "recent release" preference.
_REISSUE_MARKERS = [
    r"\(\s*ried\.?\s*\)",
    r"\bried(?:izione\b|\.)",
    r"\b[48]\s*k\b",
    r"\b(?:versione\s+)?restaurat[oa]\b",
    r"\bremaster(?:ed|izzato)?\b",
    r"\bdirector'?s\s+cut\b",
    r"\banniversar(?:io|y)\b",
]

# Screening details that are not part of the title.
_NOISE_MARKERS = [
    r"\bv\s*\.\s*o\s*\.?",
    r"\bvos\b",
    r"\bsub(?:titolato)?\s+ita\b",
    r"\b(?:in\s+)?lingua\s+originale\b",
    r"\b[23]d\b",
    r"\bimax\b",
    r"\binfinity\s+vision\b",
    r"\boggi\s+sospes[oa]\b",
]

# A trailing year ("GODZILLA MINUS ZERO IMAX 2026") is a hint, not part of the title
_TRAILING_YEAR = re.compile(r"\s(?P<year>(?:19|20)\d{2})\s*$")


@dataclass
class SearchQuery:
    """What to send to TMDB for one film, plus hints for scoring."""

    queries: list[str]  # most specific first
    compare_titles: list[str]  # normalized titles compared with each candidate
    year_hint: int | None = None
    is_reissue: bool = False


@dataclass
class ScoredCandidate:
    movie: TmdbMovie
    similarity: float
    score: float


@dataclass
class MatchDecision:
    status: str  # STATUS_MATCHED | STATUS_REVIEW | STATUS_NOT_FOUND
    best: ScoredCandidate | None = None
    candidates: list[ScoredCandidate] = field(default_factory=list)


@dataclass
class MatchReport:
    """Summary of a matching pass."""

    matched: list[Film] = field(default_factory=list)
    to_review: list[Film] = field(default_factory=list)
    not_found: list[Film] = field(default_factory=list)
    merges: dict[int, int] = field(default_factory=dict)  # merged film id -> surviving film id
    merged_titles: list[tuple[str, str]] = field(default_factory=list)  # (merged title, surviving title)
    errors: list[str] = field(default_factory=list)
    details_filled: int = 0  # films that got their TMDB details (runtime, genre, plot, credits)


def _tidy(text: str) -> str:
    text = re.sub(r"\(\s*\)", "", text)
    text = re.sub(r"\s+", " ", text)
    return re.sub(r"^[-–—:\s]+|[-–—:\s]+$", "", text).strip()


def build_search_query(title: str, reference_date: date) -> SearchQuery:
    """Turn a cleaned cinema title into TMDB queries.

    Examples:
        - "MATRIX 4K" -> queries ["MATRIX"], re-release
        - "TRAINSPOTTING 30° ANNIVERSARIO" -> ["TRAINSPOTTING"], year hint 30 years ago
        - "mammina (other mommy)" -> ["mammina", "other mommy"]
    """
    t = title
    year_hint = None
    is_reissue = False

    m = _ANNIVERSARY.search(t)
    if m:
        year_hint = reference_date.year - int(m.group("years"))
        is_reissue = True
        t = t[: m.start()] + t[m.end() :]

    for pattern in _REISSUE_MARKERS:
        t, n = re.subn(pattern, " ", t, flags=re.IGNORECASE)
        is_reissue = is_reissue or n > 0
    for pattern in _NOISE_MARKERS:
        t = re.sub(pattern, " ", t, flags=re.IGNORECASE)
    m = _TRAILING_YEAR.search(_tidy(t))
    # Only a year close to now: "BLADE RUNNER 2049" or "1917" are titles
    if m and year_hint is None and abs(int(m.group("year")) - reference_date.year) <= 1:
        year_hint = int(m.group("year"))
        t = _tidy(t)[: m.start()]

    queries: list[str] = []
    alt = re.search(r"\(([^()]+)\)", t)
    base = _tidy(t[: alt.start()] + t[alt.end() :]) if alt else _tidy(t)
    for q in (base, _tidy(alt.group(1)) if alt else ""):
        if q and q not in queries:
            queries.append(q)
    if not queries:
        queries.append(title)

    compare = [comparable(q) for q in queries]
    return SearchQuery(queries=queries, compare_titles=compare, year_hint=year_hint, is_reissue=is_reissue)


def comparable(title: str) -> str:
    """Normalized title where "&" and "e" are the same word (normalize_title drops the "&").

    Only for comparing: normalize_title is the key of the films in the database and must not change.
    """
    return normalize_title(title.replace("&", " e "))


def _swap_ampersand(query: str) -> str | None:
    """The same query with "&" for "e", or "e" for "&"; None when it has neither."""
    if "&" in query:
        return _tidy(query.replace("&", " e "))
    swapped = re.sub(r"(?<=\s)e(?=\s)", "&", query, flags=re.IGNORECASE)
    return swapped if swapped != query else None


def _similarity(a: str, b: str) -> float:
    if not a or not b:
        return 0.0
    return SequenceMatcher(None, a, b).ratio()


def _date_score(movie: TmdbMovie, sq: SearchQuery, reference_date: date) -> float:
    if sq.year_hint:
        return 1.0 if movie.year and abs(movie.year - sq.year_hint) <= 1 else 0.0
    if sq.is_reissue:
        return 0.5
    if movie.release_date is None:
        return 0.3
    days = abs((movie.release_date - reference_date).days)
    if days <= 180:
        return 1.0
    if days >= 3 * 365:
        return 0.0
    return 1.0 - (days - 180) / (3 * 365 - 180)


def score_candidates(movies: list[TmdbMovie], sq: SearchQuery, reference_date: date) -> list[ScoredCandidate]:
    """Score candidates: 70% title similarity, 20% release date, 10% relative popularity."""
    max_pop = max((m.popularity for m in movies), default=0.0) or 1.0
    scored = []
    for movie in movies:
        names = [comparable(movie.title), comparable(movie.original_title)]
        sim = max(_similarity(q, n) for q in sq.compare_titles for n in names)
        score = 0.7 * sim + 0.2 * _date_score(movie, sq, reference_date) + 0.1 * (movie.popularity / max_pop)
        scored.append(ScoredCandidate(movie=movie, similarity=sim, score=score))
    return sorted(scored, key=lambda c: c.score, reverse=True)


def decide(candidates: list[ScoredCandidate]) -> MatchDecision:
    """Accept the best candidate only when it is similar enough and clearly ahead."""
    if not candidates:
        return MatchDecision(status=STATUS_NOT_FOUND)
    best = candidates[0]
    runner = candidates[1] if len(candidates) > 1 else None
    clear_winner = (
        runner is None
        or best.score - runner.score >= AUTO_MIN_MARGIN
        # An exact title beats candidates that only partially match it
        or (best.similarity >= 0.999 and runner.similarity < 0.95)
    )
    status = STATUS_MATCHED if best.similarity >= AUTO_MIN_SIMILARITY and clear_winner else STATUS_REVIEW
    return MatchDecision(status=status, best=best, candidates=candidates)


async def search_candidates(searcher: MovieSearcher, sq: SearchQuery) -> list[TmdbMovie]:
    """Collect unique candidates for all queries (with the year hint first, when present).

    TMDB does not find "Pesciolino & Superverme" when asked for "Pesciolino e Superverme": a
    query without results is tried again with the other spelling.
    """
    found: dict[int, TmdbMovie] = {}
    for query in sq.queries:
        results: list[TmdbMovie] = []
        for spelling in (query, _swap_ampersand(query)):
            if spelling is None or results:
                continue
            if sq.year_hint:
                results = await searcher.search_movies(spelling, year=sq.year_hint)
            if not results:
                results = await searcher.search_movies(spelling)
        for movie in results[:MAX_RESULTS_PER_QUERY]:
            found.setdefault(movie.id, movie)
    return list(found.values())


async def search_manual(
    searcher: MovieSearcher, query: str, reference_date: date
) -> list[ScoredCandidate]:
    """Search TMDB with a query typed by the user, ranked like the automatic matching."""
    sq = build_search_query(query, reference_date=reference_date)
    movies = await search_candidates(searcher, sq)
    return score_candidates(movies, sq, reference_date)
