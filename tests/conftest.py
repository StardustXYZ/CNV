"""Shared pytest fixtures."""

from __future__ import annotations

import pytest
from sqlalchemy import create_engine
from sqlalchemy.orm import Session, sessionmaker

from app.db.models import Base
from app.scrapers.base import BaseScraper


@pytest.fixture(autouse=True)
def _no_wait_before_retry(monkeypatch) -> None:
    monkeypatch.setattr(BaseScraper, "retry_delay", 0.0)


@pytest.fixture()
def db() -> Session:
    """Provide a clean in-memory SQLite session for each test."""
    engine = create_engine("sqlite:///:memory:")
    Base.metadata.create_all(engine)
    TestSession = sessionmaker(bind=engine)
    session = TestSession()
    yield session
    session.close()
    engine.dispose()

