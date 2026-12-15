import 'package:flutter/material.dart';

import '../models/fumic_theme_choice.dart';

extension FumicThemeContext on BuildContext {
  FumicPalette get fumicColors => FumicTheme.of(this);
}

class FumicPalette {
  const FumicPalette._(this.choice);

  final FumicThemeChoice choice;

  bool get isOriginal => choice == FumicThemeChoice.original;

  static const _background = Color(0xFF111313);
  static const _surface = Color(0xFF191E1A);
  static const _text = Color(0xFFF1F4EE);
  static const _muted = Color(0xFFAFB4B0);
  static const _accent = Color(0xFFAAE58D);
  static const _selected = Color(0xFF3E4B37);
  static const _inactive = Color(0xFF3B4C42);
  static const _edge = Color(0xFF393B3A);
  static const _blue = Color(0xFFA4C7DB);
  static const _cyan = Color(0xFF6DDFE7);
  static const _amber = Color(0xFFE5C37A);
  static const _onAccent = Color(0xFF192913);
  static const _raised = Color(0xFF222923);
  static const _error = Color(0xFFFFB4AB);
  static const _errorContainer = Color(0xFF482725);

  Color _resolve(Color original, Color material) =>
      isOriginal ? original : material;

  Color get background => _resolve(const Color(0xFF0C101B), _background);
  Color get surface => _resolve(const Color(0xFF1A2233), _surface);
  Color get text => _resolve(const Color(0xFFF1F4FC), _text);
  Color get muted => _resolve(const Color(0xFFA0ACC2), _muted);
  Color get accent => _resolve(const Color(0xFF8CE5D4), _accent);
  Color get brand => _resolve(const Color(0xFFABAEFF), _blue);
  Color get edge => _resolve(const Color(0x18DCE7FF), _edge);
  Color get inset => _resolve(const Color(0x80101524), _background);
  Color get card => _resolve(const Color(0xFF101828), _surface);
  Color get control => _resolve(const Color(0x99101828), _raised);
  Color get controlBorder => _resolve(const Color(0x33FFFFFF), _edge);
  Color get controlText => _resolve(const Color(0xFFE3E8F2), _text);
  Color get selectedControl => _resolve(const Color(0xD12E625B), _selected);
  Color get selectedControlText => _resolve(const Color(0xFFD6FFF6), _text);
  Color get inactive => _resolve(const Color(0xFF647084), _inactive);
  Color get subtleIcon => _resolve(const Color(0xFFB8C0CF), _muted);
  Color get onAccent => _resolve(const Color(0xFF102B29), _onAccent);
  Color get onPlay => _resolve(const Color(0xFF062B30), _onAccent);
  Color get focus => accent;
  Color get fieldBorder =>
      _resolve(Colors.white.withValues(alpha: 0.10), _edge);
  Color get dialog => _resolve(const Color(0xF0101828), _raised);
  Color get dialogField => _resolve(const Color(0xFF070B11), _background);
  Color get dialogRow => _resolve(const Color(0xFF1A2230), _surface);
  Color get selectedDialogRow => _resolve(const Color(0xFF123842), _selected);
  Color get infoSurface => _resolve(const Color(0xFF182431), _raised);
  Color get infoText => _resolve(const Color(0xFFC7CDD7), _muted);
  Color get infoField => _resolve(const Color(0xFF111821), _background);
  Color get badge => _resolve(const Color(0xFF132E35), _selected);
  Color get placeholder => _resolve(const Color(0xFF202A35), _raised);
  Color get timestamp => _resolve(muted, _cyan);
  Color get value => _resolve(accent, _blue);
  Color get warning => _resolve(const Color(0xFFFFCC80), _amber);
  Color get infoIcon => _resolve(const Color(0xFFFFC247), _blue);
  Color get folderIcon => _resolve(const Color(0xFFFFC247), _amber);
  Color get warningSurface => _resolve(const Color(0xFF362A21), _raised);
  Color get error => _resolve(const Color(0xFFFF9AA8), _error);
  Color get errorBorder => _resolve(const Color(0xFFD96C7A), _error);
  Color get errorSurface => _resolve(const Color(0xFF3C252A), _errorContainer);
  Color get artworkBackdrop => _resolve(const Color(0xFF0D121B), _surface);
  Color get immersiveTitle => const Color(0xFFA4DCE9);
  Color get legacyArtworkBackdrop =>
      _resolve(const Color(0xFF101822), _surface);
  Color get artworkFallback => _resolve(const Color(0xFF111827), _raised);
  Color get wallpaperFallback => _resolve(const Color(0xFF111622), _background);

