/// The words of the app in the language of the phone. Kept here and not in the context, because
/// the errors of the account and the notifications are written far from any page.
library;

import 'dart:ui';

import 'app_localizations.dart';

/// The words in use: Italian until [useLanguage] is called (as in the tests).
AppLocalizations tr = lookupAppLocalizations(const Locale('it'));

/// The first language of the phone that CNV has; English for who has none of them.
Locale languageFor(List<Locale> preferred) {
  for (final wanted in preferred) {
    for (final ours in AppLocalizations.supportedLocales) {
      if (ours.languageCode == wanted.languageCode) return Locale(ours.languageCode);
    }
  }
  return const Locale('en');
}

/// Takes the language of the phone; true when it changed.
bool useLanguage(List<Locale> preferred) {
  final language = languageFor(preferred);
  if (language.languageCode == tr.localeName) return false;
  tr = lookupAppLocalizations(language);
  return true;
}
