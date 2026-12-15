import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/personal.dart';
import '../data/repository.dart';
import '../data/schedule.dart';
import '../theme.dart';
import '../widgets/cinema_shapes.dart';
import '../widgets/letterboxd_widgets.dart';
import '../widgets/page_parts.dart';
import '../widgets/vote_buttons.dart';
import '../widgets/wide.dart';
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
    final votesPart = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('I tuoi voti', margin: EdgeInsets.only(top: 6, bottom: 16)),
        Text(
          personal.linked
              ? 'Li vedi solo tu: sono $onThisDevice e nel tuo account.'
              : 'Li vedi solo tu e restano $onThisDevice.',
          style: CnvText.secondary,
        ),
        const SizedBox(height: 16),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final v in votes) ...[
                if (v != votes.first) const SizedBox(width: 8),
                Expanded(child: _CountTicket(vote: v, count: counts[v]!)),
              ],
            ],
          ),
        ),
        const NotificationsBox(),
      ],
    );
    final copyPart = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Copia dei voti', margin: EdgeInsets.only(top: 6, bottom: 16)),
        CnvCard(
          children: [
            const Text(
              kIsWeb
                  ? 'Salvala ogni tanto: se cambi browser o PC, o cancelli i dati del sito, la ripristini da qui. '
                        'Va bene anche la copia fatta con l’app sul telefono o con la vecchia versione web.'
                  : 'Salvala ogni tanto (su Drive, per email…): se cambi telefono o reinstalli l’app la ripristini da qui. '
                        'Va bene anche la copia fatta con la versione web.',
              style: CnvText.body,
            ),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _saveCopy(context, personal),
                    icon: const Icon(Icons.save_outlined, size: 19),
                    label: const Text('Salva'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _restoreCopy(context, personal),
                    icon: const Icon(Icons.history, size: 19),
                    label: const Text('Ripristina'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );

    // On a PC: who you are, the votes and the copy on the left, the app and the account on the right
    if (isWide(context)) {
      return RefreshIndicator(
        onRefresh: store.refresh,
        child: WideColumns(
          controller: scroll,
          sideWidth: null,
          side: [const AccountHeader(), votesPart, copyPart],
          main: const [AppInfoBox(), AccountActions()],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: store.refresh,
      // A short page: all of it is built at once (a ListView would leave the bottom unbuilt)
      child: SingleChildScrollView(
        controller: scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(CnvSizes.pageMargin, 8, CnvSizes.pageMargin, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AccountHeader(),
            const SizedBox(height: 16),
            votesPart,
            const SizedBox(height: 16),
            copyPart,
            const SizedBox(height: 22),
            const AppInfoBox(),
            const AccountActions(),
          ],
        ),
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
    final ok = await askConfirm(
      context,
      title: 'Ripristinare la copia?',
      text: 'La copia ha $count ${count == 1 ? 'voto' : 'voti'} e prende il posto dei '
          '${personal.votesById.length} che hai ora $onThisDevice.',
      confirm: 'Ripristina',
    );
    if (!ok) return;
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

/// How many films have a vote, on a ticket with the notches on the sides, in the colour of the vote.
class _CountTicket extends StatelessWidget {
  const _CountTicket({required this.vote, required this.count});

  final String vote;
  final int count;

  @override
  Widget build(BuildContext context) {
    final color = switch (vote) {
      'V' => CnvColors.accent,
      '?' => CnvColors.yellow,
      _ => CnvColors.green,
    };
    return Semantics(
      label: '$count ${voteTitles[vote]}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        decoration: ShapeDecoration(color: color.withValues(alpha: 0.16), shape: const TicketBorder()),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$count', style: CnvText.number.copyWith(fontSize: 32, color: color)),
            const SizedBox(height: 2),
            Row(
              children: [
                Icon(voteIcons[vote], size: 14, color: CnvColors.text),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    voteTitles[vote]!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CnvText.small.copyWith(color: CnvColors.text),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
