import 'package:material_ui/material_ui.dart';

/// The website's colours (internal/web/src/app.css @theme), so the app and the site look like one thing.
/// Light and dark, in the same order as the CSS light-dark() pairs.
class Palette {
  const Palette._(this.dark);
  factory Palette.of(Brightness b) => Palette._(b == Brightness.dark);
  final bool dark;

  Color get desk => dark ? const Color(0xff101310) : const Color(0xfff5eee0); // around the page
  Color get paper =>
      dark ? const Color(0xff181c18) : const Color(0xfffffcf5); // the page; tajweed contrast was checked on it
  Color get ink => dark ? const Color(0xffece7da) : const Color(0xff1d1b16);
  Color get soft => dark ? const Color(0xffb0b5a8) : const Color(0xff5d5546);
  Color get line => dark ? const Color(0xff303630) : const Color(0xffe6dcc8);
  Color get control => dark ? const Color(0xff7d887d) : const Color(0xff8c7b5c);
  Color get raised => dark ? const Color(0xff222822) : const Color(0xfff3ebda);
  Color get brand => dark ? const Color(0xff6fd3b1) : const Color(0xff0b6b4f);
  Color get brandDeep => dark ? const Color(0xff0d2b22) : const Color(0xff064e3b);
  Color get onBrand => dark ? const Color(0xff06281d) : const Color(0xffffffff);
  Color get gold => dark ? const Color(0xffd9b55a) : const Color(0xff9a7421);
  Color get chosen => dark ? const Color(0xff2c291c) : const Color(0xfffbf4e2);

  ThemeData theme() {
    final b = dark ? Brightness.dark : Brightness.light;
    final scheme = ColorScheme(
      brightness: b,
      primary: brand,
      onPrimary: onBrand,
      primaryContainer: chosen,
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
      // Bars are the website's deep green with white, as its header is.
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
