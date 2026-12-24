"""The command that reads the cinemas asked for in the app."""

import pytest

from app import richieste
from app.services.fcm import FirebaseClient


def test_the_same_cinema_is_counted_once_per_account():
    found = richieste.summary([
        ("a", {"name": "Cinema Santa Chiara", "town": "Rende", "url": "https://chiara.example"}),
        ("b", {"name": "santa  chiara", "town": "RENDE"}),
        ("b", {"name": "Santa Chiara", "town": "Rende", "url": "https://chiara.example"}),
        ("c", {"name": "Moderno", "town": "Città", "url": "https://moderno.example"}),
        ("c", {"name": "Santa Chiara", "town": "Paola"}),
    ])
    assert [(e["name"], e["town"], e["people"], e["links"]) for e in found] == [
        ("Cinema Santa Chiara", "Rende", 2, ["https://chiara.example"]),
        ("Moderno", "Città", 1, ["https://moderno.example"]),
        ("Santa Chiara", "Paola", 1, []),
    ]


def test_strange_texts_do_not_reach_the_terminal():
    found = richieste.summary([("a", {"name": "Ode\x1b[2Jon\u202e", "town": 5, "url": None}), ("b", {}), ("c", {"name": "\n"})])
    assert found == [{"name": "Ode [2Jon", "town": "", "people": 1, "links": []}]


def test_the_output_never_says_who_asked(monkeypatch, capsys, tmp_path):
    class Fake:
        def __init__(self, key):
            assert key == "{}"

        def cinema_requests(self):
            return [("uid-segreto", {"name": "Moderno", "town": "Paola", "url": "https://moderno.example"})]

    monkeypatch.delenv("GITHUB_ACTIONS", raising=False)
    monkeypatch.setattr(richieste, "FirebaseClient", Fake)
    key = tmp_path / "chiave.json"
    key.write_text("{}", encoding="utf-8")
    assert richieste.main(["--chiave", str(key)]) == 0
    out = capsys.readouterr().out
    assert "1  Moderno (Paola)" in out and "https://moderno.example" in out and "uid-segreto" not in out


@pytest.mark.parametrize(("env", "args", "words"), [
    ({"GITHUB_ACTIONS": "true", "FIREBASE_SERVICE_ACCOUNT": "{}"}, [], "solo dal PC"),
    ({}, [], "Manca la chiave"),
    ({}, ["--chiave", "non-esiste.json"], "Non trovo"),
])
def test_it_stops_before_reading(monkeypatch, capsys, env, args, words):
    for name in ("GITHUB_ACTIONS", "FIREBASE_SERVICE_ACCOUNT"):
        monkeypatch.delenv(name, raising=False)
    for name, value in env.items():
        monkeypatch.setenv(name, value)
    assert richieste.main(args) == 1
    assert words in capsys.readouterr().out


def test_the_cleanup_of_a_deleted_account_takes_the_requests_too():
    deleted = []

    class Ref:
        def __init__(self, path):
            self.path = path

        def delete(self):
            deleted.append(self.path)

        def list_documents(self):
            return [Ref(f"{self.path}/1")]

    class Db:
        collection = document = staticmethod(Ref)

    client = FirebaseClient.__new__(FirebaseClient)
    client._db = Db()
    client.delete_account_data("sparito")
    assert "utenti/sparito/richieste/1" in deleted
    assert deleted[-1] == "utenti/sparito"
