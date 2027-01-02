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
import '../l10n/tr.dart';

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
        ? tr.downloadHow
        : tr.cantOpenBrowser(releasesPage),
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
                  child: Text(tr.newVersion(release.version),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: store.dismiss, child: Text(tr.notNow)),
                FilledButton(onPressed: () => downloadUpdate(context, release), child: Text(tr.download)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "Informazioni" in the settings: the new version if there is one, the privacy note, and CNV itself.
class AppInfoRows extends StatelessWidget {
  const AppInfoRows({super.key});

  @override
  Widget build(BuildContext context) {
    final store = UpdateScope.of(context);
    final release = store?.available;
    return RowGroup(
      title: tr.information,
      rows: [
        if (release != null)
          ProfileRow(
            icon: Icons.download,
            title: tr.downloadVersion(release.version),
            onTap: () => downloadUpdate(context, release),
          ),
        ProfileRow(
          icon: Icons.shield_outlined,
          title: tr.privacy,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacyPage())),
        ),
        ProfileRow(
          icon: Icons.info_outline,
          title: store == null ? 'CNV' : 'CNV ${store.versionLabel}',
          subtitle: tr.infoSubtitle,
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
        Text(
          tr.independent,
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
        Text(
          tr.tmdbCredit,
          style: CnvText.body,
        ),
        if (store != null) ...[
          Text(
            store.checkedAt != null && store.available == null
                ? tr.versionLatest(store.versionLabel)
                : tr.version(store.versionLabel),
            style: CnvText.secondary,
          ),
          OutlinedButton.icon(
            onPressed: store.checking ? null : store.check,
            icon: const Icon(Icons.refresh, size: 20),
            label: Text(store.checking ? tr.checking : tr.checkUpdate),
          ),
          if (store.problem case final p?) StatusNote(p, tone: NoteTone.warn),
        ],
        OutlinedButton(
          onPressed: () => showLicensePage(context: context, applicationName: 'CNV'),
          child: Text(tr.licences),
        ),
        if (user != null)
          Row(
            children: [
              Expanded(
                child: Text(tr.userCode(user.uid), overflow: TextOverflow.ellipsis, style: CnvText.secondary),
              ),
              IconButton(
                tooltip: tr.copyUserCode,
                icon: const Icon(Icons.copy, size: 20),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: user.uid));
                  if (context.mounted) say(context, tr.userCodeCopied);
                },
              ),
            ],
          ),
      ],
    );
  }
}