  Color get selectedCard => _resolve(const Color(0xFF293250), _selected);
  Color get selectedChip =>
      isOriginal ? accent.withValues(alpha: 0.12) : _selected;
  Color get selectedSegment =>
      isOriginal ? accent.withValues(alpha: 0.14) : _selected;
  Color get selectedNav =>
      isOriginal ? accent.withValues(alpha: 0.10) : _selected;
  Color get navHover =>
      _resolve(Colors.white.withValues(alpha: 0.045), _raised);
  Color get hover => isOriginal ? control : _raised;
  Color get navButton => _resolve(const Color(0x80101828), _surface);
  Color get navHoverText => _resolve(const Color(0xFFE5F8F6), _text);
  Color get navIdleText => _resolve(const Color(0xFFC7CED8), _muted);
  Color get progressBuffered =>
      _resolve(Colors.white.withValues(alpha: 0.22), _inactive);
  Color get progressIdle =>
      _resolve(Colors.white.withValues(alpha: 0.12), _edge);
  Color get progressThumb => _resolve(Colors.white, _accent);
  Color get visualizerDetail => _resolve(const Color(0xFFFFD765), _amber);
  Color get playerField => _resolve(const Color(0xFF151B28), _surface);
  Color get playlistField => _resolve(const Color(0xFF0D141E), _background);
  Color get unavailable => _resolve(const Color(0xFF677186), _muted);
  Color get scanSurface => _resolve(const Color(0xFF112832), _raised);
  Color get scanText => _resolve(const Color(0xFFDDE8ED), _blue);
  Color get libraryEmptyText => _resolve(const Color(0xFFD6DAE2), _muted);
  Color get infoHeroBadge => _resolve(const Color(0xFF101722), _background);
  Color get infoHeroText => _resolve(const Color(0xFFD2D8E3), _muted);
  Color get faqTitle => _resolve(const Color(0xFF8FEDE6), _accent);
  Color get shortcutKey => _resolve(const Color(0xFF9CB2FF), _blue);
  Color get shortcutKeySurface => _resolve(const Color(0xFF15213A), _selected);
  Color get shortcutKeyEdge => _resolve(const Color(0xFF506AB0), _inactive);

  List<Color> get libraryBackdrop => isOriginal
      ? const [Color(0xFF111622), Color(0xFF142532), Color(0xFF0E141D)]
      : const [_background, _surface, _background];

  List<Color> get infoBackdrop => isOriginal
      ? const [Color(0xFF202B3D), Color(0xFF141B28), Color(0xFF102A2E)]
      : const [_raised, _surface, _background];

  List<Color> get fallbackArtworkColors => [accent, brand, artworkFallback];
}

class FumicAppearance extends ThemeExtension<FumicAppearance> {
  const FumicAppearance({
    this.choice = FumicThemeChoice.materialDark,
    this.cardOpacity = 0.35,
  });

  final FumicThemeChoice choice;
  final double cardOpacity;

  FumicPalette get palette => choice == FumicThemeChoice.original
      ? FumicTheme.original
      : FumicTheme.materialDark;

  @override
  FumicAppearance copyWith({FumicThemeChoice? choice, double? cardOpacity}) =>
      FumicAppearance(
        choice: choice ?? this.choice,
        cardOpacity: cardOpacity ?? this.cardOpacity,
      );

  @override
  FumicAppearance lerp(FumicAppearance? other, double t) => other == null
      ? this
      : FumicAppearance(
          choice: t < 0.5 ? choice : other.choice,
          cardOpacity: cardOpacity + (other.cardOpacity - cardOpacity) * t,
        );
}

class FumicTheme {
  const FumicTheme._();

  static const materialDark = FumicPalette._(FumicThemeChoice.materialDark);
  static const original = FumicPalette._(FumicThemeChoice.original);

  static const panelShadow = [
    BoxShadow(color: Color(0x24000000), blurRadius: 16, offset: Offset(0, 6)),
  ];

  static FumicPalette of(BuildContext context) =>
      Theme.of(context).extension<FumicAppearance>()?.palette ?? materialDark;

