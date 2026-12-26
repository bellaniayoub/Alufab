import 'dart:convert';
import 'dart:io';

import 'package:alufab/data/app_database.dart';
import 'package:alufab/engine/calculation_engine.dart';
import 'package:alufab/engine/cutting_optimizer.dart';
import 'package:alufab/engine/project_services.dart';
import 'package:alufab/models/models.dart';
import 'package:alufab/services/backup_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late AppDatabase db;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('alufab_test_');
    db = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: p.join(tempDir.path, 'test.db'),
    );
    await db.db;
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('seeds demo catalog, organisational series and demo projects', () async {
    final cat = await db.loadCatalog();
    expect(cat.series.length, greaterThanOrEqualTo(11));
    expect(cat.profiles.length, greaterThanOrEqualTo(14));
    expect(cat.models.length, greaterThanOrEqualTo(28));
    expect(cat.recipes.length, greaterThanOrEqualTo(25));
    expect(cat.recipes.every((r) => !r.approved), isTrue);

    final projects = await db.listProjects();
    expect(projects.length, 2);
    expect(projects.every((pr) => pr.isDemo), isTrue);

    final settings = await db.loadSettings();
    expect(settings.language, 'fr');
    expect(settings.currency, 'MAD');
  });

  test('inventory is NOT auto-deducted until confirmProduction is explicitly called', () async {
    final cat = await db.loadCatalog();
    final projects = await db.listProjects();
    final proj = projects.firstWhere((pr) => pr.reference == 'DEMO-001');
    final items = await db.getProjectItems(proj.id!);

    final calc = CalculationEngine(cat).calculate(items);
    final invBefore = await db.listInventory();
    final opt = ProjectOptimizer.optimize(
      pieces: calc.allPieces,
      catalog: cat,
      inventory: invBefore,
      settings: const OptimizerSettings(kerf: 4, trimStart: 10, trimEnd: 10, minReusable: 500, useStock: true),
    );

    // Calculating and optimizing alone must NOT change inventory!
    final invStillSame = await db.listInventory();
    expect(invStillSame.length, invBefore.length);
    expect(
      invStillSame.fold(0.0, (s, x) => s + x.quantity),
      invBefore.fold(0.0, (s, x) => s + x.quantity),
    );

    // Confirm production now deducts used stock and saves reusable offcuts.
    final res = await db.confirmProduction(
      project: proj,
      optimization: opt,
      saveReusableOffcuts: true,
    );
    expect(res.deductedCount, greaterThan(0));
    final updatedProj = await db.getProject(proj.id!);
    expect(updatedProj!.productionConfirmed, isTrue);
    expect(updatedProj.status, ProjectStatus.inProduction);
  });

  test('project CRUD, duplication, full JSON backup/restore and profile CSV roundtrip', () async {
    final pId = await db.saveProject(Project(name: 'Projet Test', customerName: 'M. Ali'));
    final dupId = await db.duplicateProject(pId);
    expect(dupId, isNot(pId));
    expect((await db.listProjects(query: 'Ali')).length, 2);

    // Full JSON backup & restore
    final backup = await db.exportFullJson();
    final jsonStr = jsonEncode(backup);
    await db.deleteProject(pId);
    expect((await db.getProject(pId)), isNull);

    await db.importFullJson(jsonDecode(jsonStr) as Map<String, dynamic>);
    expect((await db.getProject(pId))?.name, 'Projet Test');

    // CSV export & import profiles
    final cat = await db.loadCatalog();
    final csv = BackupService.profilesToCsv(cat.profiles.values.take(3).toList(), cat.series);
    final countBefore = cat.profiles.length;
    final imp = await BackupService.importProfilesCsv(db, csv);
    expect(imp.imported, 3);
    expect((await db.loadCatalog()).profiles.length, countBefore + 3);
  });
}
