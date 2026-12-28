"""The words of the notifications in each language of the app (mobile/lib/l10n has the others)."""

from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class Words:
    weekdays: tuple[str, ...]  # short, from Monday
    test: str
    out_today: str
    new: str
    showing: str
    showing_wanted: str
    new_films: str
    also: str
    and_others: str
    others: str
    last_day_today: str
    until_tomorrow: str
    until: str
    last_day: str
    last_days: str
    last_day_text: str
    last_days_text: str
    last_days_films: str


WORDS = {
    "it": Words(
        weekdays=("lun", "mar", "mer", "gio", "ven", "sab", "dom"),
        test="Le notifiche funzionano: ti scrivo quando un film nuovo arriva in sala.",
        out_today="🎬 Esce oggi: {title}",
        new="🎬 Nuovo in sala: {title}",
        showing="🎬 In sala: {title}",
        showing_wanted="🎬 In sala {n} film che volevi vedere",
        new_films="🎬 {n} film nuovi in sala",
        also=" · e anche: ",
        and_others=" e altri {n}",
        others="altri {n}",
        last_day_today="ultimo giorno oggi",
        until_tomorrow="fino a domani",
        until="fino a {day}",
        last_day="⏳ Ultimo giorno: {title}",
        last_days="⏳ Ultimi giorni: {title}",
        last_day_text="Oggi è l'ultimo giorno in sala.",
        last_days_text="In sala {until}.",
        last_days_films="⏳ Ultimi giorni per {n} film che volevi vedere",
    ),
    "en": Words(
        weekdays=("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"),
        test="Notifications work: I'll write to you when a new film reaches the cinemas.",
        out_today="🎬 Out today: {title}",
        new="🎬 New in cinemas: {title}",
        showing="🎬 In cinemas: {title}",
        showing_wanted="🎬 {n} films you wanted to see are in cinemas",
        new_films="🎬 {n} new films in cinemas",
        also=" · and also: ",
        and_others=" and {n} more",
        others="{n} more",
        last_day_today="last day today",
        until_tomorrow="until tomorrow",
        until="until {day}",
        last_day="⏳ Last day: {title}",
        last_days="⏳ Last days: {title}",
        last_day_text="Today is the last day in cinemas.",
        last_days_text="In cinemas {until}.",
        last_days_films="⏳ Last days for {n} films you wanted to see",
    ),
}

DEFAULT = "it"  # the phones registered before the app had other languages


def words_for(language: str | None) -> Words:
    return WORDS.get(language or DEFAULT, WORDS[DEFAULT])
