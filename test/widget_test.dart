import 'dart:io';

import 'package:alufab/data/app_database.dart';
import 'package:alufab/main.dart';
import 'package:alufab/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late AppDatabase db;
  late AppState state;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('alufab_ui_');
    db = AppDatabase(factory: databaseFactoryFfi, customPath: p.join(tempDir.path, 'ui.db'));
    state = AppState(db);
    await state.init();
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets('Home dashboard renders French defaults and switches to Arabic RTL', (tester) async {
    await tester.pumpWidget(AluFabApp(state: state));
    await tester.pumpAndSettle();

    expect(find.text('AluFab Pro'), findsOneWidget);
    expect(find.text('Nouveau projet'), findsOneWidget);
    expect(find.text('Portes'), findsOneWidget);
    expect(find.text('Fenêtres'), findsOneWidget);

    // Switch to Arabic (real SQLite I/O must run inside runAsync in widget tests)
    await tester.runAsync(() async {
      final ar = state.settings.copy()..language = 'ar';
      await state.updateSettings(ar);
    });
    await tester.pumpAndSettle();

    expect(find.text('مشروع جديد'), findsOneWidget);
    final dir = Directionality.of(tester.element(find.text('مشروع جديد')));
    expect(dir, TextDirection.rtl);
  });
}
