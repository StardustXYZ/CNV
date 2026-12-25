import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'places.dart';

/// Why there is no position.
enum PositionProblem {
  denied, // said no: it can be asked again
  blocked, // said no for good: only the settings can change it
  off, // the position of the phone is turned off
  unavailable, // allowed, but it did not arrive
}

/// The position of the phone, behind an interface for the tests. The permission is asked only
/// after a touch; the position is approximate and it is never saved nor sent.
abstract class PositionSource {
  /// Throws a [PositionProblem].
  Future<Place> find();

  /// The position when the permission was already given: it asks nothing. Null in every other
  /// case.
  Future<Place?> known();

  /// Opens the settings where [problem] can be solved; false when they do not open.
  Future<bool> openSettings(PositionProblem problem);
}

/// The one of this device; the tests put their own.
PositionSource devicePosition = const DevicePosition();

class DevicePosition implements PositionSource {
  const DevicePosition();

  static const _wait = Duration(seconds: 15);

  /// Android may close the question without telling the app: after this the button is back.
  static const _question = Duration(seconds: 90);

  /// In a browser geolocator_web 4.1.4 turns [_wait] into hours (microseconds given as
  /// milliseconds). This one is longer because it runs also while the browser asks.
  static const _browserWait = Duration(seconds: 60);

  @override
  Future<Place> find() async {
    try {
      if (!kIsWeb) {
        if (!await Geolocator.isLocationServiceEnabled()) throw PositionProblem.off;
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission()
              .timeout(_question, onTimeout: () => LocationPermission.denied);
        }
        if (permission == LocationPermission.deniedForever) throw PositionProblem.blocked;
        if (permission == LocationPermission.denied) throw PositionProblem.denied;
      }
      // A browser asks by itself, here
      final answer = Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: _wait),
      );
      return _place(await (kIsWeb ? answer.timeout(_browserWait) : answer));
    } on PositionProblem {
      rethrow;
    } on LocationServiceDisabledException {
      throw PositionProblem.off;
    } on PermissionDeniedException {
      throw kIsWeb ? PositionProblem.blocked : PositionProblem.denied;
    } catch (err) {
      debugPrint('Posizione non arrivata: ${err.runtimeType}');
      final last = kIsWeb ? null : await _last();
      return last ?? (throw PositionProblem.unavailable);
    }
  }

  @override
  Future<Place?> known() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.whileInUse && permission != LocationPermission.always) return null;
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      // A recent one comes at once: the list is sorted before it is read
      final last = kIsWeb ? null : await _last();
      if (last != null) return last;
      return _place(await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: _wait),
      ).timeout(_browserWait));
    } catch (err) {
      debugPrint('Posizione non arrivata: ${err.runtimeType}');
      return null; // the button is still there
    }
  }

  /// Indoors a new one may not arrive: to sort the cinemas a recent one is enough. An older
  /// one may be of another town.
  static Future<Place?> _last() async {
    try {
      final last = await Geolocator.getLastKnownPosition().timeout(const Duration(seconds: 5));
      final recent = last != null && DateTime.now().difference(last.timestamp) < const Duration(hours: 1);
      return recent ? _place(last) : null;
    } catch (_) {
      return null;
    }
  }

  static Place _place(Position p) => approximate((lat: p.latitude, lon: p.longitude));

  @override
  Future<bool> openSettings(PositionProblem problem) async {
    try {
      return problem == PositionProblem.off ? await Geolocator.openLocationSettings() : await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }
}
