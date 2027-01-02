"""Tell who runs CNV when a cinema stops giving its programme.

A site that fails, or answers with no films (or hardly any) while it had some to come, does not stop the
nightly update: the shows of the last good reading stay (app/services/sync.py). This runs at
the end, when the data is already published: it writes how each cinema went in the summary
of the GitHub run, and fails when one has just gone wrong ``ALERT_AT_RUN`` times in a row, so
GitHub sends its e-mail. Only at that run, not at the next ones: one warning for each fault.

Usage:
    python -m app.cinema_alert
Exit code 1 when there is something to look at.
"""

from __future__ import annotations

from dataclasses import dataclass
import os
import sys

from sqlalchemy import func
from sqlalchemy.orm import Session

from app.db.engine import SessionLocal, init_db
from app.db.models import Cinema, SyncRun

ALERT_AT_RUN = 2  # a site down for an hour is not a fault

OUTCOMES = {"ok": "letto", "empty_anomaly": "zero film", "drop_anomaly": "quasi zero spettacoli", "error": "sito non letto"}


@dataclass
class CinemaOutcome:
    name: str
    status: str  # as in SyncRun
    shows: int
    failures: int  # bad runs in a row, the last one included (0: it went well)
    error: str

    @property
    def to_report(self) -> bool:
        return self.failures == ALERT_AT_RUN


def last_outcomes(db: Session) -> list[CinemaOutcome]:
    """How each cinema went in the last sync. Those no longer in CNV were not in it."""
    last = db.query(func.max(SyncRun.created_at)).scalar()
    outcomes = []
    for cinema in db.query(Cinema).order_by(Cinema.name):
        runs = db.query(SyncRun).filter_by(cinema_id=cinema.id).order_by(SyncRun.created_at.desc(), SyncRun.id.desc())
        latest = runs.first()
        if latest is None or latest.created_at != last:
            continue
        failures = 0
        for run in runs.limit(ALERT_AT_RUN + 1):
            if run.status == "ok":
                break
            failures += 1
        outcomes.append(
            CinemaOutcome(cinema.name, latest.status, latest.showtimes_count or 0, failures, latest.error_message or "")
        )
    return outcomes


def summary(outcomes: list[CinemaOutcome]) -> str:
    """The table for the summary of the run on GitHub."""
    rows = ["## Cinema", "", "| Cinema | Esito | Spettacoli | Dettagli |", "|---|---|---|---|"]
    for o in outcomes:
        details = " ".join(o.error.split()).replace("|", "/")
        if o.failures > 1:
            times = f"{ALERT_AT_RUN} giri" if o.failures == ALERT_AT_RUN else f"più di {ALERT_AT_RUN} giri"
            details = f"da {times} di fila. {details}".strip()
        shows = "come prima" if o.failures else str(o.shows)
        rows.append(f"| {o.name} | {OUTCOMES.get(o.status, o.status)} | {shows} | {details} |")
    return "\n".join(rows) + "\n"


def main() -> int:
    init_db()
    with SessionLocal() as db:
        outcomes = last_outcomes(db)
    text = summary(outcomes)
    print(text)
    if path := os.getenv("GITHUB_STEP_SUMMARY"):
        with open(path, "a", encoding="utf-8") as file:
            file.write(text)
    to_report = [o for o in outcomes if o.to_report]
    for o in to_report:
        print(
            f"::error::{o.name}: {OUTCOMES.get(o.status, o.status)} da {ALERT_AT_RUN} giri di fila. I dati degli altri "
            "cinema sono pubblicati. Controlla il sito e, se risponde, lo scraper (python -m app.check_sites)."
        )
    return 1 if to_report else 0


if __name__ == "__main__":
    sys.exit(main())
