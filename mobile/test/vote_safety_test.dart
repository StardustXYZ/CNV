import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/personal.dart';
import 'package:cnv/data/storage.dart';
import 'package:cnv/data/storage_io.dart' show FileStorage;

import 'package:cnv/data/account.dart';
import 'package:cnv/data/sync.dart';

import 'account_test.dart' show FakeBackend;
import 'sync_test.dart' show FakeCloud, FakeRemote, settle;

/// An account that answers only when told to.
class SlowRemote extends FakeRemote {
  SlowRemote(super.cloud, super.uid);

  final gate = Completer<void>();

  @override
  Future<Map<String, dynamic>?> fetch() async {
    await gate.future;
    return super.fetch();
  }
}

/// A full phone, or a slow one.
class TroubledStorage extends MemoryStorage {
  bool full = false;
  final waits = <Duration>[]; // how long each of the next writes takes

  @override
  Future<void> write(String name, String text) async {
    if (waits.isNotEmpty) await Future<void>.delayed(waits.removeAt(0));
    if (full) throw Exception('No space left on device');
    await super.write(name, text);
  }
}

/// The app opened (again) on the phone with this storage.
Future<PersonalStore> open(TextStorage storage) async {
  final store = PersonalStore(storage: storage, oldWebVotes: () async => null);
  await store.load();
  return store;
}

