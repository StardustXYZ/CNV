import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/personal.dart';
import '../data/repository.dart';
import '../data/theme_choice.dart';
import '../data/schedule.dart';
import '../theme.dart';
import '../widgets/cinema_shapes.dart';
import '../widgets/letterboxd_widgets.dart';
import '../widgets/page_parts.dart';
import '../widgets/vote_buttons.dart';
import '../widgets/wide.dart';
import 'account_page.dart';
import 'my_cinemas_box.dart';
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
          side: [const AccountHeader(), votesPart, MyCinemasBox(store: store), copyPart],
          main: const [ThemePicker(), AppInfoBox(), AccountActions()],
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
            MyCinemasBox(store: store),
            const SizedBox(height: 16),
            copyPart,
            const SizedBox(height: 22),
            const ThemePicker(),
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
      if (personal.saveFailed) {
        if (context.mounted) say(context, 'Copia letta ma non salvata $onThisDevice: libera un po’ di spazio e ripristinala di nuovo.');
        return;
      }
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

/// "Colori": the themes to pick from, each drawn with its own colours. Only on this device.
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final choice = ThemeScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Colori', margin: EdgeInsets.only(top: 6, bottom: 16)),
        Text('Scegli i colori dell’app. Valgono solo $onThisDevice.', style: CnvText.secondary),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, box) {
            const space = 8.0;
            // Four in a row when there is room, otherwise two
            final perRow = box.maxWidth >= 4 * 84 + 3 * space ? 4 : 2;
            final width = (box.maxWidth - (perRow - 1) * space) / perRow;
            return Wrap(
              spacing: space,
              runSpacing: space,
              children: [
                for (final p in cnvPalettes)
                  SizedBox(
                    width: width,
                    child: _ThemeSample(
                      palette: p,
                      chosen: p.id == choice.palette.id,
                      onTap: () => choice.choose(p.id),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// One theme: a small page in its colours (a card, a time, the three votes) and its name.
class _ThemeSample extends StatelessWidget {
  const _ThemeSample({required this.palette, required this.chosen, required this.onTap});

  final CnvPalette palette;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    Widget dot(Color c) => Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        );
    return Semantics(
      button: true,
      selected: chosen,
      label: 'Tema ${p.name}',
      excludeSemantics: true,
      child: Material(
        color: p.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CnvSizes.buttonRadius),
          side: BorderSide(color: chosen ? CnvColors.accent : p.border, width: chosen ? 2.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(8)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(6)),
                        child: Text('21:30', style: CnvText.number.copyWith(fontSize: 16, color: p.accent)),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          dot(p.accent),
                          const SizedBox(width: 4),
                          dot(p.yellow),
                          const SizedBox(width: 4),
                          dot(p.green),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnvText.body.copyWith(color: p.text, fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (chosen) Icon(Icons.check_circle, size: 18, color: p.accent),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
