import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'l10n/tr.dart';

/// A set of colours for the whole app: the user picks one in Profilo (only dark ones, like a
/// cinema). Every text colour is checked for a contrast of at least 4.5 on the cards.
class CnvPalette {
  const CnvPalette({
    required this.id,
    required this.name,
    required this.background,
    required this.surface,
    required this.surface2,
    required this.border,
    required this.text,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.green,
    required this.yellow,
    required this.red,
    required this.velvet,
  });

  final String id; // saved on the device
  final String name; // for who reads the code
  String get label => tr.themeName(id); // shown in Profilo
  final Color background;
  final Color surface;
  final Color surface2;
  final Color border;
  final Color text;
  final Color textMuted;
  final Color accent; // V, times, main actions
  final Color onAccent; // writing on the accent
  final Color green; // ✓
  final Color yellow; // ?
  final Color red; // errors and delete
  final Color velvet; // the curtain, the same as the icon of the theme (tools/crea_icone.py)
}

/// The themes to choose from; the first is the one of a new install.
// Each id is also an Android icon (AndroidManifest.xml, tools/crea_icone.py): never rename or remove one,
// or who uses it finds no icon after the update.
const cnvPalettes = [
  CnvPalette(
    id: 'sipario',
    name: 'Sipario',
    background: Color(0xFF14120F),
    surface: Color(0xFF1E1B17),
    surface2: Color(0xFF2A2620),
    border: Color(0xFF3A342B),
    text: Color(0xFFF4EFE6),
    textMuted: Color(0xFFB5AC9E),
    accent: Color(0xFFE8667A),
    onAccent: Color(0xFF14120F),
    green: Color(0xFF93BE98),
    yellow: Color(0xFFD9A64E),
    red: Color(0xFFFF8A7A),
    velvet: Color(0xFF8E1B1B),
  ),
  CnvPalette(
    id: 'viola',
    name: 'Viola',
    background: Color(0xFF121212),
    surface: Color(0xFF1E1E1E),
    surface2: Color(0xFF2A2A2A),
    border: Color(0xFF333333),
    text: Color(0xFFE0E0E0),
    textMuted: Color(0xFF9A9A9A),
    accent: Color(0xFFBB86FC),
    onAccent: Color(0xFF000000),
    green: Color(0xFF4CAF50),
    yellow: Color(0xFFFF9800),
    red: Color(0xFFF44336),
    velvet: Color(0xFF4B2A82),
  ),
  CnvPalette(
    id: 'notte',
    name: 'Notte',
    background: Color(0xFF0E1218),
    surface: Color(0xFF161C25),
    surface2: Color(0xFF202835),
    border: Color(0xFF2D3746),
    text: Color(0xFFE6ECF5),
    textMuted: Color(0xFF9BA7B9),
    accent: Color(0xFF6FA8FF),
    onAccent: Color(0xFF0E1218),
    green: Color(0xFF7CC4A0),
    yellow: Color(0xFFE0B35A),
    red: Color(0xFFFF8A7A),
    velvet: Color(0xFF1C3F7C),
  ),
  CnvPalette(
    id: 'neon',
    name: 'Neon',
    background: Color(0xFF120E14),
    surface: Color(0xFF1C1620),
    surface2: Color(0xFF272030),
    border: Color(0xFF3A3042),
    text: Color(0xFFF3EAF5),
    textMuted: Color(0xFFB0A3B5),
    accent: Color(0xFFFF6FB5),
    onAccent: Color(0xFF120E14),
    green: Color(0xFF8CD4A4),
    yellow: Color(0xFFF0C060),
    red: Color(0xFFFF7A5C),
    velvet: Color(0xFF921C60),
  ),
  CnvPalette(
    id: 'smeraldo',
    name: 'Smeraldo',
    background: Color(0xFF0D1411),
    surface: Color(0xFF151E1A),
    surface2: Color(0xFF1F2B25),
    border: Color(0xFF2D3D35),
    text: Color(0xFFE8F2EC),
    textMuted: Color(0xFF9DB0A6),
    accent: Color(0xFF4FD1A5),
    onAccent: Color(0xFF0D1411),
    green: Color(0xFFB9D66B),
    yellow: Color(0xFFE3B35C),
    red: Color(0xFFFF8A7A),
    velvet: Color(0xFF125C43),
  ),
  CnvPalette(
    id: 'ghiaccio',
    name: 'Ghiaccio',
    background: Color(0xFF0C1315),
    surface: Color(0xFF141E21),
    surface2: Color(0xFF1E2B2F),
    border: Color(0xFF2C3D42),
    text: Color(0xFFE6F1F3),
    textMuted: Color(0xFF9BAFB4),
    accent: Color(0xFF5CCFE6),
    onAccent: Color(0xFF0C1315),
    green: Color(0xFF8FD18A),
    yellow: Color(0xFFE6B85C),
    red: Color(0xFFFF8A7A),
    velvet: Color(0xFF0E5868),
  ),
  CnvPalette(
    id: 'ottone',
    name: 'Ottone',
    background: Color(0xFF14110B),
    surface: Color(0xFF1F1A12),
    surface2: Color(0xFF2B2419),
    border: Color(0xFF3D3423),
    text: Color(0xFFF5EEDF),
    textMuted: Color(0xFFB8AC93),
    accent: Color(0xFFF0C04A),
    onAccent: Color(0xFF14110B),
    green: Color(0xFF93C28F),
    yellow: Color(0xFFF0905A),
    red: Color(0xFFFF8A7A),
    velvet: Color(0xFF7A4C0C),
  ),
  CnvPalette(
    id: 'pellicola',
    name: 'Pellicola',
    background: Color(0xFF101010),
    surface: Color(0xFF1A1A1A),
    surface2: Color(0xFF262626),
    border: Color(0xFF383838),
    text: Color(0xFFEFEFEF),
    textMuted: Color(0xFFA6A6A6),
    accent: Color(0xFFF2F2F2),
    onAccent: Color(0xFF101010),
    green: Color(0xFF93BE98),
    yellow: Color(0xFFD9A64E),
    red: Color(0xFFFF8A7A),
    velvet: Color(0xFF262626),
  ),
];

