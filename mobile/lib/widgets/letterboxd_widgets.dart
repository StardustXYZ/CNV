import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/personal.dart';
import '../data/schedule.dart';
import '../theme.dart';
import 'page_parts.dart';
import 'save_file_io.dart' if (dart.library.js_interop) 'save_file_web.dart';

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
    if (context.mounted) say(context, 'Non riesco a preparare il file: $err');
  }
}

void say(BuildContext context, String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// "Hai importato il file?" on Letterboxd.
Future<bool> confirmImported(BuildContext context) => askConfirm(
      context,
      title: 'Hai importato il file?',
      text: 'I film segnati come importati non finiscono nel prossimo file per Letterboxd.',
      cancel: 'Non ancora',
      confirm: 'Sì, importati',
    );

/// How many films to bring to Letterboxd, and the three steps to do it.
class ExportSteps extends StatelessWidget {
  const ExportSteps({
    super.key,
    required this.count,
    this.label = 'film da esportare',
    required this.note,
    required this.downloadLabel,
    required this.importNote,
    this.doneTitle = 'Segnali come esportati',
    required this.onDownload,
    required this.onImported,
  });

  final int count;
  final String label;
  final String note; // which films they are
  final String downloadLabel;
  final String importNote; // where to import the file
  final String doneTitle; // the last step
  final VoidCallback onDownload;
  final VoidCallback onImported;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: CnvColors.surface,
        borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('$count', style: CnvText.pageTitle.copyWith(color: CnvColors.accent)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: CnvText.body.copyWith(fontWeight: FontWeight.w600)),
                    Text(note, style: CnvText.secondary),
                  ],
                ),
              ),
            ],
          ),
          Divider(height: 33, thickness: 1, color: CnvColors.border),
          _Step(
            number: 1,
            title: 'Scarica il file CSV',
            button: FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: onDownload,
              icon: const Icon(Icons.download, size: 19),
              label: Text(downloadLabel),
            ),
          ),
          _Step(number: 2, title: 'Importalo su Letterboxd', note: importNote),
          _Step(
            number: 3,
            last: true,
            title: doneTitle,
            note: 'Così non finiscono nel prossimo file.',
            button: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                foregroundColor: CnvColors.text,
                side: BorderSide(color: CnvColors.border),
              ),
              onPressed: onImported,
              icon: const Icon(Icons.check, size: 19),
              label: const Text('Li ho importati'),
            ),
          ),
        ],
      ),
    );
  }
}

/// A numbered step, with a line down to the next one.
class _Step extends StatelessWidget {
  const _Step({required this.number, required this.title, this.note, this.button, this.last = false});

  final int number;
  final String title;
  final String? note;
  final Widget? button;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: CnvColors.accent, width: 2),
                ),
                child: Text(
                  '$number',
                  textScaler: TextScaler.noScaling, // it stays in its circle
                  style: TextStyle(fontSize: 13, height: 1, fontWeight: FontWeight.w700, color: CnvColors.accent),
                ),
              ),
              if (!last)
                Expanded(
                  child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 4), color: CnvColors.border),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 3, bottom: last ? 0 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title, style: CnvText.body.copyWith(fontWeight: FontWeight.w600)),
                  if (note case final n?) Text(n, style: CnvText.secondary),
                  if (button case final b?) Padding(padding: const EdgeInsets.only(top: 8), child: b),
                ],
              ),
            ),
          ),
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
        '${films.length} film senza abbinamento TMDB non ${films.length == 1 ? 'è' : 'sono'} nel file: '
        '${films.map((f) => f.title).join(', ')}. ${films.length == 1 ? 'Sistemalo' : 'Sistemali'} dalla versione di CNV sul PC.',
        style: const TextStyle(fontSize: 13, height: 1.35),
      ),
    );
  }
}
