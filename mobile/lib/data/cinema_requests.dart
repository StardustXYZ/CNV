import 'package:flutter/foundation.dart';

/// A cinema asked for with "Manca un cinema?", kept in the account (utenti/{uid}/richieste).
@immutable
class CinemaRequest {
  const CinemaRequest({required this.name, required this.town, this.url, this.id = ''});

  final String id; // "1" to "10", given when it is sent
  final String name;
  final String town;
  final String? url;
}

/// The most an account can ask for: the Firestore rules accept only the ids from 1 to 10.
const maxRequests = 10;

const maxRequestName = 80, maxRequestTown = 60, maxRequestUrl = 300;

/// The first id not taken, null when they are all taken.
String? freeRequestId(Iterable<String> taken) {
  for (var i = 1; i <= maxRequests; i++) {
    if (!taken.contains('$i')) return '$i';
  }
  return null;
}

final _invisible = RegExp(r'[\p{C}\p{Z}\s]+', unicode: true);

/// One line, without invisible characters: the rules refuse them.
String cleanRequestText(String text) => text.replaceAll(_invisible, ' ').trim();

/// The link as the rules want it, "https://" included, or null if it is not one.
String? requestLink(String text) {
  var link = text.trim();
  if (link.contains(_invisible)) return null;
  final scheme = RegExp(r'^https?://', caseSensitive: false).matchAsPrefix(link);
  if (scheme != null) link = link.substring(scheme.end);
  // A plain address: no "name@" in front, that would show one site and open another
  if (!RegExp(r'^[^\\/?#@%.]+(\.[^\\/?#@%.]+)+([/?#]|$)').hasMatch(link) || Uri.tryParse('https://$link') == null) return null;
  return 'https://$link'.length > maxRequestUrl ? null : 'https://$link';
}

/// Where the requests of one account are. Every call needs the connection: nothing is queued,
/// so what the page shows is what the account really has.
abstract class RequestRemote {
  Future<List<CinemaRequest>> fetch();
  Future<void> send(CinemaRequest request);

  /// Only if it is still that one: meanwhile another phone may have put a new one in its place.
  Future<void> withdraw(CinemaRequest request);
}
