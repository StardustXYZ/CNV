import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/updates.dart';
import '../theme.dart';
import '../widgets/page_parts.dart';
import '../widgets/letterboxd_widgets.dart' show say;
import '../widgets/spring_sheet.dart';
import 'account_page.dart' show AccountScope;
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
                Icon(Icons.system_update, color: CnvColors.accent),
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

/// "Informazioni" in Profilo: the new version if there is one, the privacy note, and CNV itself.
class AppInfoRows extends StatelessWidget {
  const AppInfoRows({super.key});

  @override
  Widget build(BuildContext context) {
    final store = UpdateScope.of(context);
    final release = store?.available;
    return RowGroup(
      title: 'Informazioni',
      rows: [
        if (release != null)
          ProfileRow(
            icon: Icons.download,
            title: 'Scarica la versione ${release.version}',
            onTap: () => downloadUpdate(context, release),
          ),
        ProfileRow(
          icon: Icons.shield_outlined,
          title: 'Privacy',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacyPage())),
        ),
        ProfileRow(
          icon: Icons.info_outline,
          title: store == null ? 'CNV' : 'CNV ${store.versionLabel}',
          subtitle: 'TMDB, siti dei cinema, licenze',
          onTap: () => showSpringBottomSheet<void>(context: context, builder: (_) => const _AboutSheet()),
        ),
      ],
    );
  }
}

/// Where the data comes from, the check for a new version, the licences and the user code.
class _AboutSheet extends StatelessWidget {
  const _AboutSheet();

  @override
  Widget build(BuildContext context) {
    final store = UpdateScope.of(context);
    final user = AccountScope.of(context).user;
    return SheetBody(
      title: 'CNV',
      children: [
        const Text(
          'CNV è un’app indipendente: i cinema non la gestiscono e non l’hanno approvata. '
          'Gli orari vengono dai loro siti: prima di uscire controllali lì.',
          style: CnvText.body,
        ),
        // TMDB's own logo, not changed, and the sentence its API terms ask for (paragraph 3), in its own words
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Image.asset('assets/images/tmdb.png', width: 200, semanticLabel: 'The Movie Database (TMDB)'),
          ),
        ),
        const Text(
          'Locandine, trame e cast vengono da TMDB. This application uses TMDB and the TMDB APIs but is not '
          'endorsed, certified, or otherwise approved by TMDB.',
          style: CnvText.body,
        ),
        if (store != null) ...[
          Text(
            store.checkedAt != null && store.available == null
                ? 'Versione ${store.versionLabel}, l’ultima uscita'
                : 'Versione ${store.versionLabel}',
            style: CnvText.secondary,
          ),
          OutlinedButton.icon(
            onPressed: store.checking ? null : store.check,
            icon: const Icon(Icons.refresh, size: 20),
            label: Text(store.checking ? 'Controllo…' : 'Controlla se c’è una versione nuova'),
          ),
          if (store.problem case final p?) StatusNote(p, tone: NoteTone.warn),
        ],
        OutlinedButton(
          onPressed: () => showLicensePage(context: context, applicationName: 'CNV'),
          child: const Text('Licenze'),
        ),
        if (user != null)
          Row(
            children: [
              Expanded(
                child: Text('Codice utente: ${user.uid}', overflow: TextOverflow.ellipsis, style: CnvText.secondary),
              ),
              IconButton(
                tooltip: 'Copia il codice utente',
                icon: const Icon(Icons.copy, size: 20),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: user.uid));
                  if (context.mounted) say(context, 'Codice utente copiato.');
                },
              ),
            ],
          ),
      ],
    );
  }
}