/// The colours of CNV, the same on the phone and in the browser: those of the chosen theme.
/// When the theme changes the whole app is built again (main.dart), so every page reads the new ones.
abstract final class CnvColors {
  static CnvPalette palette = cnvPalettes.first;

  static Color get background => palette.background;
  static Color get surface => palette.surface;
  static Color get surface2 => palette.surface2;
  static Color get border => palette.border;
  static Color get text => palette.text;
  static Color get textMuted => palette.textMuted;
  static Color get accent => palette.accent;
  static Color get onAccent => palette.onAccent;
  static Color get green => palette.green;
  static Color get yellow => palette.yellow;
  static Color get red => palette.red;
  static Color get velvet => palette.velvet;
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
  static TextStyle get brand => _display.copyWith(fontSize: 28, letterSpacing: 0.5, color: CnvColors.accent);
  static final filmTitle = _display.copyWith(fontSize: 32);
  static final number = _display.copyWith(fontSize: 24, fontFeatures: const [FontFeature.tabularFigures()]);
  static final dayNumber = _display.copyWith(fontSize: 20);
  static final section = _display.copyWith(fontSize: 22);
  static const body = TextStyle(fontSize: 15, height: 1.5, letterSpacing: 0);
  static TextStyle get secondary => TextStyle(fontSize: 13, height: 1.5, letterSpacing: 0, color: CnvColors.textMuted);
  static TextStyle get small => TextStyle(fontSize: 12, height: 1.5, letterSpacing: 0, color: CnvColors.textMuted);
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
      decoration: BoxDecoration(border: Border(left: BorderSide(color: CnvColors.accent, width: 4))),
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
  final scheme = ColorScheme.dark(
    primary: CnvColors.accent,
    onPrimary: CnvColors.onAccent,
    secondary: CnvColors.accent,
    onSecondary: CnvColors.onAccent,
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
    textTheme: TextTheme(bodyMedium: CnvText.body, bodyLarge: CnvText.body),
    scaffoldBackgroundColor: CnvColors.background,
    dividerColor: CnvColors.border,
    pageTransitionsTheme: pageTransitions,
    textSelectionTheme: TextSelectionThemeData(
      selectionColor: CnvColors.accent.withValues(alpha: 0.3),
      selectionHandleColor: CnvColors.accent,
      cursorColor: CnvColors.accent,
    ),
    appBarTheme: AppBarTheme(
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
