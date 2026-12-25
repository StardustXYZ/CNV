import 'package:flutter/foundation.dart';

import 'storage.dart';

/// How "I miei cinema" is sorted, asked the first time the position is used. Only the answer
/// is kept, on this device: never the position.
class CinemaOrder {
  CinemaOrder({TextStorage? storage}) : _storage = storage ?? deviceStorage();

  static const _name = 'ordine-cinema.txt';
  static const _near = 'distanza', _byName = 'nome';

  final TextStorage _storage;

  /// True: always from the nearest. False: by name. Null: not chosen yet.
  Future<bool?> read() async {
    try {
      return switch ((await _storage.read(_name))?.trim()) { _near => true, _byName => false, _ => null };
    } catch (err) {
      debugPrint('Ordine dei cinema non letto: $err');
      return null;
    }
  }

  /// False when it cannot be kept here.
  Future<bool> choose({required bool near}) async {
    try {
      await _storage.write(_name, near ? _near : _byName);
      return true;
    } catch (err) {
      debugPrint('Ordine dei cinema non salvato: $err');
      return false;
    }
  }
}

/// The one of this device; the tests put their own.
CinemaOrder cinemaOrder = CinemaOrder();
