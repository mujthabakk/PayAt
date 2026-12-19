import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'constants.dart';

/// Design tokens. See .claude/skills/crafted-ui/SKILL.md for the rules.
class AppColors {
  static const paper = Color(0xFFF5F3EE);
  static const surface = Color(0xFFFFFFFF);
  static const sunken = Color(0xFFFAF9F6);
  static const ink = Color(0xFF1C1B18);
  static const ink2 = Color(0xFF4A4740);
  static const muted = Color(0xFF8A857C);
  static const line = Color(0xFFE4E0D7);
  static const lineStrong = Color(0xFFCFC9BC);
  static const accent = Color(0xFF1E5B44);
  static const accentSoft = Color(0xFFE4EDE7);
  static const danger = Color(0xFFB3261E);
  static const dangerSoft = Color(0xFFF8E9E7);
  static const notice = Color(0xFF8A6100);
  static const noticeSoft = Color(0xFFF6EED9);

  /// Quiet, earthy colour per payment mode. Shown only as a dot or bar.
  static Color forMode(String mode) => switch (mode) {
    'Cash' => const Color(0xFF5C7F3A),
    'UPI' => const Color(0xFF2F5D8C),
    'Card' => const Color(0xFFB07A1E),
    'Bank Transfer' => const Color(0xFF3C7A80),
    'Cheque' => const Color(0xFF8A4A6B),
    _ => const Color(0xFF8A857C),
  };
}

class Radii {
  static const sm = 6.0;
  static const md = 8.0;
  static const lg = 10.0;
}

class AppType {
  static TextStyle sans({
    double size = 14,
    FontWeight weight = FontWeight.w400,
    Color color = AppColors.ink,
    double? height,
    double? spacing,
  }) => GoogleFonts.instrumentSans(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: spacing,
  );

  /// Serif for page titles and hero figures. One weight only: never bold it.
  static TextStyle serif({
    double size = 28,
    Color color = AppColors.ink,
    double height = 1.1,
    bool italic = false,
  }) => GoogleFonts.instrumentSerif(
    fontSize: size,
    color: color,
    height: height,
    letterSpacing: -0.3,
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// Numbers in lists and tables: tabular so columns line up.
  static TextStyle figures({
    double size = 14,
    FontWeight weight = FontWeight.w500,
    Color color = AppColors.ink,
  }) => sans(
    size: size,
    weight: weight,
    color: color,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  /// Small uppercase label above figures and table columns.
  static TextStyle eyebrow({Color color = AppColors.muted}) =>
      sans(size: 11, weight: FontWeight.w600, color: color, spacing: 0.8);
}

final _money = NumberFormat.currency(
  locale: 'en_IN',
  symbol: AppConfig.currency,
  decimalDigits: 2,
);
final _moneyShort = NumberFormat.compactCurrency(
  locale: 'en_IN',
  symbol: AppConfig.currency,
  decimalDigits: 1,
);

String money(double v) => _money.format(v);
String moneyShort(double v) => v < 100000 ? money(v) : _moneyShort.format(v);
String fmtDate(DateTime d) => DateFormat('dd MMM yyyy').format(d);
String fmtDateTime(DateTime d) => DateFormat('dd MMM yyyy, hh:mm a').format(d);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.accent,
    primary: AppColors.accent,
    onPrimary: Colors.white,
    surface: AppColors.surface,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.ink2,
    outline: AppColors.lineStrong,
    outlineVariant: AppColors.line,
    error: AppColors.danger,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(Radii.md),
    borderSide: BorderSide(color: c, width: w),
  );
  final label = AppType.sans(weight: FontWeight.w600);
  RoundedRectangleBorder shape([double r = Radii.md]) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));

  return base.copyWith(
    scaffoldBackgroundColor: AppColors.paper,
    textTheme: GoogleFonts.instrumentSansTextTheme(base.textTheme)
        .apply(bodyColor: AppColors.ink, displayColor: AppColors.ink),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.paper,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: AppType.sans(size: 16, weight: FontWeight.w600),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      hintStyle: AppType.sans(color: AppColors.muted),
      border: border(AppColors.lineStrong),
      enabledBorder: border(AppColors.lineStrong),
      focusedBorder: border(AppColors.accent, 1.5),
      errorBorder: border(AppColors.danger),
      focusedErrorBorder: border(AppColors.danger, 1.5),
      errorStyle: AppType.sans(size: 12, color: AppColors.danger),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: shape(),
        textStyle: label,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        side: const BorderSide(color: AppColors.lineStrong),
        shape: shape(),
        textStyle: label,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.ink,
        shape: shape(),
        textStyle: label,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: AppColors.ink2,
        shape: shape(),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.accent,
      foregroundColor: Colors.white,
      elevation: 1,
      focusElevation: 1,
      hoverElevation: 2,
      highlightElevation: 2,
      shape: shape(12),
      extendedTextStyle: label,
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.line,
      space: 1,
      thickness: 1,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: shape(Radii.lg),
      titleTextStyle: AppType.serif(size: 26),
      contentTextStyle: AppType.sans(color: AppColors.ink2, height: 1.45),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: AppColors.lineStrong,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        side: const BorderSide(color: AppColors.line),
      ),
      textStyle: AppType.sans(),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink,
      contentTextStyle: AppType.sans(color: Colors.white),
      shape: shape(),
      elevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.accentSoft,
      height: 64,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => AppType.sans(
          size: 12,
          weight: FontWeight.w600,
          color: s.contains(WidgetState.selected)
              ? AppColors.ink
              : AppColors.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 22,
          color: s.contains(WidgetState.selected)
              ? AppColors.accent
              : AppColors.muted,
        ),
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: AppColors.surface,
      headerForegroundColor: AppColors.ink,
      shape: shape(Radii.lg),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.accent,
      linearTrackColor: AppColors.line,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      textStyle: AppType.sans(size: 12, color: Colors.white),
    ),
  );
}
