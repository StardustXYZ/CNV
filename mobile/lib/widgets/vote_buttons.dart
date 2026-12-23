import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/personal.dart';
import '../theme.dart';
import 'spring_sheet.dart';

/// The symbol of each vote, and the one of the vote given.
const voteIcons = {'V': Icons.bookmark_outline, '?': Icons.question_mark, 'S': Icons.visibility_outlined};
const _activeIcons = {'V': Icons.bookmark, '?': Icons.question_mark, 'S': Icons.visibility};
// A getter: the colours of the theme chosen now
Map<String, Color> get _activeColors => {'V': CnvColors.green, '?': CnvColors.yellow, 'S': CnvColors.accent};

/// How the votes look: buttons as wide as the card, small squares, or wide and tall.
enum VoteLook { wide, squares, tall }

/// The three votes of a film. Touching the current one removes it; marking "visto" asks where it was seen.
class VoteButtons extends StatelessWidget {
  const VoteButtons({
    super.key,
    required this.film,
    required this.data,
    required this.today,
    this.hidden = const {},
    this.look = VoteLook.wide,
  });

  final Film film;
  final CnvData data;
  final String today; // programme day: after midnight "visto" is still last night's
  final Set<String> hidden; // the cinemas not followed: the last ones when asking where it was seen
  final VoteLook look;