void main() {
  group('one phone, two accounts', () {
    test('the votes of the first account never reach the second, and come back with the first', () async {
      final cloud = FakeCloud(), storage = MemoryStorage();
      final phone = await open(storage);
      await phone.connect(FakeRemote(cloud, 'a'));
      await phone.toggleVote(1, 'S', today: '2026-12-10');
      await phone.setSeen(1, cinema: 'garden');
      await phone.disconnect();
      expect(phone.vote(1), 'S'); // signed out: still on the phone
      await phone.toggleVote(2, 'V', today: '2026-12-11'); // and changes wait for the same account

      await phone.connect(FakeRemote(cloud, 'b'));
      await settle();
      expect(phone.votesById, isEmpty);
      expect(cloud.docs['b']?['votes'] ?? {}, isEmpty);
      await phone.toggleVote(9, 'V', today: '2026-12-12');

      await phone.connect(FakeRemote(cloud, 'a'));
      await settle();
      expect(phone.votesById, {1: 'S', 2: 'V'});
      expect(phone.seen[1]!.cinema, 'garden');
      expect(cloud.docs['a']!['votes'], {'1': 'S', '2': 'V'});
      expect(cloud.docs['b']!['votes'], {'9': 'V'});
    });

    test('also after the app was closed, and with the second account offline', () async {
      final cloud = FakeCloud(), storage = MemoryStorage();
      final before = await open(storage);
      await before.connect(FakeRemote(cloud, 'a'));
      await before.toggleVote(1, 'V', today: '2026-12-10');
      await before.disconnect();

      final phone = await open(storage);
      cloud.offline = true;
      await phone.connect(FakeRemote(cloud, 'b'));
      expect(phone.sync, SyncState.error);
      expect(phone.votesById, isEmpty);
      cloud.offline = false;
      await phone.reconnect();
      await settle();
      expect(cloud.docs['b']?['votes'] ?? {}, isEmpty);
    });

    test('no room to put the first account aside: nothing is mixed and nothing is lost', () async {
      final cloud = FakeCloud(), storage = TroubledStorage();
      final phone = await open(storage);
      await phone.connect(FakeRemote(cloud, 'a'));
      await phone.toggleVote(1, 'V', today: '2026-12-10');
      await phone.disconnect();
      storage.full = true;
      await phone.connect(FakeRemote(cloud, 'b'));
      expect(phone.sync, SyncState.error);
      expect(phone.votesById, {1: 'V'});
      expect(cloud.docs['b'], isNull);
    });

    test('a slow answer arriving after signing out does not link the account again', () async {
      final cloud = FakeCloud()..docs['a'] = {'votes': {'5': 'V'}};
      final phone = await open(MemoryStorage());
      final slow = SlowRemote(cloud, 'a');
      final linking = phone.connect(slow);
      await settle();
      await phone.disconnect();
      slow.gate.complete();
      await linking;
      expect(phone.linked, isFalse);
      expect(phone.sync, SyncState.off);
      expect(phone.votesById, isEmpty);
    });
  });

  group('linking the same account again', () {
    test('what changed on the phone without connection is kept', () async {
      final cloud = FakeCloud(), storage = MemoryStorage();
      final before = await open(storage);
      await before.connect(FakeRemote(cloud, 'a'));
      await before.toggleVote(1, 'V', today: '2026-12-10');
      await before.toggleVote(2, 'V', today: '2026-12-10');
      await settle();
      before.dispose();

      final phone = await open(storage);
      cloud.offline = true;
      await phone.connect(FakeRemote(cloud, 'a'));
      await phone.toggleVote(1, 'S', today: '2026-12-12'); // seen
      await phone.toggleVote(2, 'V', today: '2026-12-12'); // vote removed
      cloud.offline = false;
      await phone.reconnect();
      await settle();
      expect(phone.votesById, {1: 'S'});
      expect(phone.seen[1]!.date, '2026-12-12');
      expect(cloud.docs['a']!['votes'], {'1': 'S'});
    });

    test('a vote removed on another phone does not come back', () async {
      final cloud = FakeCloud(), storageB = MemoryStorage();
      final a = await open(MemoryStorage()), b = await open(storageB);
      await a.connect(FakeRemote(cloud, 'me'));
      await b.connect(FakeRemote(cloud, 'me'));
      await a.toggleVote(1, 'V', today: '2026-12-10');
      await settle();
      expect(b.vote(1), 'V');
      await b.disconnect();
      b.dispose();

      await a.toggleVote(1, 'V', today: '2026-12-11'); // removed
      final again = await open(storageB);
      await again.connect(FakeRemote(cloud, 'me'));
      await settle();
      expect(again.votesById, isEmpty);
      expect(cloud.docs['me']!['votes'], isEmpty);
    });

    test('a change still waiting when the app closes is sent the next time', () async {
      final cloud = FakeCloud(), storage = MemoryStorage();
      final before = await open(storage);
      await before.connect(FakeRemote(cloud, 'a'));
      await before.toggleVote(1, 'V', today: '2026-12-10');
      await settle();
      cloud.offline = true;
      await before.toggleVote(1, '?', today: '2026-12-11');
      await settle();
      await before.disconnect(); // closed: the browser forgets what was waiting
      cloud.offline = false;

      final phone = await open(storage);
      await phone.connect(FakeRemote(cloud, 'a'));
      await settle();
      expect(phone.votesById, {1: '?'});
      expect(cloud.docs['a']!['votes'], {'1': '?'});
    });

    test('the account lost its document: the phone fills it again', () async {
      final cloud = FakeCloud(), storage = MemoryStorage();
      final phone = await open(storage);
      await phone.connect(FakeRemote(cloud, 'a'));
      await phone.toggleVote(1, 'V', today: '2026-12-10');
      await phone.disconnect();
      cloud.docs.clear();
      await phone.connect(FakeRemote(cloud, 'a'));
      await settle();
      expect(phone.votesById, {1: 'V'});
      expect(cloud.docs['a']!['votes'], {'1': 'V'});
    });
  });

  group('saving on the phone', () {
    test('two quick votes: the last one wins even if the first write is slower', () async {
      final storage = TroubledStorage()
        ..waits.addAll([const Duration(milliseconds: 40), const Duration(milliseconds: 1)]);
      final phone = await open(storage);
      final first = phone.toggleVote(1, 'V', today: '2026-12-10');
      final second = phone.toggleVote(2, 'V', today: '2026-12-10');
      await Future.wait([first, second]);
      expect((await open(storage)).votesById, {1: 'V', 2: 'V'});
    });
  });

  group('a phone with no room left', () {
    test('it says so, and stops saying it once a write works', () async {
      final storage = TroubledStorage()..full = true;
      final phone = await open(storage);
      await phone.importJson('{"votes":{"1":"V"}}');
      expect(phone.saveFailed, isTrue);
      storage.full = false;
      await phone.toggleVote(2, 'V', today: '2026-12-10');
      expect(phone.saveFailed, isFalse);
      expect((await open(storage)).votesById, {1: 'V', 2: 'V'});
    });
  });

  test('the copy to share does not name the account', () async {
    final phone = await open(MemoryStorage());
    await phone.connect(FakeRemote(FakeCloud(), 'codice-account'));
    await phone.toggleVote(1, 'V', today: '2026-12-10');
    expect(phone.exportJson(), isNot(contains('codice-account')));
  });

  test('a deleted account leaves its votes to the next one', () async {
    final cloud = FakeCloud();
    final phone = await open(MemoryStorage());
    await phone.connect(FakeRemote(cloud, 'a'));
    await phone.toggleVote(1, 'V', today: '2026-12-10');
    await phone.forgetAccount();
    await phone.connect(FakeRemote(cloud, 'nuovo'));
    await settle();
    expect(cloud.docs['nuovo']!['votes'], {'1': 'V'});
  });

  group('signed in for real', () {
    Future<void> wait() => Future<void>.delayed(const Duration(milliseconds: 20));

    test('a deletion stopped halfway: the votes are still there, here and in the account', () async {
      final backend = FakeBackend(), storage = MemoryStorage();
      final account = AccountStore(backend), phone = await open(storage);
      VoteSync(account, phone);
      await account.signInWithGoogle();
      await wait();
      await phone.toggleVote(1, 'V', today: '2026-12-10');
      backend.failsHalfway = true;
      await expectLater(account.deleteAccount('capo'), throwsA(isA<AccountError>()));
      await wait();
      expect(backend.cloud.docs['capo']!['votes'], {'1': 'V'});
      final again = await open(storage);
      await again.connect(FakeRemote(backend.cloud, 'capo'));
      expect(again.votesById, {1: 'V'});
    });

    test('the second account cannot be checked yet: its votes are not given to the first', () async {
      final backend = FakeBackend();
      final account = AccountStore(backend), phone = await open(MemoryStorage());
      VoteSync(account, phone);
      await account.signInWithGoogle();
      await wait();
      await phone.toggleVote(1, 'V', today: '2026-12-10');
      await account.signOut();
      await wait();
      backend.offline = true;
      await account.signInWithEmail('amico@example.com', 'segreta1');
      await wait();
      expect(phone.votesById, isEmpty);
      await phone.toggleVote(2, 'V', today: '2026-12-11');
      backend.offline = false;
      await account.checkAdmission();
      await wait();
      expect(backend.cloud.docs['amico']!['votes'], {'2': 'V'});
      expect(backend.cloud.docs['capo']!['votes'], {'1': 'V'});
    });
  });

  test('two writes of the same file at the same time both succeed', () async {
    final dir = await Directory.systemTemp.createTemp('cnv-scritture');
    addTearDown(() => dir.delete(recursive: true));
    final storage = FileStorage(() async => dir);
    await Future.wait([storage.write('tema.txt', 'viola'), storage.write('tema.txt', 'notte')]);
    expect(await storage.read('tema.txt'), 'notte');
    expect(dir.listSync(), hasLength(1));
  });

  group('wrong dates in a copy', () {
    test('they are dropped, the votes stay', () async {
      final phone = await open(MemoryStorage());
      await phone.importJson(jsonEncode({
        'votes': {'1': 'S', '2': 'S', '3': 'S'},
        'seen': {
          '1': {'date': 'bad', 'cinema': 'garden'},
          '2': {'date': '2026-02-31', 'cinema': null},
          '3': {'date': '2026-11-02', 'cinema': null},
        },
        'exported': {'4': 'ieri', '5': '2026-11-02'},
        'diary': {'1': '2026-13-01', '3': '2026-11-03'},
      }));
      expect(phone.votesById, {1: 'S', 2: 'S', 3: 'S'});
      expect([phone.seen[1]!.date, phone.seen[2]!.date, phone.seen[3]!.date], [null, null, '2026-11-02']);
      expect(phone.seen[1]!.cinema, 'garden');
      expect(phone.exported, {5: '2026-11-02'});
      expect(phone.diary, {3: '2026-11-03'});
    });
  });
}
