import 'package:material_ui/material_ui.dart';

/// The app's colours, from the owner's redesign (docs/decisions/0013-app-redesign.md). The website has the
/// same set under the same names (internal/web/src/app.css @theme): change both.
class Palette {
  const Palette._(this.dark);
  factory Palette.of(Brightness b) => Palette._(b == Brightness.dark);
  final bool dark;

  Color get desk => dark ? const Color(0xff101310) : const Color(0xfff8f3e8); // around the page
  Color get paper =>
      dark ? const Color(0xff181c18) : const Color(0xfffffcf5); // the page; tajweed contrast was checked on it
  Color get ink => dark ? const Color(0xffece7da) : const Color(0xff252b25);

  /// A little darker than the design's #77766B, which is too pale to read as small text on the background (4.1:1).
  Color get soft => dark ? const Color(0xffb0b5a8) : const Color(0xff6b6a60);
  Color get line => dark ? const Color(0xff303630) : const Color(0xffe9e1cf);
  Color get control => dark ? const Color(0xff7d887d) : const Color(0xff8c7b5c);
  Color get raised => dark ? const Color(0xff222822) : const Color(0xfff1ead9);
  Color get brand => dark ? const Color(0xff6fd3b1) : const Color(0xff075640);
  Color get brandDeep => dark ? const Color(0xff0d2b22) : const Color(0xff064333);

  /// The light end of a header's gradation.
  Color get brandLight => dark ? const Color(0xff17513f) : const Color(0xff12805f);
  Color get onBrand => dark ? const Color(0xff06281d) : const Color(0xffffffff);

  /// Gold for text and signs. The design's own gold is [goldLine]: too pale for text on the light background.
  Color get gold => dark ? const Color(0xffd9b55a) : const Color(0xff8a6a1e);
  Color get goldLine => const Color(0xffc5a04b);

  /// The green tint behind the thing that matters now, as the next prayer.
  Color get tint => dark ? const Color(0xff1f3a2c) : const Color(0xffe0ebcf);
  Color get chosen => dark ? const Color(0xff2c291c) : const Color(0xfffbf4e2);

  ThemeData theme() {
    final b = dark ? Brightness.dark : Brightness.light;
    final scheme = ColorScheme(
      brightness: b,
      primary: brand,
      onPrimary: onBrand,
      primaryContainer: tint,
      onPrimaryContainer: ink,
      secondary: gold,
      onSecondary: dark ? const Color(0xff1d1b16) : Colors.white,
      secondaryContainer: raised,
      onSecondaryContainer: ink,
      tertiary: brandDeep,
      onTertiary: Colors.white,
      error: dark ? const Color(0xffffb4ab) : const Color(0xffb3261e),
      onError: dark ? const Color(0xff690005) : Colors.white,
      surface: desk,
      onSurface: ink,
      onSurfaceVariant: soft,
      surfaceContainerLowest: paper,
      surfaceContainerLow: paper,
      surfaceContainer: paper,
      surfaceContainerHigh: raised,
      surfaceContainerHighest: raised,
      outline: control,
      outlineVariant: line,
      surfaceTint: Colors.transparent,
    );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: desk,
      dividerColor: line,
      cardTheme: CardThemeData(
        color: paper,
        surfaceTintColor: Colors.transparent,
        elevation: dark ? 0 : 1.5,
        shadowColor: const Color(0x40252b25),
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: paper,
        surfaceTintColor: Colors.transparent,
        indicatorColor: tint,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? brand : soft),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? brand : soft,
          ),
        ),
      ),
      // Bars are deep green with white.
      appBarTheme: AppBarTheme(
        backgroundColor: brandDeep,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: Colors.white,
        unselectedLabelColor: Color(0xc0ffffff),
        indicatorColor: Colors.white,
        dividerColor: Colors.transparent,
      ),
      drawerTheme: DrawerThemeData(backgroundColor: paper, surfaceTintColor: Colors.transparent),
      navigationDrawerTheme: NavigationDrawerThemeData(backgroundColor: paper, surfaceTintColor: Colors.transparent),
      dialogTheme: DialogThemeData(backgroundColor: paper, surfaceTintColor: Colors.transparent),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: paper, surfaceTintColor: Colors.transparent),
      listTileTheme: ListTileThemeData(iconColor: soft),
    );
  }
}
