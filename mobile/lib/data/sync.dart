import 'dart:async';

import 'account.dart';
import 'my_cinemas.dart';
import 'personal.dart';

/// Links the votes and the cinemas chosen to the account while it is signed in and admitted,
/// and unlinks them when it signs out (both stay on the phone).
class VoteSync {
  VoteSync(this.account, this.personal, {this.cinemas}) {
    account.addListener(_update);
    account.afterDelete.add(personal.forgetAccount);
    account.afterFailedDelete.add(personal.resendAll);
    if (cinemas case final c?) {
      account.afterDelete.add(c.forgetAccount);
      account.afterFailedDelete.add(c.resend);
    }
    _update();
  }

  final AccountStore account;
  final PersonalStore personal;
  final MyCinemas? cinemas;
  String? _linkedUid;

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
    account.afterDelete.remove(personal.forgetAccount);
    account.afterFailedDelete.remove(personal.resendAll);
    _linkedUid = null;
    if (cinemas case final c?) {
      account.afterDelete.remove(c.forgetAccount);
      account.afterFailedDelete.remove(c.resend);
      unawaited(c.disconnect());
    }
  }
}
