import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/updates.dart';
import '../theme.dart';
import '../widgets/page_parts.dart';
import '../widgets/letterboxd_widgets.dart' show say;
import 'privacy_page.dart';

/// Gives the pages the update check (null in the tests).
class UpdateScope extends InheritedNotifier<UpdateStore> {
  const UpdateScope({super.key, required UpdateStore? store, required super.child}) : super(notifier: store);

  static UpdateStore? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<UpdateScope>()?.notifier;
}

/// Opens the APK in the browser, which downloads it; then the user opens the file to install.
Future<void> downloadUpdate(BuildContext context, AppRelease release) async {
  final opened = await launchUrl(Uri.parse(release.apkUrl), mode: LaunchMode.externalApplication);
  if (!context.mounted) return;
  say(
    context,
    opened
        ? 'Quando il download finisce, apri il file e tocca Aggiorna. Se Android lo chiede, permetti '
            'l’installazione dal browser. I tuoi voti restano.'
        : 'Non riesco ad aprire il browser. Scarica la versione da $releasesPage',
  );
}

/// The notice at the top of the app when a newer version is out.
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final store = UpdateScope.of(context);
    if (store == null || !store.showNotice) return const SizedBox();
    final release = store.available!;
    return Material(
      color: CnvColors.accent.withValues(alpha: 0.16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 6, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.system_update, color: CnvColors.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('È uscita la versione ${release.version} di CNV',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: store.dismiss, child: const Text('Non ora')),
                FilledButton(onPressed: () => downloadUpdate(context, release), child: const Text('Scarica')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// At the bottom of the Profilo page: the version, the check for a new one, and the privacy note.
class AppInfoBox extends StatelessWidget {
  const AppInfoBox({super.key});

  @override
  Widget build(BuildContext context) {
    final store = UpdateScope.of(context);
    final release = store?.available;
    final rows = <Widget>[];
    if (store != null) {
      rows.add(
        release != null
            ? ProfileRow(
                icon: Icons.download,
                title: 'Scarica la versione ${release.version}',
                subtitle: 'Hai la versione ${store.versionLabel}',
                onTap: () => downloadUpdate(context, release),
              )
            : ProfileRow(
                icon: Icons.refresh,
                title: store.checking ? 'Controllo…' : 'Controlla se c’è una versione nuova',
                subtitle: store.checkedAt != null
                    ? 'Versione ${store.versionLabel}, l’ultima uscita'
                    : 'Versione ${store.versionLabel}',
                onTap: store.checking ? null : store.check,
              ),
      );
    }
    rows.add(
      ProfileRow(
        icon: Icons.shield_outlined,
        title: 'Privacy: quali dati usa CNV',
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacyPage())),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('App', margin: EdgeInsets.only(top: 6, bottom: 16)),
        ProfileCard(padding: const EdgeInsets.symmetric(vertical: 6), gap: 0, children: rows),
        if (store?.problem case final p?) ...[const SizedBox(height: 8), StatusNote(p, tone: NoteTone.warn)],
      ],
    );
  }
}
