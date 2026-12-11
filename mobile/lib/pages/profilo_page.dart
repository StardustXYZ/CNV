import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/personal.dart';
import '../data/repository.dart';
import '../data/schedule.dart';
import '../theme.dart';
import '../widgets/letterboxd_widgets.dart';
import '../widgets/vote_buttons.dart';
import 'account_page.dart';
import 'update_widgets.dart';
import '../data/device_words.dart';

/// "Profilo": who is signed in, how many films have each vote, the notifications, the copy of
/// the votes (save and restore, also the one made by the web version), the app and the account.
class ProfiloPage extends StatelessWidget {
  const ProfiloPage({super.key, required this.store, this.scroll});

  final DataStore store;
  final ScrollController? scroll; // to go back to the top (tap on the open tab)

  @override
  Widget build(BuildContext context) {
    final personal = PersonalScope.of(context);
    final counts = {for (final v in votes) v: personal.votesById.values.where((x) => x == v).length};
    return RefreshIndicator(
      onRefresh: store.refresh,
      child: ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          const AccountHeader(),
          const SectionTitle('I tuoi voti'),
          const SizedBox(height: 4),
          Text(personal.linked ? 'Li vedi solo tu: sono $onThisDevice e nel tuo account.' : 'Li vedi solo tu e restano $onThisDevice.',
              style: TextStyle(fontSize: 13, color: CnvColors.textMuted)),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final v in votes) ...[
                if (v != votes.first) const SizedBox(width: 8),
                Expanded(child: _CountBox(icon: voteIcons[v]!, title: voteTitles[v]!, count: counts[v]!)),
              ],
            ],
          ),
          const NotificationsBox(),
          const SizedBox(height: 22),
          const SectionTitle('Copia dei voti'),
          const SizedBox(height: 4),
          const Text(
              kIsWeb
                  ? 'Salvala ogni tanto: se cambi browser o PC, o cancelli i dati del sito, la ripristini da qui. '
                      'Va bene anche la copia fatta con l’app sul telefono o con la vecchia versione web.'
                  : 'Salvala ogni tanto (su Drive, per email…): se cambi telefono o reinstalli l’app la ripristini da qui. '
                      'Va bene anche la copia fatta con la versione web.',
              style: TextStyle(fontSize: 13, color: CnvColors.textMuted, height: 1.35)),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => _saveCopy(context, personal),
            icon: const Icon(Icons.save_alt),
            label: const Text('Salva una copia dei voti'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _restoreCopy(context, personal),
            icon: const Icon(Icons.restore),
            label: const Text('Ripristina da una copia'),
          ),
          const AppInfoBox(),
          const AccountActions(),
        ],
      ),
    );
  }

  Future<void> _saveCopy(BuildContext context, PersonalStore personal) async {
    final now = store.now;
    await shareTextFile(context, 'cnv-voti-${isoDate(now)}.json',
        personal.exportJson(savedAt: now.toUtc().toIso8601String()), 'application/json');
  }

  Future<void> _restoreCopy(BuildContext context, PersonalStore personal) async {
    final FilePickerResult? picked;
    try {
      picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json'], withData: true);
    } catch (err) {
      if (context.mounted) say(context, 'Non riesco ad aprire i file: $err');
      return;
    }
    final bytes = picked?.files.single.bytes;
    if (bytes == null || !context.mounted) return;
    final text = utf8.decode(bytes, allowMalformed: true);
    final count = PersonalStore.votesIn(text);
    if (count < 0) {
      say(context, 'Il file non è una copia dei voti.');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Ripristinare la copia?'),
        content: Text('La copia ha $count ${count == 1 ? 'voto' : 'voti'} e sostituisce i '
            '${personal.votesById.length} che hai ora $onThisDevice.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.of(dialog).pop(true), child: const Text('Ripristina')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final restored = await personal.importJson(text);
      final merged = store.data?.merged;
      if (merged != null && merged.isNotEmpty) await personal.applyMerges(merged);
      if (context.mounted) say(context, 'Ripristinati $restored ${restored == 1 ? 'voto' : 'voti'}.');
    } on FormatException catch (err) {
      if (context.mounted) say(context, err.message);
    }
  }
}

class _CountBox extends StatelessWidget {
  const _CountBox({required this.icon, required this.title, required this.count});

  final IconData icon;
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: BoxDecoration(
        color: CnvColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: CnvColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, size: 20, color: CnvColors.textMuted),
          const SizedBox(height: 4),
          Text('$count', style: CnvText.number),
          Text(title,
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: CnvColors.textMuted)),
        ],
      ),
    );
  }
}
