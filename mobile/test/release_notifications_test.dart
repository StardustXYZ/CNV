import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/account.dart';
import 'package:cnv/data/models.dart';
import 'package:cnv/data/notifications.dart';
import 'package:cnv/data/release_notifications.dart';
import 'package:cnv/data/repository.dart';
import 'package:cnv/data/sync.dart';

import 'account_test.dart' show FakeBackend;
import 'cinema_sync_test.dart' as cinemas show settle;
import 'notifications_test.dart' show FakePush, settle;
import 'personal_test.dart' show MemoryPersonal;
import 'widget_test.dart' show FakeRepository;

class OldRulesBackend extends FakeBackend {
  @override
  Future<void> saveLocalReleases(String uid, String phone, Map<String, String> dates, String today) async {
    throw const AccountError('Campo non consentito');
  }
}

class FakeAlarms implements ReleaseAlarms {
  final notices = <int, ReleaseNotice>{};
  final cancelled = <int>[];
  int scheduled = 0;
  bool fail = false;

  @override
  Future<Map<int, PendingNotice>> pending() async => {
    for (final n in notices.values) n.id: (title: n.title, body: n.body, payload: n.payload),
    9: (title: 'Altro', body: null, payload: null),
  };

  @override
  Future<void> schedule(ReleaseNotice notice) async {
    if (fail) throw StateError('Avviso rifiutato');
    notices[notice.id] = notice;
    scheduled++;
  }

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    notices.remove(id);
  }
}

CnvData uscite({String prima = '2026-12-16'}) => CnvData.fromJson({
  'generated_at': '2026-12-15T12:00+01:00',
  'films': [
    {'id': 1, 'title': 'Alba', 'status': 'in_uscita'},
    {'id': 2, 'title': 'Luna', 'status': 'in_uscita', 'since': prima},
    {'id': 3, 'title': 'Annunciato', 'status': 'in_uscita'},
    {'id': 4, 'title': 'Ritorno', 'status': 'in_uscita', 'since': '2026-04-02'},
    {'id': 5, 'title': 'In sala', 'status': 'in_sala'},
    {'id': 6, 'title': 'Già iniziato', 'status': 'in_uscita'},
  ],
  'shows': [
    {'f': 2, 'c': 'garden', 'd': '2026-12-22', 't': '19:00'},
    {'f': 2, 'c': 'italia', 'd': prima, 't': '21:00'},
    {'f': 2, 'c': 'garden', 'd': prima, 't': '22:00'},
    for (final id in [1, 4, 5, 6]) {'f': id, 'c': 'garden', 'd': '2026-12-16', 't': '20:00'},
    {'f': 6, 'c': 'garden', 'd': '2026-12-15', 't': '19:00'},
  ],
  'coming': [
    {'f': 3, 'c': 'garden', 'd': '2026-12-16'},
  ],
});

