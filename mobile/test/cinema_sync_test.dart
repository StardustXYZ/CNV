import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/account.dart';
import 'package:cnv/data/my_cinemas.dart';
import 'package:cnv/data/storage.dart';
import 'package:cnv/data/sync.dart';

import 'account_test.dart' show FakeBackend;
import 'personal_test.dart' show MemoryPersonal;

/// The cinemas off of each account, in memory, shared by the "phones" of the test.
class FakeCinemaCloud {
  final hidden = <String, Set<String>>{};
  final _watchers = <FakeCinemaRemote>[];
  bool offline = false;
  bool refuses = false; // the old rules, which do not know the field
  int sends = 0;

  void write(String uid, Set<String> slugs) {
    hidden[uid] = {...slugs};
    for (final w in [..._watchers]) {
      if (w.uid == uid) w._out?.add(hidden[uid]);
    }
  }
}

class FakeCinemaRemote implements CinemaRemote {
  FakeCinemaRemote(this.cloud, this.uid);

  final FakeCinemaCloud cloud;
  @override
  final String uid;
  StreamController<Set<String>?>? _out;

  @override
  Future<Set<String>?> fetch() async => cloud.offline ? throw Exception('unavailable') : cloud.hidden[uid];

  @override
  Stream<Set<String>?> watch() {
    cloud._watchers.add(this);
    final out = _out = StreamController<Set<String>?>(onCancel: () => cloud._watchers.remove(this));
    out.add(cloud.hidden[uid]);
    return out.stream;
  }

  @override
  Future<void> send(Set<String> hidden) async {
    cloud.sends++;
    _out?.add(hidden); // seen here at once, before the server answers
    if (cloud.offline) return Completer<void>().future; // Firestore waits for the connection
    await Future<void>.delayed(Duration.zero);
    if (cloud.refuses) {
      _out?.add(cloud.hidden[uid]); // taken back
      throw Exception('permission-denied');
    }
    cloud.write(uid, hidden);
  }
}