  static Color cardFill(BuildContext context, {bool hovered = false}) {
    final appearance =
        Theme.of(context).extension<FumicAppearance>() ??
        const FumicAppearance();
    return appearance.palette.card.withValues(
      alpha: (appearance.cardOpacity + (hovered ? 0.10 : 0.0)).clamp(0.0, 1.0),
    );
  }

  static BoxDecoration glassDecoration(
    BuildContext context, {
    BorderRadius borderRadius = const BorderRadius.all(Radius.circular(18)),
    bool elevated = false,
    bool filled = true,
  }) {
    return BoxDecoration(
      color: filled ? cardFill(context) : Colors.transparent,
      borderRadius: borderRadius,
      border: Border.all(color: of(context).edge),
    );
  }

  static ThemeData dark({
    FumicThemeChoice choice = FumicThemeChoice.materialDark,
    double cardOpacity = 0.35,
  }) {
    final appearance = FumicAppearance(
      choice: choice,
      cardOpacity: cardOpacity,
    );
    final palette = appearance.palette;
    final original = palette.isOriginal;
    final scheme = ColorScheme.fromSeed(
      brightness: Brightness.dark,
      seedColor: palette.accent,
      surface: palette.surface,
      primary: palette.accent,
      onPrimary: palette.onAccent,
      secondary: palette.brand,
      onSurface: original ? null : palette.text,
      onSurfaceVariant: original ? null : palette.muted,
      primaryContainer: original ? null : palette.selectedControl,
      onPrimaryContainer: original ? null : palette.text,
      secondaryContainer: original ? null : palette.selectedControl,
      onSecondaryContainer: original ? null : palette.text,
      tertiary: original ? null : palette.warning,
      outline: original ? null : palette.inactive,
      outlineVariant: original ? null : palette.edge,
      surfaceContainer: original ? null : palette.surface,
      surfaceContainerHigh: original ? null : palette.dialog,
      surfaceContainerHighest: original ? null : palette.inactive,
      error: original ? null : palette.error,
      errorContainer: original ? null : palette.errorSurface,
    );

    return ThemeData(
      brightness: Brightness.dark,
      extensions: [appearance],
      scaffoldBackgroundColor: palette.background,
      dividerColor: original ? null : palette.edge,
      focusColor: original ? null : palette.focus.withValues(alpha: 0.20),
      hoverColor: original ? null : palette.accent.withValues(alpha: 0.08),
      colorScheme: scheme,
      fontFamily: 'Segoe UI',
      textTheme: TextTheme(
        titleLarge: const TextStyle(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
        titleMedium: const TextStyle(fontWeight: FontWeight.w600),
        bodyMedium: TextStyle(fontWeight: FontWeight.w400, color: palette.text),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          side: BorderSide(
            color: original
                ? Colors.white.withValues(alpha: 0.14)
                : palette.edge,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
          backgroundColor: palette.control,
          foregroundColor: palette.text,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.inset,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.fieldBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.fieldBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(10)),
          borderSide: BorderSide(color: palette.focus, width: 1.6),
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(
          original ? Colors.white.withValues(alpha: 0.18) : palette.inactive,
        ),
        trackColor: WidgetStatePropertyAll(
          original ? Colors.white.withValues(alpha: 0.04) : palette.surface,
        ),
        radius: const Radius.circular(999),
      ),
      tooltipTheme: const TooltipThemeData(
        waitDuration: Duration(milliseconds: 450),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: palette.accent,
        inactiveTrackColor: original ? null : palette.inactive,
        thumbColor: palette.accent,
        trackHeight: 3,
      ),
      switchTheme: original
          ? null
          : SwitchThemeData(
              thumbColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.disabled)) {
                  return palette.muted.withValues(alpha: 0.40);
                }
                return states.contains(WidgetState.selected)
                    ? palette.onAccent
                    : palette.muted;
              }),
              trackColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.disabled)) return palette.edge;
                return states.contains(WidgetState.selected)
                    ? palette.accent
                    : palette.inactive;
              }),
            ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          side: WidgetStatePropertyAll(BorderSide(color: palette.edge)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.selected) &&
                    (original || !states.contains(WidgetState.disabled))
                ? palette.selectedSegment
                : Colors.transparent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? palette.muted.withValues(alpha: 0.4)
                : states.contains(WidgetState.selected)
                ? palette.accent
                : palette.muted,
          ),
        ),
      ),
      useMaterial3: true,
    );
  }
}
