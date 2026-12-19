import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'storage.dart';

TextStorage deviceStorage() => FileStorage(getApplicationSupportDirectory);

Future<String?> oldWebVotes() async => null;

/// One file per text, in the app's own folder on the phone.
class FileStorage implements TextStorage {
  FileStorage(this._folder);

  final Future<Directory> Function() _folder;
  static final _queue = <String, Future<void>>{}; // the writes of a file, one after the other

  Future<File> _file(String name) async => File('${(await _folder()).path}${Platform.pathSeparator}$name');

  @override
  Future<String?> read(String name) async {
    try {
      final file = await _file(name);
      return await file.exists() ? await file.readAsString() : null;
    } catch (err) {
      debugPrint('$name non leggibile: $err');
      return null;
    }
  }

  @override
  Future<void> write(String name, String text) async {
    final file = await _file(name);
    final before = _queue[file.path] ?? Future.value();
    final mine = before.then((_) => _replace(file, text));
    _queue[file.path] = mine.catchError((_) {}); // a failed write does not stop the next ones
    await mine;
  }

  /// Beside it first: if the app closes or the phone is full, the old text is still whole.
  static Future<void> _replace(File file, String text) async {
    final fresh = File('${file.path}.tmp');
    try {
      await fresh.writeAsString(text, flush: true);
      await fresh.rename(file.path);
    } catch (_) {
      if (await fresh.exists()) await fresh.delete();
      rethrow;
    }
  }
}
