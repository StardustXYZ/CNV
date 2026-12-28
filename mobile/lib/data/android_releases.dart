import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../l10n/tr.dart';
import 'release_notifications.dart';

class AndroidReleaseAlarms implements ReleaseAlarms {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  @override
  Future<Map<int, PendingNotice>> pending() async {
    if (!_ready) {
      const settings = InitializationSettings(android: AndroidInitializationSettings('ic_notifica'));
      _ready = await _plugin.initialize(settings) == true;
      if (!_ready) throw StateError('Notifiche locali non disponibili');
    }
    return {
      for (final n in await _plugin.pendingNotificationRequests())
        n.id: (title: n.title, body: n.body, payload: n.payload),
    };
  }

  @override
  Future<void> schedule(ReleaseNotice notice) => _plugin.zonedSchedule(
    notice.id,
    notice.title,
    notice.body,
    notice.midnight,
    NotificationDetails(
      android: AndroidNotificationDetails('cnv-uscite', tr.outToday, importance: Importance.high),
    ),
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    payload: notice.payload,
  );

  @override
  Future<void> cancel(int id) => _plugin.cancel(id);
}
