import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// AfterPhive v2.0 Design System Tokens (Light #FAF9F6 + True Dark #0F1115).
class AppColors {
  // Light Surfaces
  static const Color bgCanvas = Color(0xFFFAF9F6);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF1F2F5);
  static const Color surfaceWarm = Color(0xFFFAF4EE);

  // Dark Surfaces
  static const Color darkCanvas = Color(0xFF0F1115);
  static const Color darkSurface = Color(0xFF181B22);
  static const Color darkSurfaceSubtle = Color(0xFF222631);
  static const Color darkSurfaceWarm = Color(0xFF221A18);

  // Dividers & Hairlines
  static const Color hairline = Color(0xFFE6E8EC);
  static const Color border = Color(0xFFDCDFE5);
  static const Color darkHairline = Color(0xFF262B36);
  static const Color darkBorder = Color(0xFF333947);

  // Typography (WCAG AA >= 4.5:1 verified in both Light and True Dark modes)
  static const Color textPrimary = Color(0xFF141519);
  static const Color textSecondary = Color(0xFF525864);
  static const Color textTertiary = Color(0xFF666E7D);

  static const Color darkTextPrimary = Color(0xFFF5F6F8);
  static const Color darkTextSecondary = Color(0xFFB3BAC8);
  static const Color darkTextTertiary = Color(0xFF949DB0);

  // Brand & Semantic Accents (WCAG 2.1 AA >= 4.5:1 verified against #FFFFFF white text)
  static const Color brand = Color(0xFFCE3C18); // Accessible Coral-Vermilion (4.90:1 with white)
  static const Color brandSoft = Color(0xFFFFEFEA);
  static const Color brandDark = Color(0xFFB43010);

  static const Color matchGreen = Color(0xFF0B7A70); // Accessible Match Emerald (5.22:1 with white)
  static const Color matchGreenSoft = Color(0xFFE6F7F5);

  static const Color livePulse = Color(0xFF15803D); // Accessible Live Pulse (5.02:1 with white)
  static const Color livePulseSoft = Color(0xFFDCFCE7);

  static const Color indigo = Color(0xFF4F46E5); // Spark / Opening Note (6.29:1 with white)
  static const Color indigoSoft = Color(0xFFEEF0FF);

  static const Color amber = Color(0xFFB45309);
  static const Color amberSoft = Color(0xFFFEF3C7);

  static const Color danger = Color(0xFFBE123C);

  // Curated warm editorial avatar gradients (all stops >= 5.0:1 contrast with white text)
  static const List<List<Color>> avatarGradients = [
    [Color(0xFFB43010), Color(0xFFCA3B18)], // Sunset Coral
    [Color(0xFF09635B), Color(0xFF0B756B)], // Match Emerald
    [Color(0xFF1D4AC2), Color(0xFF2356D4)], // Sky Cobalt
    [Color(0xFF562AD4), Color(0xFF6336E0)], // Dusk Iris
    [Color(0xFFA81E55), Color(0xFFC02863)], // Rose Berry
    [Color(0xFF8F4B06), Color(0xFFA15709)], // Golden Hour
    [Color(0xFF0A556A), Color(0xFF0C657D)], // Ocean Teal
  ];

  static const List<String> avatarPaletteHex = [
    '#F2542D',
    '#0D9488',
    '#3B6EF6',
    '#7C4DFF',
    '#E84C88',
    '#EA8C1E',
    '#0E7490',
  ];

  static const List<String> avatarPaletteNames = [
    'Sunset Coral',
    'Court Emerald',
    'Sky Cobalt',
    'Dusk Iris',
    'Rose Berry',
    'Golden Hour',
    'Ocean Teal',
  ];

  static List<Color> gradientForSeed(String seed, {String? preferredHex}) {
    if (preferredHex != null && preferredHex.startsWith('#')) {
      final lower = preferredHex.toLowerCase();
      if (lower == '#ff6b4a' || lower == '#ff5a36') {
        return avatarGradients[0];
      }
      if (lower == '#0f9b6c' || lower == '#2ee59d') {
        return avatarGradients[1];
      }
      final idx = avatarPaletteHex.indexWhere(
        (h) => h.toLowerCase() == lower,
      );
      if (idx >= 0) return avatarGradients[idx];
    }
    if (seed.isEmpty) return avatarGradients.first;
    final hash = seed.codeUnits.fold<int>(0, (acc, c) => acc + c);
    return avatarGradients[hash % avatarGradients.length];
  }

  static Color fromHex(String? hex, {Color fallback = brand}) {
    if (hex == null || hex.trim().isEmpty) return fallback;
    final clean = hex.trim().replaceFirst('#', '');
    if (clean.length == 6) {
      final parsed = int.tryParse('FF$clean', radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return fallback;
  }

  static List<BoxShadow> get cardShadow => const [
        BoxShadow(
          color: Color(0x0D0F172A),
          blurRadius: 24,
          offset: Offset(0, 8),
        ),
        BoxShadow(
          color: Color(0x060F172A),
          blurRadius: 6,
          offset: Offset(0, 2),
        ),
      ];

  static List<BoxShadow> get subtleShadow => const [
        BoxShadow(
          color: Color(0x0A0F172A),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ];
}

/// Theme-adaptive surface & text palette for seamless Light (#FAF9F6) and True Dark (#0F1115) rendering.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final bool isDark;
  final Color canvas;
  final Color card;
  final Color subtle;
  final Color warm;
  final Color hairline;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color brandSoft;
  final Color emeraldSoft;
  final Color liveSoft;
  final Color indigoSoft;
  final Color amberSoft;
  final Color dangerSoft;
  final Color brandOnSurface;
  final Color emeraldOnSurface;
  final Color liveOnSurface;
  final Color indigoOnSurface;
  final Color dangerOnSurface;

  const AppPalette({
    required this.isDark,
    required this.canvas,
    required this.card,
    required this.subtle,
    required this.warm,
    required this.hairline,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.brandSoft,
    required this.emeraldSoft,
    required this.liveSoft,
    required this.indigoSoft,
    required this.amberSoft,
    required this.dangerSoft,
    required this.brandOnSurface,
    required this.emeraldOnSurface,
    required this.liveOnSurface,
    required this.indigoOnSurface,
    required this.dangerOnSurface,
  });

  static const AppPalette light = AppPalette(
    isDark: false,
    canvas: AppColors.bgCanvas,
    card: AppColors.surface,
    subtle: AppColors.surfaceSubtle,
    warm: AppColors.surfaceWarm,
    hairline: AppColors.hairline,
    border: AppColors.border,
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textTertiary: AppColors.textTertiary,
    brandSoft: AppColors.brandSoft,
    emeraldSoft: AppColors.matchGreenSoft,
    liveSoft: AppColors.livePulseSoft,
    indigoSoft: AppColors.indigoSoft,
    amberSoft: AppColors.amberSoft,
    dangerSoft: Color(0xFFFFF1F2),
    brandOnSurface: Color(0xFFC83B17),
    emeraldOnSurface: Color(0xFF0B756C),
    liveOnSurface: Color(0xFF157A3C),
    indigoOnSurface: Color(0xFF4338CA),
    dangerOnSurface: Color(0xFFBE123C),
  );

  static const AppPalette dark = AppPalette(
    isDark: true,
    canvas: AppColors.darkCanvas,
    card: AppColors.darkSurface,
    subtle: AppColors.darkSurfaceSubtle,
    warm: AppColors.darkSurfaceWarm,
    hairline: AppColors.darkHairline,
    border: AppColors.darkBorder,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textTertiary: AppColors.darkTextTertiary,
    brandSoft: Color(0xFF2D1915),
    emeraldSoft: Color(0xFF112C2A),
    liveSoft: Color(0xFF122B1C),
    indigoSoft: Color(0xFF1D1E38),
    amberSoft: Color(0xFF2E2210),
    dangerSoft: Color(0xFF2D1620),
    brandOnSurface: Color(0xFFFF8566),
    emeraldOnSurface: Color(0xFF34D399),
    liveOnSurface: Color(0xFF4ADE80),
    indigoOnSurface: Color(0xFFA5B4FC),
    dangerOnSurface: Color(0xFFFDA4AF),
  );

  static AppPalette of(BuildContext context) {
    return Theme.of(context).extension<AppPalette>() ??
        (Theme.of(context).brightness == Brightness.dark ? dark : light);
  }

  List<BoxShadow> get cardShadow => isDark
      ? const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ]
      : AppColors.cardShadow;

  List<BoxShadow> get subtleShadow => isDark
      ? const [
          BoxShadow(
            color: Color(0x2E000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ]
      : AppColors.subtleShadow;

  @override
  AppPalette copyWith({
    bool? isDark,
    Color? canvas,
    Color? card,
    Color? subtle,
    Color? warm,
    Color? hairline,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? brandSoft,
    Color? emeraldSoft,
    Color? liveSoft,
    Color? indigoSoft,
    Color? amberSoft,
    Color? dangerSoft,
    Color? brandOnSurface,
    Color? emeraldOnSurface,
    Color? liveOnSurface,
    Color? indigoOnSurface,
    Color? dangerOnSurface,
  }) {
    return AppPalette(
      isDark: isDark ?? this.isDark,
      canvas: canvas ?? this.canvas,
      card: card ?? this.card,
      subtle: subtle ?? this.subtle,
      warm: warm ?? this.warm,
      hairline: hairline ?? this.hairline,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      brandSoft: brandSoft ?? this.brandSoft,
      emeraldSoft: emeraldSoft ?? this.emeraldSoft,
      liveSoft: liveSoft ?? this.liveSoft,
      indigoSoft: indigoSoft ?? this.indigoSoft,
      amberSoft: amberSoft ?? this.amberSoft,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      brandOnSurface: brandOnSurface ?? this.brandOnSurface,
      emeraldOnSurface: emeraldOnSurface ?? this.emeraldOnSurface,
      liveOnSurface: liveOnSurface ?? this.liveOnSurface,
      indigoOnSurface: indigoOnSurface ?? this.indigoOnSurface,
      dangerOnSurface: dangerOnSurface ?? this.dangerOnSurface,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      card: Color.lerp(card, other.card, t)!,
      subtle: Color.lerp(subtle, other.subtle, t)!,
      warm: Color.lerp(warm, other.warm, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      brandSoft: Color.lerp(brandSoft, other.brandSoft, t)!,
      emeraldSoft: Color.lerp(emeraldSoft, other.emeraldSoft, t)!,
      liveSoft: Color.lerp(liveSoft, other.liveSoft, t)!,
      indigoSoft: Color.lerp(indigoSoft, other.indigoSoft, t)!,
      amberSoft: Color.lerp(amberSoft, other.amberSoft, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      brandOnSurface: Color.lerp(brandOnSurface, other.brandOnSurface, t)!,
      emeraldOnSurface: Color.lerp(emeraldOnSurface, other.emeraldOnSurface, t)!,
      liveOnSurface: Color.lerp(liveOnSurface, other.liveOnSurface, t)!,
      indigoOnSurface: Color.lerp(indigoOnSurface, other.indigoOnSurface, t)!,
      dangerOnSurface: Color.lerp(dangerOnSurface, other.dangerOnSurface, t)!,
    );
  }
}

class AppTheme {
  static ThemeData get consumerLightTheme => _buildTheme(AppPalette.light);
  static ThemeData get consumerDarkTheme => _buildTheme(AppPalette.dark);

  // Kept for backward compatibility
  static ThemeData get darkTheme => consumerDarkTheme;

  static ThemeData _buildTheme(AppPalette p) {
    final base =
        p.isDark ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true);
    final scheme = p.isDark
        ? ColorScheme.dark(
            primary: AppColors.brand,
            secondary: AppColors.matchGreen,
            tertiary: AppColors.indigo,
            surface: p.card,
            onPrimary: Colors.white,
            onSurface: p.textPrimary,
          )
        : ColorScheme.light(
            primary: AppColors.brand,
            secondary: AppColors.matchGreen,
            tertiary: AppColors.indigo,
            surface: p.card,
            onPrimary: Colors.white,
            onSurface: p.textPrimary,
          );

    return base.copyWith(
      extensions: <ThemeExtension<dynamic>>[p],
      scaffoldBackgroundColor: p.canvas,
      colorScheme: scheme,
      cardColor: p.card,
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: p.card,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.card,
        surfaceTintColor: Colors.transparent,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.canvas,
        foregroundColor: p.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        systemOverlayStyle:
            p.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        titleTextStyle: TextStyle(
          color: p.textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: p.hairline,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.subtle,
        labelStyle: TextStyle(
          color: p.textSecondary,
          fontWeight: FontWeight.w500,
          fontSize: 14,
        ),
        hintStyle: TextStyle(
          color: p.textTertiary,
          fontWeight: FontWeight.w400,
          fontSize: 14.5,
        ),
        prefixIconColor: p.textSecondary,
        suffixIconColor: p.textSecondary,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.brand, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.3),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.6),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.brand,
          foregroundColor: Colors.white,
          minimumSize: const Size(88, 48),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.brand,
          foregroundColor: Colors.white,
          minimumSize: const Size(88, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.textPrimary,
          minimumSize: const Size(88, 48),
          side: BorderSide(color: p.border, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.brandOnSurface,
          minimumSize: const Size(64, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.isDark ? const Color(0xFF262B36) : AppColors.textPrimary,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
