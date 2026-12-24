"""config/cinemas.yaml, as the backend reads it."""

from __future__ import annotations

from app.config import settings


def test_every_cinema_is_on_the_map_around_cosenza():
    assert len(settings.CINEMAS) == 5
    for c in settings.CINEMAS:
        assert c.lat is not None and c.lon is not None, c.slug
        assert 39.2 < c.lat < 39.45 and 16.1 < c.lon < 16.35, c.slug


def test_the_map_address_is_safe_and_complete():
    assert settings.MAP_TILES.startswith("https://")
    assert all(part in settings.MAP_TILES for part in ("{z}", "{x}", "{y}"))
    assert "OpenStreetMap" in settings.MAP_CREDIT
