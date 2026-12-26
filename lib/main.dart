/// AluFab Pro — Mobile Aluminium Fabrication Calculator (Flutter + SQLite).
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'data/app_database.dart';
import 'screens/biometric_gate_screen.dart';
import 'screens/home_screen.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  final state = AppState(AppDatabase());
  await state.init();
  runApp(AluFabApp(state: state));
}

class AluFabApp extends StatelessWidget {
  final AppState state;
  const AluFabApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppState>.value(
      value: state,
      child: Consumer<AppState>(
        builder: (context, app, _) {
          final lang = app.settings.language;
          return MaterialApp(
            title: 'AluFab Pro',
            debugShowCheckedModeBanner: false,
            locale: app.locale,
            supportedLocales: const [Locale('fr'), Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: AppTheme.light(lang),
            darkTheme: AppTheme.dark(lang),
            themeMode: app.themeMode,
            home: !app.ready
                ? const Scaffold(body: Center(child: CircularProgressIndicator()))
                : (app.unlocked ? const HomeScreen() : const BiometricGateScreen()),
          );
        },
      ),
    );
  }
}
