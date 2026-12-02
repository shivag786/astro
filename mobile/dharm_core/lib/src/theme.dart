import 'package:flutter/material.dart';

import 'motion.dart';
import 'remote_fonts.dart';

/// Astrovani palette: midnight-blue night sky, temple gold and saffron orange on warm ivory.
/// The brand colours (primary, accent, header) can be changed in Admin → App Settings → App appearance;
/// [AppColors.apply] sets them before the first screen is built.
class AppColors {
  // Brand (set from the admin theme)
  static Color orange = const Color(0xFFF97316);
  static Color orangeDark = const Color(0xFFE2580B);
  static Color orangeLight = const Color(0xFFFFB067);
  static Color night = const Color(0xFF0D1033);
  static Color nightMid = const Color(0xFF1B1856);
  static Color purple = const Color(0xFF3A2A8C);
  static const violet = Color(0xFF7C5CFC);
  static Color gold = const Color(0xFFF2B544);
  static Color goldLight = const Color(0xFFFCE6B0);
  static Color goldDeep = const Color(0xFFC98A1B);
  static const blue = Color(0xFF3B5BDB);

  // Neutrals
  static const bg = Color(0xFFFBF8F4);
  static const cream = Color(0xFFFFF7EE);
  static const soft = Color(0xFFFFF0E2);
  static const line = Color(0xFFEFE7DC);
  static const ink = Color(0xFF1B1A33);
  static const muted = Color(0xFF6F6C82);

  // Status
  static const green = Color(0xFF1F9D55);
  static const online = Color(0xFF22A35A);
  static const danger = Color(0xFFE5484D);
  static const live = Color(0xFFE5484D);
  static const info = Color(0xFF2F6FEB);

  // Legacy aliases (DharmSetu screens)
  static Color get saffron => orange;
  static Color get saffronDark => orangeDark;
  static Color get saffronLight => orangeLight;
  static Color get maroon => purple;
  static Color get brown => night;
  static Color get primary => orange;
  static Color get primaryDark => orangeDark;

