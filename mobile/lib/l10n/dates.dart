/// Days, months and genres in each language of the app.
library;

import 'tr.dart';

class DateWords {
  const DateWords({required this.weekdays, required this.months, required this.today, required this.tomorrow, this.decimal = ','});

  final List<String> weekdays; // from Monday; the first three letters are the short name
  final List<String> months;
  final String today;
  final String tomorrow;
  final String decimal; // in the kilometres
}

const _words = {
  'it': DateWords(
    weekdays: ['lunedì', 'martedì', 'mercoledì', 'giovedì', 'venerdì', 'sabato', 'domenica'],
    months: [
      'gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', //
      'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre',
    ],
    today: 'oggi',
    tomorrow: 'domani',
  ),
  'en': DateWords(
    weekdays: ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'],
    months: [
      'January', 'February', 'March', 'April', 'May', 'June', //
      'July', 'August', 'September', 'October', 'November', 'December',
    ],
    today: 'today',
    tomorrow: 'tomorrow',
    decimal: '.',
  ),
};

DateWords get dateWords => _words[tr.localeName]!;

/// The genres arrive in Italian from TMDB, with data.json: these are all of them.
const _genres = {
  'en': {
    'Azione': 'Action',
    'Avventura': 'Adventure',
    'Animazione': 'Animation',
    'Commedia': 'Comedy',
    'Crime': 'Crime',
    'Documentario': 'Documentary',
    'Dramma': 'Drama',
    'Famiglia': 'Family',
    'Fantasy': 'Fantasy',
    'Storia': 'History',
    'Horror': 'Horror',
    'Musica': 'Music',
    'Mistero': 'Mystery',
    'Romance': 'Romance',
    'Fantascienza': 'Science fiction',
    'televisione film': 'TV movie',
    'Thriller': 'Thriller',
    'Guerra': 'War',
    'Western': 'Western',
  },
};

/// The genre in the language of the app; as it is when there is no word for it.
String genreName(String italian) => _genres[tr.localeName]?[italian] ?? italian;
