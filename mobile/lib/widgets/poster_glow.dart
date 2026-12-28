import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'wide.dart';

/// The colors of a film's poster spread behind the top of its page, as the screen lights the
/// theater. They come up when the poster is here, and go away with the page: [scrolled] is how
/// far it has gone.
class PosterGlow extends StatelessWidget {
  const PosterGlow({super.key, required this.url, required this.scrolled});

  final String url;
  final ValueListenable<double> scrolled;

  /// How much of the poster is seen. Even the worst one (white on a dark page, black on a light one)
  /// leaves the text on it readable (4.5 to 1) with every theme, as long as the text is [CnvColors.text].
  static double strength({required bool light}) => light ? 0.6 : 0.34;

  /// Under the bar at the top: as far as the poster, and gone before the votes.
  static const _height = 330.0;

  /// Livelier colors; white and grey stay as they are. On a light page they are also made paler, so
  /// that a dark poster does not turn the page grey and more of its colors can be seen.
  static List<double> lively({required bool light}) {
    final (more, keep) = light ? (2.6, 0.7) : (3.0, 1.0);
    final (r, g, b) = (0.213 * (1 - more) * keep, 0.715 * (1 - more) * keep, 0.072 * (1 - more) * keep);
    final (own, white) = (more * keep, 255 * (1 - keep));
    return [
      r + own, g, b, 0, white, //
      r, g + own, b, 0, white, //
      r, g, b + own, 0, white, //
      0, 0, 0, 1, 0, //
    ];
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.paddingOf(context).top + _height;
    final wide = isWide(context);
    final still = MediaQuery.disableAnimationsOf(context);
    final page = CnvColors.background;
    final clear = page.withValues(alpha: 0);
    final ImageProvider image = kIsWeb ? NetworkImage(url) : CachedNetworkImageProvider(url);
    final light = SizedBox(
      height: height,
      // On a PC only behind the film, on the left: on the right there is grey text
      width: MediaQuery.sizeOf(context).width * (wide ? 0.5 : 1),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 34, sigmaY: 34, tileMode: TileMode.mirror),
            child: ColorFiltered(
              colorFilter: ColorFilter.matrix(lively(light: CnvColors.light)),
              child: Image(
                image: ResizeImage(image, width: 92), // blurred: a small one is enough
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.6),
                excludeFromSemantics: true,
                frameBuilder: (_, image, frame, _) => AnimatedOpacity(
                  opacity: frame == null ? 0 : strength(light: CnvColors.light),
                  duration: still ? Duration.zero : const Duration(milliseconds: 700),
                  curve: Curves.easeOut,
                  child: image,
                ),
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [clear, page],
                stops: const [0.45, 0.96],
              ),
            ),
          ),
          if (wide)
            DecoratedBox(
              decoration: BoxDecoration(gradient: LinearGradient(colors: [clear, page], stops: const [0.5, 0.96])),
            ),
        ],
      ),
    );
    return IgnorePointer(
      child: ValueListenableBuilder(
        valueListenable: scrolled,
        builder: (_, by, child) => Transform.translate(offset: Offset(0, -by.clamp(0.0, height)), child: child),
        child: Align(alignment: Alignment.topLeft, child: RepaintBoundary(child: ClipRect(child: light))),
      ),
    );
  }
}
