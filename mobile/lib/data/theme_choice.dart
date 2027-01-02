import 'package:flutter/widgets.dart';

import '../theme.dart';
import 'app_icon.dart';
import 'storage.dart';

/// The theme the user picked in the settings, kept on the device (one per phone or browser).
class ThemeChoice extends ChangeNotifier {
  ThemeChoice({TextStorage? storage}) : _storage = storage ?? deviceStorage();

  static const _name = 'tema.txt';
  final TextStorage _storage;

  CnvPalette get palette => CnvColors.palette;

  /// The saved theme, before the app is drawn: no flash of the default one.
  Future<void> load() async {
    try {
      final id = (await _storage.read(_name))?.trim();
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

  void _use(String? id) =>
      CnvColors.palette = cnvPalettes.firstWhere((p) => p.id == id, orElse: () => cnvPalettes.first);
}

/// Gives the pages the theme choice (the settings change it).
class ThemeScope extends InheritedNotifier<ThemeChoice> {
  const ThemeScope({super.key, required ThemeChoice store, required super.child}) : super(notifier: store);

  static ThemeChoice of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ThemeScope>()!.notifier!;
}
