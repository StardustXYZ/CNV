import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/storage.dart';
import 'package:cnv/data/theme_choice.dart';
import 'package:cnv/theme.dart';

void main() {
  tearDown(() => CnvColors.palette = cnvPalettes.first);

  test('the theme picked is saved and found again at the next start', () async {
    final storage = MemoryStorage();
    await ThemeChoice(storage: storage).choose('neon');
    CnvColors.palette = cnvPalettes.first;
    await ThemeChoice(storage: storage).load();
    expect(CnvColors.palette.id, 'neon');
  });

  test('nothing saved, or a theme that no longer exists: the first one', () async {
    final storage = MemoryStorage();
    await ThemeChoice(storage: storage).load();
    expect(CnvColors.palette.id, cnvPalettes.first.id);
    storage.texts['tema.txt'] = 'arcobaleno';
    await ThemeChoice(storage: storage).load();
    expect(CnvColors.palette.id, cnvPalettes.first.id);
  });

  test('every theme has its own name and different colours for V, ? and ✓', () {
    expect({for (final p in cnvPalettes) p.id}.length, cnvPalettes.length);
    for (final p in cnvPalettes) {
      expect({p.accent, p.yellow, p.green}.length, 3, reason: p.id);
    }
  });
}