  /// Buttons, highlights
  static LinearGradient get heroGradient => LinearGradient(
        colors: _customPrimary ? [_mix(orange, Colors.white, .14), orange, orangeDark] : const [Color(0xFFFF8F2B), Color(0xFFF97316), Color(0xFFEA5B0C)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  /// Night sky (headers, splash, call screens)
  static LinearGradient get nightGradient => LinearGradient(
        colors: _customHeader
            ? [_mix(night, const Color(0xFF6A4CFF), .22), _mix(night, Colors.white, .04), _mix(night, Colors.black, .12)]
            : const [Color(0xFF231B63), Color(0xFF141245), Color(0xFF0B0D2C)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );

  /// Kept for older screens: now a night sky with a warm horizon.
  static LinearGradient get sunsetGradient => LinearGradient(
        colors: _customHeader
            ? [_mix(night, const Color(0xFF6A4CFF), .22), _mix(night, Colors.white, .03), _mix(night, const Color(0xFF8A3A4A), .25)]
            : const [Color(0xFF231B63), Color(0xFF15124A), Color(0xFF3A1F3A)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );

  static LinearGradient get royalGradient => LinearGradient(
        colors: _customHeader ? [_mix(night, const Color(0xFF6A4CFF), .26), nightMid, night] : const [Color(0xFF2A2172), Color(0xFF17144C), Color(0xFF0D1033)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  static LinearGradient get goldGradient => LinearGradient(colors: [goldLight, gold, goldDeep]);

  static const darkFade = LinearGradient(
    colors: [Colors.transparent, Color(0xD90B0D2C)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static List<BoxShadow> get softShadow => [
        BoxShadow(color: const Color(0xFF1B1856).withAlpha(14), blurRadius: 20, offset: const Offset(0, 8)),
      ];

  static List<BoxShadow> get glow => [
        BoxShadow(color: orange.withAlpha(70), blurRadius: 18, offset: const Offset(0, 8)),
      ];

  /// Applies the admin theme: {primary, accent, header} as "#RRGGBB". Missing or invalid values keep the defaults.
  static bool _customPrimary = false;
  static bool _customHeader = false;

  static void apply(Map<String, dynamic> theme) {
    final p = parseHex(theme['primary']);
    _customPrimary = p != null && p != const Color(0xFFF97316);
    if (p != null && _customPrimary) {
      orange = p;
      orangeDark = _mix(p, Colors.black, .12);
      orangeLight = _mix(p, Colors.white, .35);
    }
    final a = parseHex(theme['accent']);
    if (a != null) {
      gold = a;
      goldLight = _mix(a, Colors.white, .62);
      goldDeep = _mix(a, Colors.black, .2);
    }
    final h = parseHex(theme['header']);
    _customHeader = h != null && h != const Color(0xFF0D1033);
    if (h != null && _customHeader) {
      night = h;
      nightMid = _mix(h, const Color(0xFF6A4CFF), .14);
      purple = _mix(h, const Color(0xFF6A4CFF), .45);
    }
  }

  static Color? parseHex(dynamic v) {
    final m = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(v?.toString().trim() ?? '');
    return m == null ? null : Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
  }

  static Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
}

/// Bundled premium fonts (work offline): Poppins (English + Hindi), Hind Vadodara (Gujarati),
/// Playfair Display (elegant headings). Another Google Font chosen in admin is downloaded once,
/// cached on the phone and used from then on (see [AppFonts.apply]).
class AppFonts {
  static const bundledBody = 'packages/dharm_core/Poppins';
  static const bundledDisplay = 'packages/dharm_core/PlayfairDisplay';
  static const gujarati = 'packages/dharm_core/HindVadodara';
  static const fallback = [gujarati];

  static String body = bundledBody;
  static String display = bundledDisplay;

  /// Text size multiplier set in admin (0.85 – 1.3).
  static double scale = 1;

  /// Applies {font_body, font_heading, font_scale}. Fonts that are not bundled are loaded in the background;
  /// [onLoaded] is called when one finishes so the app can rebuild with it.
  static void apply(Map<String, dynamic> theme, {VoidCallback? onLoaded}) {
    final s = double.tryParse(theme['font_scale']?.toString() ?? '');
    scale = s == null ? 1 : s.clamp(.85, 1.3);
    _use(theme['font_body']?.toString(), 'Poppins', bundledBody, (f) => body = f, onLoaded);
    _use(theme['font_heading']?.toString(), 'Playfair Display', bundledDisplay, (f) => display = f, onLoaded);
  }

  static void _use(String? name, String bundledName, String bundled, void Function(String) set, VoidCallback? onLoaded) {
    name = name?.trim() ?? '';
    if (name.isEmpty || name.toLowerCase() == bundledName.toLowerCase()) {
      set(bundled);
      return;
    }
    RemoteFonts.load(name).then((family) {
      if (family == null) return; // offline / unknown font: keep the current one
      set(family);
      onLoaded?.call();
    });
  }
}

/// Widest the app content gets; tablets / landscape show it centred instead of stretching phone layouts.
const double kMaxContentWidth = 640;

/// MaterialApp.builder for both apps:
/// - applies the admin text size on top of the phone's own text size, kept between 0.85× and 1.35×
///   so very large system fonts cannot break cards, buttons and tab bars;
/// - on wide screens centres the app in a phone-width column (layouts stay correct on tablets).
Widget scaledText(BuildContext context, Widget? child) {
  if (child == null) return const SizedBox();
  final mq = MediaQuery.of(context);
  final textScale = (mq.textScaler.scale(1) * AppFonts.scale).clamp(.85, 1.35);
  var data = mq.copyWith(textScaler: TextScaler.linear(textScale));
  final wide = mq.size.width > kMaxContentWidth + 80;
  if (wide) data = data.copyWith(size: Size(kMaxContentWidth, mq.size.height));
  Widget app = MediaQuery(data: data, child: child);
  if (wide) {
    app = ColoredBox(
      color: AppColors.night,
      child: Center(
        child: Container(
          width: kMaxContentWidth,
          decoration: BoxDecoration(boxShadow: [BoxShadow(color: Colors.black.withAlpha(90), blurRadius: 40)]),
          child: ClipRect(child: app),
        ),
      ),
    );
  }
  return app;
}

class AppText {
  /// Elegant serif for brand / hero titles (falls back to Poppins for Hindi/Gujarati).
  static TextStyle display({double size = 28, Color color = AppColors.ink, double weight = 700, double? height}) => TextStyle(
        fontFamily: AppFonts.display,
        fontFamilyFallback: [AppFonts.body, AppFonts.gujarati],
        fontSize: size,
        fontWeight: FontWeight.w600, // used by the Hindi/Gujarati fallback fonts
        color: color,
        height: height,
        fontVariations: [FontVariation('wght', weight)],
        letterSpacing: .1,
      );

  static TextStyle get sectionTitle => display(size: 19, weight: 700);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.orange,
    primary: AppColors.orange,
    secondary: AppColors.gold,
    surface: Colors.white,
    onSurface: AppColors.ink,
  );
  final border = OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.line));
  const buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14)));

  const base = TextTheme(
    displaySmall: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: AppColors.ink, letterSpacing: -.5),
    headlineMedium: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: AppColors.ink, letterSpacing: -.4),
    headlineSmall: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.ink, letterSpacing: -.3),
    titleLarge: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.ink, letterSpacing: -.2),
    titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.ink),
    titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.ink),
    bodyLarge: TextStyle(fontSize: 15.5, height: 1.5, color: AppColors.ink),
    bodyMedium: TextStyle(fontSize: 14, height: 1.45, color: AppColors.ink),
    bodySmall: TextStyle(fontSize: 12.5, height: 1.4, color: AppColors.muted),
    labelLarge: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, letterSpacing: .2),
    labelMedium: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
    labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: .2),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: AppFonts.body,
    fontFamilyFallback: AppFonts.fallback,
    textTheme: base,
    scaffoldBackgroundColor: AppColors.bg,
    splashFactory: InkSparkle.splashFactory,
    pageTransitionsTheme: premiumPageTransitions,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      surfaceTintColor: AppColors.bg,
      titleTextStyle: TextStyle(
          fontFamily: AppFonts.body, fontFamilyFallback: AppFonts.fallback, color: AppColors.ink, fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -.2),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      labelStyle: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w500),
      hintStyle: const TextStyle(color: Color(0xFFA9A6B6), fontWeight: FontWeight.w400),
      prefixIconColor: AppColors.muted,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(borderSide: BorderSide(color: AppColors.orange, width: 1.6)),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.orange,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: buttonShape,
        textStyle: TextStyle(fontFamily: AppFonts.body, fontFamilyFallback: AppFonts.fallback, fontSize: 15.5, fontWeight: FontWeight.w600, letterSpacing: .2),
        elevation: 0,
        shadowColor: AppColors.orange.withAlpha(90),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.orange,
        minimumSize: const Size.fromHeight(50),
        side: BorderSide(color: AppColors.orange, width: 1.3),
        shape: buttonShape,
        textStyle: TextStyle(fontFamily: AppFonts.body, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w600, letterSpacing: .2),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.orange,
        textStyle: TextStyle(fontFamily: AppFonts.body, fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: AppColors.orange,
      side: const BorderSide(color: AppColors.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelStyle: const TextStyle(fontWeight: FontWeight.w500, color: AppColors.ink, fontSize: 13),
      secondaryLabelStyle: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 13),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: AppColors.soft,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: AppFonts.body,
          fontFamilyFallback: AppFonts.fallback,
          fontSize: 11.5,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? AppColors.orange : AppColors.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? AppColors.orange : AppColors.muted),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: AppColors.orange,
      unselectedLabelColor: AppColors.muted,
      indicatorColor: AppColors.orange,
      dividerColor: AppColors.line,
      labelStyle: TextStyle(fontFamily: AppFonts.body, fontWeight: FontWeight.w600, fontSize: 13.5),
      unselectedLabelStyle: TextStyle(fontFamily: AppFonts.body, fontWeight: FontWeight.w500, fontSize: 13.5),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.orange : Colors.transparent),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      side: const BorderSide(color: Color(0xFFC9C4D4), width: 1.4),
    ),
    radioTheme: RadioThemeData(fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.orange : const Color(0xFFC9C4D4))),
    dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      contentTextStyle: TextStyle(fontFamily: AppFonts.body, fontFamilyFallback: AppFonts.fallback, color: Colors.white),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: AppColors.orange),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.online : const Color(0xFFD9D4E3)),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}
