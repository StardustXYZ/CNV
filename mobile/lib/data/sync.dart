import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'account.dart';
import 'device_words.dart';
import 'my_cinemas.dart';
import 'personal.dart';

/// Links the votes and the cinemas chosen to the account while it is signed in and admitted,
/// and unlinks them when it signs out (the votes leave the phone, the choice of cinemas stays).
class VoteSync {
  VoteSync(this.account, this.personal, {this.cinemas}) {
    account.addListener(_update);
    account.afterSignOut.add(_leave);
    account.afterDelete.add(_forget);
    account.afterFailedDelete.add(personal.resendAll);
    if (cinemas case final c?) {
      account.afterFailedDelete.add(c.resend);
    }
    _update();
  }

  final AccountStore account;
  final PersonalStore personal;
  final MyCinemas? cinemas;
  String? _linkedUid;

  /// Signed out by the user: the votes of [uid] stay only in the account. A session that ends by
  /// itself, or in another tab, does not pass from here: then they stay, so nothing is lost.
  Future<void> _leave(String uid) async {
    if (await personal.leave(uid)) return;
    throw AccountError('Sei uscito, ma i voti restano $onThisDevice: le ultime modifiche non sono ancora '
        'nell’account e non c’è spazio per metterle da parte.');
  }

  /// The account [uid] was deleted by the user: its votes leave the phone, the choice of cinemas stays.
  Future<void> _forget(String uid) async {
    await cinemas?.forgetAccount();
    if (await personal.forgetAccount(uid)) return;
    throw AccountError('Account eliminato, ma $onThisDevice non sono riuscito a cancellare i voti: '
        'libera un po’ di spazio e ${kIsWeb ? 'cancella i dati del sito' : 'cancella i dati di CNV dalle impostazioni'}.');
  }

  void _update() {
    final user = account.user;
    final wanted = user != null && account.admission == Admission.admitted ? user.uid : null;
    // A failed check (no connection) does not unlink: the votes keep waiting for the account
    if (user != null && wanted == null && account.admission != Admission.notAdmitted) {
      if (account.admission == Admission.error) {
        unawaited(personal.makeRoomFor(user.uid));
        unawaited(cinemas?.makeRoomFor(user.uid));
      }
      return;
    }
    if (wanted == _linkedUid) return;
    _linkedUid = wanted;
    final remote = wanted == null ? null : account.remoteFor(wanted);
    if (remote == null) {
      personal.disconnect();
      unawaited(cinemas?.disconnect());
    } else {
      unawaited(_connect(remote));
    }
  }

  /// The votes first: the choice of the cinemas alone must not create the document, or an
  /// account that lost it would look like one whose votes were all removed.
  Future<void> _connect(PersonalRemote remote) async {
    final uid = remote.uid;
    unawaited(cinemas?.makeRoomFor(uid));
    await personal.connect(remote);
    if (_linkedUid != uid) return; // signed out meanwhile
    final chosen = account.cinemasFor(uid);
    if (chosen != null) await cinemas?.connect(chosen);
  }

  void dispose() {
    account.removeListener(_update);
    account.afterSignOut.remove(_leave);
    account.afterDelete.remove(_forget);
    account.afterFailedDelete.remove(personal.resendAll);
    _linkedUid = null;
    if (cinemas case final c?) {
      account.afterFailedDelete.remove(c.resend);
      unawaited(c.disconnect());
    }
  }
}
