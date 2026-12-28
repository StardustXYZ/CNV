import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'app_icon.dart';
import 'storage.dart';

/// Dark or light: as the phone is set, or always the same.
enum Look {
  phone('automatico'),
  light('chiaro'),
  dark('scuro');

  const Look(this.saved);

  final String saved; // on the device
}

/// The theme the user picked in Profilo, kept on the device (one per phone or browser).
class ThemeChoice extends ChangeNotifier {
  ThemeChoice({TextStorage? storage, Brightness Function()? phone})
    : _storage = storage ?? deviceStorage(),
      _phone = phone ?? (() => WidgetsBinding.instance.platformDispatcher.platformBrightness);

  static const _name = 'tema.txt';
  static const _lookName = 'aspetto.txt';
  final Brightness Function() _phone; // how the phone is set now
  final TextStorage _storage;

  CnvPalette get palette => CnvColors.palette;
  Look get look => _look;
  Look _look = Look.phone;

  /// The eight themes, light or dark as the app is now.
  List<CnvPalette> get all => _light ? cnvLightPalettes : cnvPalettes;

  bool get _light => switch (_look) {
    Look.phone => _phone() == Brightness.light,
    Look.light => true,
    Look.dark => false,
  };

  /// The saved theme, before the app is drawn: no flash of the default one.
  Future<void> load() async {
    try {
      final id = (await _storage.read(_name))?.trim();
      final look = (await _storage.read(_lookName))?.trim();
      _look = Look.values.firstWhere((l) => l.saved == look, orElse: () => Look.phone);
      _use(id);
      await setAppIcon(palette.id); // again at every start, in case the last change did not get there
    } catch (err) {
      debugPrint('Tema non letto: $err');
    }
  }

  Future<void> choose(String id) async {
    if (id == palette.id) return;
    _use(id);
    notifyListeners();
    await setAppIcon(palette.id);
    try {
      await _storage.write(_name, palette.id);
    } catch (err) {
      debugPrint('Tema non salvato: $err');
    }
  }

  Future<void> chooseLook(Look look) async {
    if (look == _look) return;
    _look = look;
    _use(palette.id);
    notifyListeners();
    try {
      await _storage.write(_lookName, look.saved);
    } catch (err) {
      debugPrint('Aspetto non salvato: $err');
    }
  }

  /// The phone went from light to dark, or back, with the app open.
  void phoneChanged() {
    if (_look != Look.phone || _light == CnvColors.light) return;
    _use(palette.id);
    notifyListeners();
  }

  void _use(String? id) => CnvColors.palette = all.firstWhere((p) => p.id == id, orElse: () => all.first);
}

/// Gives the pages the theme choice (Profilo changes it).
class ThemeScope extends InheritedNotifier<ThemeChoice> {
  const ThemeScope({super.key, required ThemeChoice store, required super.child}) : super(notifier: store);

  static ThemeChoice of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ThemeScope>()!.notifier!;
}
