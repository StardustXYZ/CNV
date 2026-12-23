import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('cnv/icona');

/// Android swaps the icon when the app goes to the background (MainActivity.kt). An iPhone
/// keeps its icon for now.
Future<void> setAppIcon(String theme) async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await _channel.invokeMethod<void>('usa', theme);
  } catch (err) {
    debugPrint('Icona non cambiata: $err'); // also in the tests, where there is no Android
  }
}