  @override
  Widget build(BuildContext context) {
    final personal = PersonalScope.of(context);
    final current = personal.vote(film.id);
    final seen = current == 'S' ? personal.seen[film.id] : null;
    final seenWords = [
      if (seen?.date case final date?) longDate(date, today),
      if (seen?.cinema case final cinema?) data.cinemasBySlug[cinema]?.name ?? cinema,
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            for (final v in votes) ...[
              if (v != votes.first) SizedBox(width: look == VoteLook.wide ? 6 : 8),
              Flexible(
                flex: look == VoteLook.squares ? 0 : 1,
                child: Tooltip(
                  message: current == v ? 'Togli il voto' : voteTitles[v]!,
                  excludeFromSemantics: true, // a screen reader hears which vote it is, and if it is on
                  child: MergeSemantics(
                    child: Semantics(
                      button: true,
                      selected: current == v,
                      label: voteTitles[v],
                      child: _VoteButton(
                        icon: (current == v ? _activeIcons : voteIcons)[v]!,
                        active: current == v,
                        look: look,
                        color: _activeColors[v]!,
                        onTap: () async {
                          HapticFeedback.lightImpact();
                          final nowSeen = v == 'S' && current != 'S';
                          await personal.toggleVote(film.id, v, today: today);
                          if (nowSeen && context.mounted) {
                            await askWhereSeen(context, film, data, personal, today: today, hidden: hidden);
                          }
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        // Only when and where: the eye above already says "visto"
        if (seenWords.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              seenWords,
              semanticsLabel: seen?.date != null ? 'Visto il $seenWords' : 'Visto · $seenWords',
              style: TextStyle(fontSize: 12, color: CnvColors.accent),
            ),
          ),
      ],
    );
  }
}

/// The symbol of a vote, for the lists where it is only read.
class VoteBadge extends StatelessWidget {
  const VoteBadge(this.vote, {super.key});

  final String vote;

  @override
  Widget build(BuildContext context) {
    final color = _activeColors[vote]!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
      child: Icon(voteIcons[vote], size: 18, color: color, semanticLabel: voteTitles[vote]),
    );
  }
}

/// A text where "{V}" is drawn as the bookmark of "Voglio vederlo", and read with those words.
class TextWithBookmark extends StatelessWidget {
  const TextWithBookmark(this.text, {super.key, this.style, this.textAlign});

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final parts = text.split('{V}');
    return Text.rich(
      TextSpan(children: [
        for (final (i, part) in parts.indexed) ...[
          // A character of the icon font: it takes the colour and the size of the words around it
          if (i > 0)
            TextSpan(
              text: String.fromCharCode(Icons.bookmark.codePoint),
              style: TextStyle(fontFamily: Icons.bookmark.fontFamily),
            ),
          TextSpan(text: part),
        ],
      ]),
      semanticsLabel: text.replaceAll('{V}', voteTitles['V']!.toLowerCase()),
      style: style,
      textAlign: textAlign,
    );
  }
}

class _VoteButton extends StatelessWidget {
  const _VoteButton({required this.icon, required this.active, required this.color, required this.onTap, required this.look});

  final IconData icon;
  final bool active;
  final Color color;
  final VoidCallback onTap;
  final VoteLook look;

  @override
  Widget build(BuildContext context) {
    final wide = look == VoteLook.wide;
    final square = look == VoteLook.squares;
    final radius = BorderRadius.circular(wide ? 6 : 10);
    final iconColor = active ? (color == CnvColors.green ? Colors.white : Colors.black) : CnvColors.text;
    return Material(
      color: active ? color : (wide ? Colors.transparent : CnvColors.surface2),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: active ? color : (wide ? const Color(0xFF444444) : CnvColors.border)),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: SizedBox(
          width: square ? CnvSizes.touchTarget : null,
          height: switch (look) { VoteLook.wide => 34, VoteLook.squares => CnvSizes.touchTarget, VoteLook.tall => 52 },
          child: Center(
            child: Icon(
              icon,
              size: switch (look) { VoteLook.wide => 18, VoteLook.squares => 22, VoteLook.tall => 26 },
              color: iconColor,
            ),
          ),
        ),
      ),
    );
  }
}

/// "Dove l'hai visto?": the cinemas that show the film (all of them if none), with today's
/// times; a touch saves it with today's date, "Salta" keeps the ✓ without a cinema.
Future<void> askWhereSeen(BuildContext context, Film film, CnvData data, PersonalStore personal,
    {required String today, Set<String> hidden = const {}}) async {
  final showing = {for (final s in data.shows) if (s.filmId == film.id) s.cinema};
  final cinemas = [
    for (final off in const [false, true])
      for (final c in data.cinemas)
        if (hidden.contains(c.slug) == off && (showing.isEmpty || showing.contains(c.slug))) c,
  ];
  String detail(Cinema c) {
    final times = [for (final s in data.shows) if (s.filmId == film.id && s.cinema == c.slug && s.day == today) s.time]..sort();
    return [if (c.city case final city?) city, if (times.isNotEmpty) 'oggi ${times.join(', ')}'].join(' · ');
  }

  final choice = await showSpringBottomSheet<String>(
    context: context,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(CnvSizes.pageMargin, 12, CnvSizes.pageMargin, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text("DOVE L'HAI VISTO?", semanticsLabel: "Dove hai visto ${film.title}?", style: CnvText.filmTitle),
            const SizedBox(height: 12),
            const Text('Tocca il cinema: lo salvo con la data di oggi. Puoi correggere tutto in Visti.', style: CnvText.body),
            for (final c in cinemas) ...[
              const SizedBox(height: 12),
              Material(
                color: CnvColors.surface2,
                borderRadius: BorderRadius.circular(CnvSizes.buttonRadius),
                child: InkWell(
                  borderRadius: BorderRadius.circular(CnvSizes.buttonRadius),
                  onTap: () => Navigator.of(sheet).pop(c.slug),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Row(
                      children: [
                        const Icon(Icons.theaters_outlined, size: 20),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.nameOnly, style: CnvText.body.copyWith(fontWeight: FontWeight.w600)),
                              if (detail(c) case final d when d.isNotEmpty) Text(d, style: CnvText.secondary),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, size: 18, color: CnvColors.textMuted),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: CnvColors.accent,
                minimumSize: const Size(0, 48),
                textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600),
              ),
              onPressed: () => Navigator.of(sheet).pop(''),
              child: const Text('Salta, senza cinema'),
            ),
          ],
        ),
      ),
    ),
  );
  if (choice != null && choice.isNotEmpty) await personal.setSeen(film.id, cinema: choice);
}
