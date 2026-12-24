import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'storage.dart';

/// Whether to ask "Quali cinema segui?" before anything else: only on a new install, until
/// "Continua" is touched. Who updates the app already has something saved, and never sees it.
class FirstRun extends ChangeNotifier {
  FirstRun({TextStorage? storage, Future<String?> Function()? oldVotes, Future<bool> Function()? updated})
      : _storage = storage ?? deviceStorage(),
        _oldVotes = oldVotes ?? oldWebVotes,
        _updated = updated ?? _updatedApp;

  static const _name = 'inizio.txt';
  static const _toDo = 'da-fare', _done = 'fatto';

  /// What an older version may have left: any of them means that the app was already used.
  static const _older = ['data.json', 'cinema.json', 'personal.json', 'tema.txt', 'aggiornamento.txt'];

  final TextStorage _storage;
  final Future<String?> Function() _oldVotes;
  final Future<bool> Function() _updated;

  bool get asking => _asking;
  bool _asking = false;

  /// To be called before the data is downloaded: its copy counts as something saved.
  Future<void> load() async {
    try {
      var saved = await _storage.read(_name);
      if (saved == null) {
        saved = await _usedBefore() ? _done : _toDo;
        await _storage.write(_name, saved);
      }
      _asking = saved == _toDo;
    } catch (err) {
      // Nothing can be kept here: asking again at every start would be worse than not asking
      debugPrint('Prima apertura non controllata: $err');
      _asking = false;
    }
    notifyListeners();
  }

  Future<bool> _usedBefore() async {
    for (final name in _older) {
      if (await _storage.read(name) != null) return true;
    }
    return await _oldVotes() != null || await _updated();
  }

  /// An older version may have been opened only without connection, and have left nothing:
  /// the phone knows when the app was installed and when it was updated.
  static Future<bool> _updatedApp() async {
    if (kIsWeb) return false;
    try {
      final info = await PackageInfo.fromPlatform();
      final installed = info.installTime, updated = info.updateTime;
      return installed != null && updated != null && updated.isAfter(installed);
    } catch (_) {
      return false;
    }
  }

  /// The cinemas are chosen. Not [saved]: at the next start it asks again.
  Future<void> finish({bool saved = true}) async {
    _asking = false;
    notifyListeners();
    if (!saved) return;
    try {
      await _storage.write(_name, _done);
    } catch (err) {
      debugPrint('Prima apertura non segnata: $err'); // it asks again at the next start
    }
  }
}
