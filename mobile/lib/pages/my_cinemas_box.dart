import 'package:flutter/material.dart';

import '../data/device_words.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../theme.dart';
import '../widgets/letterboxd_widgets.dart';
import '../widgets/page_parts.dart';
import '../widgets/spring_sheet.dart';

/// "I miei cinema" in Profilo: how many are followed, and the sheet to choose them.
class MyCinemasBox extends StatelessWidget {
  const MyCinemasBox({super.key, required this.store});

  final DataStore store;

  @override
  Widget build(BuildContext context) {
    final all = store.data?.cinemas ?? const <Cinema>[];
    if (all.isEmpty) return const SizedBox.shrink(); // no data yet: no names to choose from
    final followed = store.mine!.cinemas;
    final every = followed.length == all.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('I miei cinema', margin: EdgeInsets.only(top: 6, bottom: 16)),
        Material(
          color: CnvColors.surface,
          borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            leading: const Icon(Icons.theaters_outlined),
            title: Text(
              every ? 'Li segui tutti e ${all.length}' : 'Ne segui ${followed.length} su ${all.length}',
              style: CnvText.body.copyWith(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              every ? 'Tocca per scegliere quali vedere nell’app.' : [for (final c in followed) c.nameOnly].join(', '),
              style: CnvText.secondary,
            ),
            trailing: Icon(Icons.chevron_right, color: CnvColors.textMuted),
            onTap: () => _choose(context),
          ),
        ),
        if (store.myCinemas.notInAccount) ...[
          const SizedBox(height: 10),
          const StatusNote(
            'La scelta vale $onThisDevice, ma non è arrivata al tuo account. Riprovo quando riapri l’app.',
            tone: NoteTone.warn,
          ),
        ],
      ],
    );
  }

  Future<void> _choose(BuildContext context) async {
    final hidden = await showSpringBottomSheet<Set<String>>(
      context: context,
      builder: (sheet) => _MyCinemasSheet(
        cinemas: store.data!.cinemas,
        followed: {for (final c in store.mine!.cinemas) c.slug},
      ),
    );
    if (hidden == null) return;
    final saved = await store.myCinemas.choose(hidden);
    if (!saved && context.mounted) say(context, 'Scelta non salvata $onThisDevice: libera un po’ di spazio e riprova.');
  }
}

/// A switch for each cinema; "Salva" returns the ones off.
class _MyCinemasSheet extends StatefulWidget {
  const _MyCinemasSheet({required this.cinemas, required this.followed});

  final List<Cinema> cinemas;
  final Set<String> followed;

  @override
  State<_MyCinemasSheet> createState() => _MyCinemasSheetState();
}

class _MyCinemasSheetState extends State<_MyCinemasSheet> {
  late final _on = {...widget.followed};

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(CnvSizes.pageMargin, 20, CnvSizes.pageMargin, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('I MIEI CINEMA', semanticsLabel: 'I miei cinema', style: CnvText.filmTitle),
            const SizedBox(height: 10),
            Text(
              'Dei cinema spenti non vedi spettacoli e annunci, e non ricevi notifiche. I tuoi voti restano. Almeno uno deve essere acceso.',
              style: CnvText.body.copyWith(color: CnvColors.textMuted),
            ),
            const SizedBox(height: 8),
            Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (final (i, c) in widget.cinemas.indexed) ...[
                    if (i > 0) Divider(height: 1, color: CnvColors.border),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(c.nameOnly, style: CnvText.body.copyWith(fontWeight: FontWeight.w600)),
                      subtitle: c.city == null ? null : Text(c.city!, style: CnvText.secondary),
                      value: _on.contains(c.slug),
                      onChanged: _on.length == 1 && _on.contains(c.slug)
                          ? null
                          : (on) => setState(() => on ? _on.add(c.slug) : _on.remove(c.slug)),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).pop({
                for (final c in widget.cinemas)
                  if (!_on.contains(c.slug)) c.slug,
              }),
              child: const Text('Salva'),
            ),
          ],
        ),
      ),
    );
  }
}
