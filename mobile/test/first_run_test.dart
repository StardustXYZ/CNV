import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/first_run.dart';
import 'package:cnv/data/storage.dart';

void main() {
  Future<String?> noVotes() async => null;

  Future<bool> asks(TextStorage storage, {Future<String?> Function()? oldVotes, bool updated = false}) async {
    final first = FirstRun(storage: storage, oldVotes: oldVotes ?? noVotes, updated: () async => updated);
    await first.load();
    return first.asking;
  }

  test('a new install asks', () async => expect(await asks(MemoryStorage()), isTrue));

  test('who updates the app is not asked, now or later', () async {
    for (final name in ['data.json', 'cinema.json', 'personal.json', 'tema.txt']) {
      final storage = MemoryStorage()..texts[name] = 'x';
      expect(await asks(storage), isFalse, reason: name);
      storage.texts.remove(name);
      expect(await asks(storage), isFalse, reason: '$name, at the next start');
    }
    expect(await asks(MemoryStorage(), oldVotes: () async => '{}'), isFalse, reason: 'votes of the old web version');
    expect(await asks(MemoryStorage(), updated: true), isFalse, reason: 'opened before only without connection');
  });

  test('closed before Continua: it asks again, even with the data downloaded', () async {
    final storage = MemoryStorage();
    expect(await asks(storage), isTrue);
    storage.texts['data.json'] = '{}';
    expect(await asks(storage), isTrue);
  });

  test('after Continua it does not ask again', () async {
    final storage = MemoryStorage();
    final first = FirstRun(storage: storage, oldVotes: noVotes, updated: () async => false);
    await first.load();
    await first.finish();
    expect(first.asking, isFalse);
    expect(await asks(storage), isFalse);
  });

  test('where nothing can be saved it never asks', () async => expect(await asks(_Closed()), isFalse));
}

class _Closed extends MemoryStorage {
  @override
  Future<void> write(String name, String text) async => throw Exception('closed');
}
