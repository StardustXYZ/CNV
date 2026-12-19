import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'storage.dart';

/// "I miei cinema": the cinemas the user does not follow. The ones off are kept, not the ones
/// followed: without a choice all are followed, and a cinema added to CNV shows up by itself.
class MyCinemas extends ChangeNotifier {
  MyCinemas({TextStorage? storage}) : _storage = storage ?? deviceStorage();

  static const _name = 'cinema.json';
  final TextStorage _storage;

  Set<String> get hidden => _hidden;
  Set<String> _hidden = const {};

  Future<void> load() async {
    try {
      final text = await _storage.read(_name);
      final saved = text == null ? null : jsonDecode(text);
      final slugs = saved is Map ? saved['hidden'] : null;
      if (slugs is List) _use({...slugs.whereType<String>()});
    } catch (err) {
      debugPrint('Cinema scelti non letti: $err');
    }
  }

  /// False when the choice could not be saved: it holds until the app is closed.
  Future<bool> choose(Set<String> hidden) async {
    _use(hidden);
    try {
      await _storage.write(_name, jsonEncode({'hidden': [..._hidden]..sort()}));
      return true;
    } catch (err) {
      debugPrint('Cinema scelti non salvati: $err');
      return false;
    }
  }

  void _use(Set<String> hidden) {
    if (setEquals(hidden, _hidden)) return;
    _hidden = Set.unmodifiable(hidden);
    notifyListeners();
  }
}