Future<void> settle() async {
  for (var i = 0; i < 12; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late FakeCinemaCloud cloud;
  setUp(() => cloud = FakeCinemaCloud());

  MyCinemas phone([MemoryStorage? storage]) => MyCinemas(storage: storage ?? MemoryStorage());
  Future<void> link(MyCinemas p, String uid) async {
    await p.connect(FakeCinemaRemote(cloud, uid));
    await settle();
  }

  test('the choice made without an account goes to the first one that signs in', () async {
    final p = phone();
    await p.choose({'garden'});
    await link(p, 'a');
    expect(cloud.hidden['a'], {'garden'});
  });

  test('no choice: nothing is written in the account', () async {
    await link(phone(), 'a');
    expect(cloud.sends, 0);
  });

  test('the account already has a choice: that one counts', () async {
    cloud.hidden['a'] = {'unical'};
    final p = phone();
    await p.choose({'garden'});
    await link(p, 'a');
    expect(p.hidden, {'unical'});
    expect(cloud.hidden['a'], {'unical'});
  });

  test('a change on a phone reaches the other, also "all followed"', () async {
    final one = phone(), two = phone();
    await link(one, 'a');
    await link(two, 'a');
    await one.choose({'garden'});
    await settle();
    expect(two.hidden, {'garden'});
    await two.choose({});
    await settle();
    expect(one.hidden, isEmpty);
    await one.choose({'unical'}); // each change waits for its own answer only
    await settle();
    expect(two.hidden, {'unical'});
  });

  test('another account does not inherit the choice, and the first finds its own again', () async {
    final p = phone();
    await link(p, 'a');
    await p.choose({'garden'});
    await settle();
    await p.disconnect();
    expect(p.hidden, {'garden'}); // signed out: nothing changes
    await link(p, 'b');
    expect(p.hidden, isEmpty);
    expect(cloud.hidden.containsKey('b'), isFalse);
    await p.disconnect();
    await link(p, 'a');
    expect(p.hidden, {'garden'});
  });

  test('changed without connection: kept after a restart, then sent', () async {
    final storage = MemoryStorage();
    final p = phone(storage);
    await link(p, 'a');
    cloud.offline = true;
    await p.choose({'garden'});
    await settle();
    expect(cloud.hidden['a'], isNull);

    cloud.hidden['a'] = {'unical'}; // what the server still has
    cloud.offline = false;
    final again = phone(storage);
    await again.load();
    expect(again.hidden, {'garden'});
    await link(again, 'a');
    expect(again.hidden, {'garden'});
    expect(cloud.hidden['a'], {'garden'});
  });

  test('once the account has it, a later change elsewhere counts more', () async {
    final storage = MemoryStorage();
    final p = phone(storage);
    await link(p, 'a');
    await p.choose({'garden'});
    await settle();
    cloud.hidden['a'] = {'unical'}; // with this phone off
    final again = phone(storage);
    await again.load();
    await link(again, 'a');
    expect(again.hidden, {'unical'});
  });

  test('no connection at the start: a later retry links it', () async {
    cloud.hidden['a'] = {'garden'};
    cloud.offline = true;
    final p = phone();
    await link(p, 'a');
    expect(p.hidden, isEmpty);
    cloud.offline = false;
    await p.retry();
    await settle();
    expect(p.hidden, {'garden'});
  });

  test('chosen after signing in, with the account not reached yet: the new choice counts', () async {
    cloud.hidden['a'] = {'unical'};
    cloud.offline = true;
    final p = phone();
    await link(p, 'a');
    await p.choose({'garden'});
    await settle();
    cloud.offline = false;
    await p.retry();
    await settle();
    expect(p.hidden, {'garden'});
    expect(cloud.hidden['a'], {'garden'});
  });

  test('refused by the account (old rules): the choice stays here, and it is said', () async {
    cloud.refuses = true;
    final p = phone();
    await link(p, 'a');
    await p.choose({'garden'});
    await settle();
    expect(p.hidden, {'garden'});
    expect(p.notInAccount, isTrue);
    cloud.refuses = false;
    await p.retry();
    await settle();
    expect(p.notInAccount, isFalse);
    expect(cloud.hidden['a'], {'garden'});
  });

  test('the document of the account is gone: the phone keeps its choice and sends it again', () async {
    final p = phone();
    await link(p, 'a');
    await p.choose({'garden'});
    await settle();
    cloud.hidden.remove('a');
    await p.retry();
    await p.resend();
    await settle();
    expect(p.hidden, {'garden'});
    expect(cloud.hidden['a'], {'garden'});
  });

  test('values that are not cinemas are left out', () {
    expect(hiddenCinemasOf({'hiddenCinemas': ['garden', 3, null]}), {'garden'});
    expect(hiddenCinemasOf({'hiddenCinemas': 'garden'}), isNull);
    expect(hiddenCinemasOf({}), isNull);
    expect(hiddenCinemasOf(null), isNull);
  });

  group('with the sign-in', () {
    test('signing in and out, another account, the account deleted', () async {
      final backend = FakeBackend();
      final account = AccountStore(backend);
      final cinemas = phone();
      await cinemas.choose({'garden'});
      VoteSync(account, MemoryPersonal(), cinemas: cinemas);
      await account.signInWithGoogle();
      await settle();
      expect(backend.cinemas.hidden['capo'], {'garden'});
      await account.signOut();
      await settle();

      await account.signInWithEmail('amico@example.com', 'segreta1');
      await settle();
      expect(cinemas.hidden, isEmpty);
      await cinemas.choose({'unical'});
      await settle();
      expect(backend.cinemas.hidden, {'capo': {'garden'}, 'amico': {'unical'}});

      await account.deleteAccount('amico');
      await settle();
      expect(cinemas.hidden, {'unical'}); // stays on the phone, like the votes
      await account.signInWithGoogle();
      await settle();
      expect(cinemas.hidden, {'garden'});
    });

    test('the check of a second account fails: the first one\'s cinemas are put away at once', () async {
      final backend = FakeBackend();
      final account = AccountStore(backend);
      final cinemas = phone();
      VoteSync(account, MemoryPersonal(), cinemas: cinemas);
      await account.signInWithGoogle();
      await settle();
      await cinemas.choose({'garden'});
      await settle();
      await account.signOut();
      backend.offline = true;
      await account.signInWithEmail('amico@example.com', 'segreta1');
      await settle();
      expect(account.admission, Admission.error);
      expect(cinemas.hidden, isEmpty);
      await cinemas.choose({'unical'});
      backend.offline = false;
      await account.checkAdmission();
      await settle();
      expect(backend.cinemas.hidden, {'capo': {'garden'}, 'amico': {'unical'}});
    });
  });
}