void main() {
  const oggi = '2026-12-15';
  const voti = {1: '?', 2: 'V', 3: 'V', 4: 'V', 5: 'V', 6: 'V'};

  test('le prime uscite della giornata hanno un solo avviso, prima i V', () {
    final data = uscite();
    final all = releasePlan(data, oggi, 'all', voti).single;
    expect(all.body, 'Luna, Alba');
    final wanted = releasePlan(data, oggi, 'v', voti).single;
    expect(wanted.title, '🎬 Esce oggi: Luna');
    expect(wanted.midnight.location.name, 'Europe/Rome');
    expect(wanted.midnight.hour, 0);
    expect(wanted.midnight.minute, 0);
    expect(wanted.midnight.isAtSameMomentAs(DateTime.utc(2026, 12, 15, 23)), isTrue);
    expect(releasePlan(data, oggi, 'off', voti), isEmpty);
    expect(releasePlan(data, oggi, 'sconosciuto', voti), isEmpty);
    expect(releasePlan(data, '2026-12-16', 'all', voti), isEmpty);
  });

  test('la mezzanotte di Roma segue anche l’ora legale', () {
    final midnight = ReleaseNotice('2026-07-12', const []).midnight;
    expect(midnight.isAtSameMomentAs(DateTime.utc(2026, 7, 11, 22)), isTrue);
    expect(romeDay(DateTime.utc(2026, 7, 11, 21, 59)), '2026-07-11');
    expect(romeDay(DateTime.utc(2026, 7, 11, 22)), '2026-07-12');
  });

  test('rinvio, cambio di voto e disattivazione aggiornano solo le uscite', () async {
    final alarms = FakeAlarms();
    expect(await syncReleases(alarms, uscite(), oggi, 'all', voti), {'1': '2026-12-16', '2': '2026-12-16'});
    await syncReleases(alarms, uscite(), oggi, 'all', voti);
    expect(alarms.scheduled, 1);
    final rinvio = uscite(prima: '2026-12-19');
    expect(await syncReleases(alarms, rinvio, oggi, 'v', voti), {'2': '2026-12-19'});
    expect(alarms.cancelled, [20261216]);
    expect(alarms.notices.keys, [20261219]);
    expect(await syncReleases(alarms, rinvio, oggi, 'v', {2: 'S'}), isEmpty);
    expect(alarms.notices, isEmpty);
    await syncReleases(alarms, rinvio, oggi, 'all', voti);
    await syncReleases(alarms, rinvio, oggi, 'off', voti);
    expect(alarms.notices, isEmpty);
    expect(alarms.cancelled, isNot(contains(9)));
  });

  test('il cambio di giorno lascia ad Android il tempo di mostrare l’avviso', () async {
    final alarms = FakeAlarms();
    await syncReleases(alarms, uscite(), oggi, 'v', voti);
    await syncReleases(alarms, uscite(), '2026-12-16', 'v', voti);
    expect(alarms.notices.keys, [20261216]);
    expect(alarms.scheduled, 1);
    await syncReleases(alarms, uscite(), '2026-12-16', 'off', voti);
    expect(alarms.notices, isEmpty);
  });

  test('un avviso rifiutato da Android resta a carico del server', () async {
    final alarms = FakeAlarms()..fail = true;
    expect(await syncReleases(alarms, uscite(), oggi, 'v', voti), isEmpty);
  });

  test('alla riapertura restano su Firebase le uscite di oggi, anche se Android le ha già mostrate', () {
    final prima = {'1': '2026-12-14', '2': oggi, '3': '2026-12-16'};
    expect(phoneReleases(prima, {'4': '2026-12-17'}, oggi), {'2': oggi, '4': '2026-12-17'});
  });

  test('con le vecchie regole Firestore resta solo la notifica del server', () async {
    final backend = OldRulesBackend()..notify['capo'] = 'all';
    final account = AccountStore(backend);
    final alarms = FakeAlarms();
    final push = FakePush()..granted = true;
    final store = NotificationStore(account, backend, push, phoneId: () async => 'prova-123', alarms: alarms);
    final personal = MemoryPersonal();
    final data = DataStore(
      FakeRepository(LoadResult(uscite(), offline: false)),
      clock: () => DateTime.utc(2026, 12, 15, 22),
    );
    await data.refresh();
    await account.signInWithGoogle();
    await settle();
    store.watchReleases(data, personal);
    await settle();
    expect(alarms.scheduled, 1);
    expect(alarms.notices, isEmpty);
    expect(backend.phones['capo'], {'prova-123': 'tok-1'});
    store.dispose();
    account.dispose();
    personal.dispose();
    data.dispose();
  });

  test('dati, consenso, voti e uscita dall’account aggiornano la coda del telefono', () async {
    final backend = FakeBackend();
    final account = AccountStore(backend);
    final push = FakePush();
    final alarms = FakeAlarms();
    final store = NotificationStore(account, backend, push, phoneId: () async => 'prova-123', alarms: alarms);
    final personal = MemoryPersonal();
    final repo = FakeRepository(LoadResult(uscite(), offline: true));
    final data = DataStore(repo, clock: () => DateTime.utc(2026, 12, 15, 22, 59));
    store.watchReleases(data, personal);
    await account.signInWithGoogle();
    await data.refresh();
    await settle();
    await store.setLastDays(true);
    await settle();
    expect(alarms.notices, isEmpty);
    await store.setMode('v');
    await personal.toggleVote(2, 'V', today: oggi);
    await settle();
    expect(backend.localReleases['prova-123'], {'2': '2026-12-16'});
    repo.result = LoadResult(uscite(prima: '2026-12-19'), offline: false);
    await data.refresh();
    await settle();
    expect(backend.localReleases['prova-123'], {'2': '2026-12-19'});
    expect(alarms.notices.keys, [20261219]);
    await store.setMode('off');
    await settle();
    expect(backend.localReleases['prova-123'], isEmpty);
    expect(alarms.notices, isEmpty);
    await store.setMode('all');
    await settle();
    expect(alarms.notices, hasLength(2));
    await store.setLastDays(false);
    await store.setMode('off');
    await settle();
    expect(backend.localReleases, isEmpty);
    await store.setMode('all');
    await settle();
    expect(backend.localReleases['prova-123'], {'1': '2026-12-16', '2': '2026-12-19'});
    await account.signOut();
    await settle();
    expect(alarms.notices, isEmpty);
    store.dispose();
    account.dispose();
    personal.dispose();
    data.dispose();
  });

  group('con «I miei cinema»', () {
    // Natale esce al Garden il 23 e al Citrigno il 25; Altrove è al Garden dal 10 e arriva al
    // Citrigno il 25; Torna è già passato al Citrigno in ottobre; Solo Garden esce solo lì
    CnvData natale() => CnvData.fromJson({
      'generated_at': '2026-12-22T00:20+01:00',
      'cinemas': [
        for (final c in ['citrigno', 'garden']) {'slug': c, 'name': c, 'url': ''},
      ],
      'films': [
        {'id': 1, 'title': 'Natale', 'status': 'in_uscita', 'since': '2026-12-23',
          'at': {'garden': ['2026-12-23', null], 'citrigno': ['2026-12-25', null]}},
        {'id': 2, 'title': 'Altrove', 'status': 'in_sala', 'since': '2026-12-10',
          'at': {'garden': ['2026-12-10', '2026-12-22'], 'citrigno': ['2026-12-25', null]}},
        {'id': 3, 'title': 'Torna', 'status': 'in_sala', 'since': '2026-10-01',
          'at': {'garden': ['2026-12-10', '2026-12-22'], 'citrigno': ['2026-10-01', '2026-10-08']}},
        {'id': 4, 'title': 'Solo Garden', 'status': 'in_uscita', 'since': '2026-12-23',
          'at': {'garden': ['2026-12-23', null]}},
      ],
      'shows': [
        {'f': 1, 'c': 'garden', 'd': '2026-12-23', 't': '21:00'},
        {'f': 4, 'c': 'garden', 'd': '2026-12-23', 't': '21:00'},
        for (final id in [2, 3]) {'f': id, 'c': 'garden', 'd': '2026-12-22', 't': '21:00'},
        for (final id in [1, 2, 3]) {'f': id, 'c': 'citrigno', 'd': '2026-12-25', 't': '21:00'},
      ],
    });

    test('l’avviso segue i cinema scelti, anche se cambiano dopo averlo programmato', () async {
      final backend = FakeBackend()..notify['capo'] = 'all';
      final account = AccountStore(backend);
      final alarms = FakeAlarms();
      final store = NotificationStore(account, backend, FakePush()..granted = true,
          phoneId: () async => 'prova-123', alarms: alarms);
      final personal = MemoryPersonal();
      final data = DataStore(FakeRepository(LoadResult(natale(), offline: false)), clock: () => DateTime.utc(2026, 12, 22, 10));
      final sync = VoteSync(account, personal, cinemas: data.myCinemas);
      await data.refresh();
      store.watchReleases(data, personal);
      await account.signInWithGoogle();
      await cinemas.settle();
      const tutti = {'1': '2026-12-23', '4': '2026-12-23'};
      expect(alarms.notices.keys, [20261223]);
      expect(backend.localReleases['prova-123'], tutti);

      await data.myCinemas.choose({'garden'});
      await cinemas.settle();
      expect(alarms.notices.keys, [20261225]);
      expect(alarms.notices[20261225]!.body, 'Altrove, Natale'); // non Torna: lì c’è già stato
      expect(backend.localReleases['prova-123'], {'1': '2026-12-25', '2': '2026-12-25'});

      backend.cinemas.write('capo', {}); // riaccesi da un altro telefono
      await cinemas.settle();
      expect(alarms.notices.keys, [20261223]);
      expect(backend.localReleases['prova-123'], tutti);

      sync.dispose();
      store.dispose();
      account.dispose();
      personal.dispose();
      data.dispose();
    });

    test('a mezzanotte passata: resta l’avviso in coda di un mio cinema, non quello di un altro', () async {
      const oggi = '2026-12-23';
      for (final (hidden, restano) in [(<String>{}, 1), ({'garden'}, 0)]) {
        final alarms = FakeAlarms();
        await syncReleases(alarms, natale(), '2026-12-22', 'all', const {});
        expect(alarms.notices.keys, [20261223]);
        await syncReleases(alarms, natale().following(hidden), oggi, 'all', const {});
        expect(alarms.notices.containsKey(20261223), restano == 1, reason: '$hidden');
      }
    });
  });
}
