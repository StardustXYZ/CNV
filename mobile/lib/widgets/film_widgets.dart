import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/programme.dart';
import '../data/schedule.dart';
import '../theme.dart';
import 'cinema_shapes.dart';

/// Opens a cinema's page (where to buy the ticket) in the browser.
Future<void> openLink(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  final opened = uri != null && uri.hasScheme && await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Non riesco ad aprire la pagina del cinema')));
  }
}

/// The film's poster (kept on the phone for use without connection), or 🎬 when there is none.
/// Without [width] it fills the width it is given, always 2:3.
class Poster extends StatelessWidget {
  const Poster({super.key, required this.url, this.width});

  final String? url;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: CnvColors.surface2,
      alignment: Alignment.center,
      child: Text('🎬', style: TextStyle(fontSize: width == null ? 14 : width! / 3)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: width,
        child: AspectRatio(
          aspectRatio: 2 / 3,
          child: url == null
            ? placeholder
            : kIsWeb
                // TMDB does not let a page read its images, only show them: a plain image
                ? Image.network(
                    url!,
                    fit: BoxFit.cover,
                    webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                    loadingBuilder: (_, image, progress) => AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: KeyedSubtree(
                        key: ValueKey(progress == null),
                        child: progress == null ? image : placeholder,
                      ),
                    ),
                    errorBuilder: (_, _, _) => placeholder,
                  )
                : CachedNetworkImage(
                imageUrl: url!,
                fit: BoxFit.cover,
                  placeholder: (_, _) => placeholder,
                  errorWidget: (_, _, _) => placeholder,
                ),
        ),
      ),
    );
  }
}

/// "2026 · Commedia · 1h 54m", plus "Evento" for special screenings.
class FilmMeta extends StatelessWidget {
  const FilmMeta({super.key, required this.film, this.style, this.badge});

  final Film film;
  final TextStyle? style; // the grey secondary text when not given
  final Color? badge; // of "Evento"; the color of the theme when not given

  @override
  Widget build(BuildContext context) {
    final parts = [
      if (film.year != null) '${film.year}',
      if (film.genre != null) film.genre!,
      if (film.runtime != null) formatRuntime(film.runtime!),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (parts.isNotEmpty) Text(parts.join(' · '), style: style ?? CnvText.secondary),
        if (film.event)
          EventBadge(color: badge),
      ],
    );
  }
}

/// "Evento", next to the special screenings.
class EventBadge extends StatelessWidget {
  const EventBadge({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(border: Border.all(color: color ?? CnvColors.accent), borderRadius: BorderRadius.circular(4)),
        child: Text('Evento', style: TextStyle(fontSize: 11, color: color ?? CnvColors.accent)),
      );
}

/// Warning for cinemas whose site did not answer at the last update.
class NotUpdatedNotice extends StatelessWidget {
  const NotUpdatedNotice({super.key, required this.data, this.cinema});

  final CnvData data;
  final String? cinema; // only this cinema's warning

  @override
  Widget build(BuildContext context) {
    final list = [
      for (final e in data.notUpdated.entries)
        if (data.cinemasBySlug.containsKey(e.key) && (cinema == null || e.key == cinema)) e,
    ];
    if (list.isEmpty) return const SizedBox.shrink();
    final today = programmeDay(DateTime.now());
    final names = [
      for (final e in list) '${data.cinemasBySlug[e.key]!.name}${e.value != null ? ' (orari del ${longDate(e.value!, today)})' : ''}',
    ].join(', ');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CnvColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border(left: BorderSide(color: CnvColors.red, width: 3)),
      ),
      child: Text(
        "⚠️ All'ultimo aggiornamento non ha risposto il sito di $names: "
        '${list.length == 1 ? 'i suoi orari' : 'i loro orari'} potrebbero essere cambiati. '
        'Controlla sul sito del cinema prima di andare.',
        style: const TextStyle(fontSize: 13, height: 1.4),
      ),
    );
  }
}

/// A show time with its sala under it, in a box to touch. It opens the purchase page.
class TimePill extends StatelessWidget {
  const TimePill({super.key, required this.sala, required this.show, this.showEnd = false});

  final String sala;
  final UpcomingShow show;
  final bool showEnd; // also when it ends, more or less

  @override
  Widget build(BuildContext context) {
    final place = sala.isEmpty ? 'Sala' : sala;
    final ends = showEnd && show.end != null;
    return Semantics(
      button: true,
      label: "Spettacolo delle ${hhmm(show.start)}, $place${ends ? ', finisce verso le ${hhmm(show.end!)}' : ''}${show.originalLanguage ? ', in lingua originale' : ''}"
          "${show.age != null ? ', dai ${show.age} anni' : ''}: apre la pagina d'acquisto",
      excludeSemantics: true,
      onTap: show.url.isEmpty ? null : () => openLink(context, show.url),
      child: Material(
        color: CnvColors.surface2,
        // A ticket: notches on the sides, as a stub torn from the roll
        shape: TicketBorder(radius: 10, notch: 5, side: BorderSide(color: CnvColors.border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const TicketBorder(radius: 10, notch: 5),
          onTap: show.url.isEmpty ? null : () => openLink(context, show.url),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 80, minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(hhmm(show.start), style: CnvText.number.copyWith(color: CnvColors.accent)),
                  if (ends) Text('→${hhmm(show.end!)}', style: CnvText.small),
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: place),
                      if (show.originalLanguage) TextSpan(text: ' · V.O.', style: TextStyle(color: CnvColors.accent)),
                      if (show.age != null)
                        TextSpan(text: ' · ${show.age}+', style: TextStyle(color: CnvColors.yellow)),
                    ]),
                    style: CnvText.small,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The shows of a film in one cinema as [TimePill]s, the earliest first.
class TimePills extends StatelessWidget {
  const TimePills({super.key, required this.bySala, this.showEnd = false});

  final Map<String, List<UpcomingShow>> bySala;
  final bool showEnd;

  @override
  Widget build(BuildContext context) {
    final shows = [for (final e in sortedSalas(bySala)) for (final s in e.value) (e.key, s)]
      ..sort((a, b) => a.$2.start.compareTo(b.$2.start));
    return Wrap(spacing: 8, runSpacing: 8, children: [for (final (sala, s) in shows) TimePill(sala: sala, show: s, showEnd: showEnd)]);
  }
}
