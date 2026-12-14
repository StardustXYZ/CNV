import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The colours of CNV, the same on the phone and in the browser.
abstract final class CnvColors {
  static const background = Color(0xFF121212);
  static const surface = Color(0xFF1E1E1E);
  static const surface2 = Color(0xFF2A2A2A);
  static const border = Color(0xFF333333);
  static const text = Color(0xFFE0E0E0);
  static const textMuted = Color(0xFF9A9A9A);
  static const accent = Color(0xFFBB86FC);
  static const green = Color(0xFF4CAF50);
  static const yellow = Color(0xFFFF9800);
  static const red = Color(0xFFF44336);
}

/// Corners and heights shared by every page.
abstract final class CnvSizes {
  static const pageMargin = 20.0; // left and right
  static const buttonHeight = 52.0;
  static const touchTarget = 44.0;
  static const buttonRadius = 12.0;
  static const cardRadius = 14.0;
  static const dialogRadius = 18.0;
}

/// The text styles of the app: condensed for titles, times and numbers, Inter for the rest.
abstract final class CnvText {
  static const _display = TextStyle(
    fontFamily: 'Big Shoulders Display',
    fontFamilyFallback: ['Inter'], // it has no ✓
    fontWeight: FontWeight.w800,
    height: 1,
    letterSpacing: 0.3,
  );
  static final pageTitle = _display.copyWith(fontSize: 44);
  static final brand = _display.copyWith(fontSize: 28, letterSpacing: 0.5, color: CnvColors.accent);
  static final filmTitle = _display.copyWith(fontSize: 32);
  static final number = _display.copyWith(fontSize: 24, fontFeatures: const [FontFeature.tabularFigures()]);
  static final dayNumber = _display.copyWith(fontSize: 20);
  static final section = _display.copyWith(fontSize: 22);
  static const body = TextStyle(fontSize: 15, height: 1.5, letterSpacing: 0);
  static const secondary = TextStyle(fontSize: 13, height: 1.5, letterSpacing: 0, color: CnvColors.textMuted);
  static const small = TextStyle(fontSize: 12, height: 1.5, letterSpacing: 0, color: CnvColors.textMuted);
}

/// The title of a part of a page: uppercase, with a coloured bar on the left.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.margin = const EdgeInsets.only(bottom: 6)});

  final String text;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.only(left: 10),
      decoration: const BoxDecoration(border: Border(left: BorderSide(color: CnvColors.accent, width: 4))),
      child: Text(text.toUpperCase(), semanticsLabel: text, style: CnvText.section),
    );
  }
}

/// A scrollbar on vertical lists on the phone; on desktop browsers Flutter already adds its own.
class CnvScrollBehavior extends MaterialScrollBehavior {
  const CnvScrollBehavior();

  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) {
    final isPhone = defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
    final vertical = details.direction == AxisDirection.down || details.direction == AxisDirection.up;
    if (!isPhone || !vertical) return super.buildScrollbar(context, child, details);
    return Scrollbar(controller: details.controller, child: child);
  }
}

/// No page transition in the browser or on desktop; the phone keeps its own.
const pageTransitions = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: kIsWeb ? _NoTransitions() : ZoomPageTransitionsBuilder(),
    TargetPlatform.iOS: kIsWeb ? _NoTransitions() : CupertinoPageTransitionsBuilder(),
    TargetPlatform.macOS: _NoTransitions(),
    TargetPlatform.windows: _NoTransitions(),
    TargetPlatform.linux: _NoTransitions(),
    TargetPlatform.fuchsia: _NoTransitions(),
  },
);

class _NoTransitions extends PageTransitionsBuilder {
  const _NoTransitions();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}

final _button = ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size(64, CnvSizes.buttonHeight)),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(CnvSizes.buttonRadius)),
  ),
  textStyle: const WidgetStatePropertyAll(
    TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600),
  ),
);

ThemeData cnvTheme() {
  const scheme = ColorScheme.dark(
    primary: CnvColors.accent,
    onPrimary: Colors.black,
    secondary: CnvColors.accent,
    onSecondary: Colors.black,
    surface: CnvColors.surface,
    onSurface: CnvColors.text,
    error: CnvColors.red,
  );
  Color selectedOr(Set<WidgetState> states, Color other) =>
      states.contains(WidgetState.selected) ? CnvColors.accent : other;
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Inter',
    textTheme: const TextTheme(bodyMedium: CnvText.body, bodyLarge: CnvText.body),
    scaffoldBackgroundColor: CnvColors.background,
    dividerColor: CnvColors.border,
    pageTransitionsTheme: pageTransitions,
    textSelectionTheme: TextSelectionThemeData(
      selectionColor: CnvColors.accent.withValues(alpha: 0.3),
      selectionHandleColor: CnvColors.accent,
      cursorColor: CnvColors.accent,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: CnvColors.background,
      foregroundColor: CnvColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: CnvColors.text,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(style: _button),
    outlinedButtonTheme: OutlinedButtonThemeData(style: _button),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(CnvSizes.touchTarget, CnvSizes.touchTarget)),
    ),
    // The short messages at the bottom: light on the dark page, so they are seen
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: CnvColors.text,
      contentTextStyle: CnvText.body.copyWith(color: CnvColors.background),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CnvSizes.buttonRadius)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
    ),
    cardTheme: CardThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CnvSizes.cardRadius)),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CnvSizes.dialogRadius)),
      titleTextStyle: CnvText.section.copyWith(color: CnvColors.text),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: CnvColors.surface,
      indicatorColor: Colors.transparent, // the open page has a line on top instead (home.dart)
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          color: selectedOr(states, CnvColors.textMuted),
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(color: selectedOr(states, CnvColors.textMuted)),
      ),
    ),
  );
}
