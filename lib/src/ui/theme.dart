import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppColors {
  static const primary = Color(0xFF19C65E);
  static const primaryDark = Color(0xFF42D99A);
  static const lightBg = Color(0xFFFAFFFE);
  static const lightBorder = Color(0xFFEDF5F1);
  static const darkBg = Color(0xFF111B21);
  static const darkChrome = Color(0xFF121A17);
  static const darkCard = Color(0xFF1A2730);
  static const darkBorder = Color(0xFF2A3942);
}

ThemeData buildAppTheme(ColorScheme scheme, {bool dark = false}) {
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: 'FiraCode',
    scaffoldBackgroundColor: dark ? AppColors.darkBg : AppColors.lightBg,
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? AppColors.darkCard : Colors.white,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: dark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
        borderRadius: BorderRadius.circular(6),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
      side: BorderSide.none,
      labelStyle: TextStyle(
        fontFamily: 'FiraCode',
        color: dark ? AppColors.primaryDark : AppColors.primary,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(4)),
      isDense: true,
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        fixedSize: const Size.square(40),
        minimumSize: const Size.square(40),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
    ),
    appBarTheme: AppBarTheme(
      toolbarHeight: 48,
      centerTitle: false,
      backgroundColor: dark ? AppColors.darkChrome : Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: Border(
        bottom: BorderSide(
          color: dark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 56,
      backgroundColor: dark ? AppColors.darkChrome : Colors.white,
      indicatorColor: scheme.primary.withValues(alpha: .16),
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(fontSize: 9, fontWeight: FontWeight.w700),
      ),
      iconTheme: const WidgetStatePropertyAll(IconThemeData(size: 20)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? AppColors.darkChrome : Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
    ),
  );
}

class AppIconSync {
  static const _channel = MethodChannel('binarycoffee/app_icon');
  static bool? _lastDark;

  static Future<void> setDarkIcon(bool dark) async {
    if (_lastDark == dark) return;
    _lastDark = dark;
    try {
      await _channel.invokeMethod<void>('setDarkIcon', {'dark': dark});
    } catch (_) {}
  }
}
