import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/storage.dart';
import 'package:cnv/data/theme_choice.dart';
import 'package:cnv/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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

  test('light or dark: as the phone, until one is picked', () async {
    var phone = Brightness.light;
    final storage = MemoryStorage();
    final choice = ThemeChoice(storage: storage, phone: () => phone);
    await choice.load();
    expect((choice.look, CnvColors.light), (Look.phone, true));
    await choice.choose('notte');
    expect((CnvColors.palette.id, CnvColors.light), ('notte', true));

    var told = 0;
    choice.addListener(() => told++);
    phone = Brightness.dark;
    choice.phoneChanged();
    choice.phoneChanged(); // nothing new
    expect((CnvColors.palette.id, CnvColors.light, told), ('notte', false, 1));

    await choice.chooseLook(Look.light);
    expect((CnvColors.palette.id, CnvColors.light), ('notte', true));
    choice.phoneChanged(); // the phone no longer counts
    expect(CnvColors.light, isTrue);

    final again = ThemeChoice(storage: storage, phone: () => phone);
    CnvColors.palette = cnvPalettes.first;
    await again.load();
    expect((again.look, CnvColors.palette.id, CnvColors.light), (Look.light, 'notte', true));
  });

  test('every theme has its own name and different colours for V, ? and ✓', () {
    expect({for (final p in cnvPalettes) p.id}.length, cnvPalettes.length);
    for (final p in [...cnvPalettes, ...cnvLightPalettes]) {
      expect({p.accent, p.yellow, p.green}.length, 3, reason: p.id);
    }
  });

  test('Android is told the theme, when it is picked and at every start', () async {
    const channel = MethodChannel('cnv/icona');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final asked = <Object?>[];
    messenger.setMockMethodCallHandler(channel, (call) async => asked.add(call.arguments));
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(channel, null);
    });
    final storage = MemoryStorage();
    await ThemeChoice(storage: storage).choose('ghiaccio');
    await ThemeChoice(storage: storage).load();
    expect(asked, ['ghiaccio', 'ghiaccio']);
  });

  test('every theme has its icon: launcher entry, Kotlin map, pictures', () {
    const main = 'android/app/src/main';
    final manifest = File('$main/AndroidManifest.xml').readAsStringSync();
    final kotlin = File('$main/kotlin/it/stardustxyz/cnv/CnvActivity.kt').readAsStringSync();
    for (final p in cnvPalettes) {
      final entry = RegExp('"${p.id}" to "(\\w+)"').firstMatch(kotlin)?.group(1);
      expect(entry, isNotNull, reason: p.id);
      expect(manifest, contains('android:name=".$entry"'));
      final icon = p.id == 'sipario' ? 'ic_launcher' : 'ic_launcher_${p.id}';
      expect(manifest, contains('"@mipmap/$icon"'));
      expect(File('$main/res/mipmap-anydpi-v26/$icon.xml').existsSync(), isTrue, reason: icon);
      expect(File('web/icons/favicon-${p.id}.png').existsSync(), isTrue, reason: p.id);
    }
    // One entry on at the start: two icons, or none, otherwise
    expect('android:enabled="true"'.allMatches(manifest).length, 1);
  });
}
