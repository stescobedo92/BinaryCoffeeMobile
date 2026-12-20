import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'src/services/audio_setup.dart';
import 'src/state/app_controller.dart';
import 'src/ui/app_text.dart';
import 'src/ui/home_screen.dart';
import 'src/ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  await setUpAudio();
  runApp(BinaryCoffeeApp(controller: AppController()..init()));
}

class BinaryCoffeeApp extends StatelessWidget {
  const BinaryCoffeeApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final lightScheme = ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.light,
        );
        final darkScheme = ColorScheme.fromSeed(
          seedColor: AppColors.primaryDark,
          brightness: Brightness.dark,
        );
        unawaited(AppIconSync.setDarkIcon(controller.darkMode));
        return MaterialApp(
          title: 'Binary Coffee',
          debugShowCheckedModeBanner: false,
          themeMode: controller.darkMode ? ThemeMode.dark : ThemeMode.light,
          theme: buildAppTheme(lightScheme),
          darkTheme: buildAppTheme(darkScheme, dark: true),
          builder: (context, child) => TextScope(
            text: AppText(controller.languageCode),
            child: child ?? const SizedBox.shrink(),
          ),
          // Links are handled by HomeScreen: the address is never a route, so
          // the app always starts with that screen and only with that one.
          onGenerateInitialRoutes: (_) => [_home()],
          onGenerateRoute: (_) => _home(),
        );
      },
    );
  }

  Route<void> _home() => MaterialPageRoute(
    settings: const RouteSettings(name: '/'),
    builder: (_) => HomeScreen(controller: controller),
  );
}
