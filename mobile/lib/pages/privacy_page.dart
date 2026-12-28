import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/device_words.dart';
import '../theme.dart';
import '../widgets/bottom_padding.dart';
import '../widgets/wide.dart';
import '../l10n/tr.dart';

/// "Privacy": what CNV keeps, where, who sees it, and how to delete it. In plain words.
class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  static const privacyPage = 'stardustxyz.github.io/CNV/privacy.html';
  static const deletePage = 'stardustxyz.github.io/CNV/elimina-account.html';

  static List<(String, String)> get _sections => [
    (
      tr.noAccount,
      tr.privacyNoAccount(onThisDevice)
    ),
    (
      tr.privacyPositionTitle,
      tr.privacyPosition(onThisDevice)
    ),
    (
      tr.privacyAccountTitle,
      tr.privacyAccount(onThisDevice, onThisDevice)
    ),
    (
      tr.privacyWhoTitle,
      tr.privacyWho
    ),
    (
      tr.notifications,
      tr.privacyNotifications
    ),
    (
      tr.privacyNotTitle,
      tr.privacyNot
    ),
    (
      tr.privacyDeleteTitle,
      tr.privacyDelete(deletePage, onThisDevice, kIsWeb ? tr.clearOrUninstall : tr.youUninstall, kIsWeb ? tr.clearSite : tr.uninstall, privacyPage)
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final side = sideMargin(context, 720);
    return Title(
      title: tr.privacyTitle,
      color: CnvColors.background,
      child: Scaffold(
        appBar: AppBar(),
        body: ListView(
          padding: EdgeInsets.fromLTRB(side, 8, side, BottomPadding.of(context, minimum: 28)),
          children: [
            Text(tr.privacyUpper, semanticsLabel: tr.privacy, style: CnvText.pageTitle),
            const SizedBox(height: 6),
            Text(tr.privacyIntro, style: CnvText.body.copyWith(color: CnvColors.textMuted)),
            for (final (title, text) in _sections) ...[
              SectionTitle(title, margin: const EdgeInsets.only(top: 22, bottom: 8)),
              Text(text, style: CnvText.body),
            ],
          ],
        ),
      ),
    );
  }
}
