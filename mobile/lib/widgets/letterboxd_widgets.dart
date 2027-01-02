import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/personal.dart';
import '../data/schedule.dart';
import '../theme.dart';
import 'film_widgets.dart' show openLink;
import 'page_parts.dart';
import 'save_file_io.dart' if (dart.library.js_interop) 'save_file_web.dart';
import '../l10n/tr.dart';

/// Gives the file: on the phone the share menu (Drive, email, Files…), where it can be
/// saved; in the browser a download. The tests replace it.
Future<void> Function(BuildContext context, String name, String content, String mime) shareTextFile = _shareTextFile;

/// The copy of the votes, to save where the user likes ("Copia dei voti" restores it).
Future<void> saveVotesCopy(BuildContext context, PersonalStore personal, DateTime now) => shareTextFile(
    context, 'cnv-voti-${isoDate(now)}.json', personal.exportJson(savedAt: now.toUtc().toIso8601String()), 'application/json');

Future<void> _shareTextFile(BuildContext context, String name, String content, String mime) async {
  try {
    await saveTextFile(name, content, mime);
  } catch (err) {
    if (context.mounted) say(context, tr.fileFailed(err));
  }
}

void say(BuildContext context, String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// "Hai importato il file?" on Letterboxd.
Future<bool> confirmImported(BuildContext context) => askConfirm(
      context,
      title: tr.importedAsk,
      text: tr.importedText,
      cancel: tr.notYet,
      confirm: tr.yesImported,
    );

/// The title of a list of films and, when some go to Letterboxd, the way down to the export.
class ListHeader extends StatelessWidget {
  const ListHeader({super.key, required this.title, required this.toExport, required this.onExport});

  final String title;
  final int toExport;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Semantics(header: true, child: SectionTitle(title, margin: EdgeInsets.zero)),
        if (toExport > 0)
          TextButton.icon(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600),
            ),
            onPressed: onExport,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.arrow_downward, size: 16),
            label: Text(tr.nToExport(toExport)),
          ),
      ],
    );
  }
}

/// The export to Letterboxd, small and under the films: the file, the site where to import it, and
/// "Importati" when it is done.
class ExportBox extends StatelessWidget {
  const ExportBox({
    super.key,
    required this.title,
    required this.how,
    required this.site,
    required this.onDownload,
    required this.onImported,
  });

  final String title; // how many films, and for what
  final String how; // where to import the file
  final String site;
  final VoidCallback onDownload;
  final VoidCallback onImported;

  @override
  Widget build(BuildContext context) {
    final look = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 4)),
      textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600)),
    );
    final plain = look.copyWith(
      foregroundColor: WidgetStatePropertyAll(CnvColors.text),
      side: WidgetStatePropertyAll(BorderSide(color: CnvColors.border)),
    );
    // A long word gets a little smaller instead of being cut
    Widget words(IconData icon, String text) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 16), const SizedBox(width: 5), Text(text)]),
    );
    final buttons = [
      FilledButton(style: look, onPressed: onDownload, child: words(Icons.download, tr.csvFile)),
      OutlinedButton(style: plain, onPressed: () => openLink(context, site), child: words(Icons.open_in_new, 'Letterboxd')),
      OutlinedButton(style: plain, onPressed: onImported, child: words(Icons.check, tr.imported)),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        border: Border.all(color: CnvColors.border),
        borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: CnvText.body.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (i, b) in buttons.indexed) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: b)],
            ],
          ),
          const SizedBox(height: 10),
          Text(how, style: CnvText.small),
        ],
      ),
    );
  }
}

/// Films that cannot go in the file because TMDB does not know them.
class MissingTmdbNotice extends StatelessWidget {
  const MissingTmdbNotice({super.key, required this.films});

  final List<Film> films;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CnvColors.yellow.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: CnvColors.yellow.withValues(alpha: 0.6)),
      ),
      child: Text(
        tr.noTmdbMatch(films.length, films.map((f) => f.title).join(', ')),
        style: const TextStyle(fontSize: 13, height: 1.35),
      ),
    );
  }
}
