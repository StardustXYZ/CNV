import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../widgets/page_parts.dart';
import 'my_cinemas_page.dart';
import '../l10n/tr.dart';

/// The row "I miei cinema" in the settings: how many are followed, and the page to choose them.
class MyCinemasRow extends StatelessWidget {
  const MyCinemasRow({super.key, required this.store});

  final DataStore store;

  @override
  Widget build(BuildContext context) {
    final all = store.data?.cinemas ?? const <Cinema>[];
    if (all.isEmpty) return const SizedBox.shrink(); // no data yet: no names to choose from
    final followed = store.mine!.cinemas;
    final every = followed.length == all.length;
    return ProfileRow(
      icon: Icons.theaters_outlined,
      title: tr.myCinemas,
      value: Text(every ? tr.allOf(all.length) : tr.someOf(followed.length, all.length)),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (page) => MyCinemasPage(
            store: store,
            onDone: (_) {
              // Gone back while it was saving: another pop would close the page under it
              if (ModalRoute.of(page)?.isCurrent ?? false) Navigator.of(page).pop();
            },
          ),
        ),
      ),
    );
  }
}
