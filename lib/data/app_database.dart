/// Local SQLite database for AluFab (100% offline).
///
/// Tables:
///  - series, profiles, glass_types, gaskets, accessories, product_models, recipes
///  - projects, project_items
///  - inventory
///  - app_settings
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../engine/catalog_snapshot.dart';
import '../engine/cutting_optimizer.dart';
import '../engine/project_services.dart';
import '../models/models.dart';
import 'demo_catalog.dart';

class AppDatabase {
  static const int schemaVersion = 1;
  static const String defaultFileName = 'alufab.db';

  final DatabaseFactory? factory;
  final String? customPath;
  Database? _db;

  AppDatabase({this.factory, this.customPath});

  Future<String> resolveDbPath() async {
    if (customPath != null) return customPath!;
    final dir = await (factory ?? databaseFactory).getDatabasesPath();
    return p.join(dir, defaultFileName);
  }

  Future<Database> get db async {
    if (_db != null && _db!.isOpen) return _db!;
    final path = await resolveDbPath();
    final f = factory ?? databaseFactory;
    _db = await f.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (d) async {
          await d.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
      ),
    );
    return _db!;
  }

  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
  }

  Future<void> _onCreate(Database d, int version) async {
    await d.execute('''
      CREATE TABLE series (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        manufacturer TEXT NOT NULL DEFAULT '',
        kind TEXT NOT NULL DEFAULT 'mixed',
        notes TEXT NOT NULL DEFAULT '',
        is_demo INTEGER NOT NULL DEFAULT 0,
        params TEXT NOT NULL DEFAULT '[]'
      )
    ''');
    await d.execute('''
      CREATE TABLE profiles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        series_id INTEGER NOT NULL REFERENCES series(id) ON DELETE CASCADE,
        reference TEXT NOT NULL,
        name TEXT NOT NULL,
        manufacturer TEXT NOT NULL DEFAULT '',
        category TEXT NOT NULL DEFAULT 'frame',
        image_path TEXT,
        bar_length REAL NOT NULL DEFAULT 6000,
        weight_per_m REAL,
        price_per_m REAL,
        price_per_bar REAL,
        cut_angle REAL NOT NULL DEFAULT 45,
        assembly_allowance REAL,
        glass_deduction REAL,
        compatible_accessories TEXT NOT NULL DEFAULT '',
        compatible_gaskets TEXT NOT NULL DEFAULT '',
        colours TEXT NOT NULL DEFAULT '[]',
        verified INTEGER NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT '',
        is_demo INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await d.execute('CREATE INDEX idx_profiles_series ON profiles(series_id)');
    await d.execute('''
      CREATE TABLE glass_types (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        kind TEXT NOT NULL DEFAULT 'single',
        thickness REAL NOT NULL DEFAULT 4,
        composition TEXT NOT NULL DEFAULT '',
        price_per_m2 REAL NOT NULL DEFAULT 0,
        weight_per_m2 REAL NOT NULL DEFAULT 0,
        is_demo INTEGER NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT ''
      )
    ''');
    await d.execute('''
      CREATE TABLE gaskets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        reference TEXT NOT NULL,
        name TEXT NOT NULL,
        type TEXT NOT NULL DEFAULT 'glazing',
        compatible_profiles TEXT NOT NULL DEFAULT '',
        price_per_m REAL NOT NULL DEFAULT 0,
        waste_percent REAL NOT NULL DEFAULT 5,
        roll_length REAL,
        is_demo INTEGER NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT ''
      )
    ''');
    await d.execute('''
      CREATE TABLE accessories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        reference TEXT NOT NULL,
        name TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'other',
        image_path TEXT,
        unit_price REAL NOT NULL DEFAULT 0,
        unit TEXT NOT NULL DEFAULT 'pcs',
        compatibility TEXT NOT NULL DEFAULT '',
        is_demo INTEGER NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT ''
      )
    ''');
    await d.execute('''
      CREATE TABLE product_models (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        code TEXT NOT NULL UNIQUE,
        category TEXT NOT NULL,
        drawing_type TEXT NOT NULL,
        name_fr TEXT NOT NULL,
        name_en TEXT NOT NULL DEFAULT '',
        name_ar TEXT NOT NULL DEFAULT '',
        defaults TEXT NOT NULL DEFAULT '{}',
        flags TEXT NOT NULL DEFAULT '{}',
        extra_params TEXT NOT NULL DEFAULT '[]',
        built_in INTEGER NOT NULL DEFAULT 1
      )
    ''');
    await d.execute('''
      CREATE TABLE recipes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_model_id INTEGER NOT NULL REFERENCES product_models(id) ON DELETE CASCADE,
        series_id INTEGER NOT NULL REFERENCES series(id) ON DELETE CASCADE,
        name TEXT NOT NULL,
        variables TEXT NOT NULL DEFAULT '[]',
        profile_lines TEXT NOT NULL DEFAULT '[]',
        glass_lines TEXT NOT NULL DEFAULT '[]',
        gasket_lines TEXT NOT NULL DEFAULT '[]',
        accessory_lines TEXT NOT NULL DEFAULT '[]',
        approved INTEGER NOT NULL DEFAULT 0,
        approved_by TEXT NOT NULL DEFAULT '',
        approved_at TEXT,
        notes TEXT NOT NULL DEFAULT '',
        is_demo INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await d.execute('CREATE INDEX idx_recipes_pair ON recipes(product_model_id, series_id)');
    await d.execute('''
      CREATE TABLE projects (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        reference TEXT NOT NULL DEFAULT '',
        name TEXT NOT NULL,
        customer_name TEXT NOT NULL DEFAULT '',
        customer_phone TEXT NOT NULL DEFAULT '',
        customer_address TEXT NOT NULL DEFAULT '',
        customer_email TEXT NOT NULL DEFAULT '',
        status TEXT NOT NULL DEFAULT 'draft',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        costs TEXT NOT NULL DEFAULT '{}',
        quotation_number TEXT NOT NULL DEFAULT '',
        quotation_date TEXT,
        production_confirmed INTEGER NOT NULL DEFAULT 0,
        is_demo INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await d.execute('''
      CREATE TABLE project_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
        product_model_id INTEGER NOT NULL REFERENCES product_models(id),
        series_id INTEGER REFERENCES series(id) ON DELETE SET NULL,
        label TEXT NOT NULL DEFAULT '',
        width REAL NOT NULL,
        height REAL NOT NULL,
        depth REAL NOT NULL DEFAULT 0,
        quantity INTEGER NOT NULL DEFAULT 1,
        panels INTEGER NOT NULL DEFAULT 1,
        tracks INTEGER NOT NULL DEFAULT 0,
        opening_direction TEXT NOT NULL DEFAULT 'left',
        frame_type TEXT NOT NULL DEFAULT 'standard',
        glass_type_id INTEGER REFERENCES glass_types(id) ON DELETE SET NULL,
        glass_thickness REAL,
        colour TEXT NOT NULL DEFAULT '',
        finish TEXT NOT NULL DEFAULT '',
        shelves INTEGER NOT NULL DEFAULT 0,
        compartments INTEGER NOT NULL DEFAULT 1,
        doors INTEGER NOT NULL DEFAULT 0,
        back_panel_type_id INTEGER REFERENCES glass_types(id) ON DELETE SET NULL,
        shelf_material_id INTEGER REFERENCES glass_types(id) ON DELETE SET NULL,
        glass_adjust_w REAL NOT NULL DEFAULT 0,
        glass_adjust_h REAL NOT NULL DEFAULT 0,
        extra TEXT NOT NULL DEFAULT '{}',
        options TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await d.execute('CREATE INDEX idx_items_project ON project_items(project_id)');
    await d.execute('''
      CREATE TABLE inventory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        reference TEXT NOT NULL,
        ref_id INTEGER,
        name TEXT NOT NULL DEFAULT '',
        colour TEXT NOT NULL DEFAULT '',
        finish TEXT NOT NULL DEFAULT '',
        length REAL NOT NULL DEFAULT 0,
        width REAL NOT NULL DEFAULT 0,
        height REAL NOT NULL DEFAULT 0,
        quantity REAL NOT NULL DEFAULT 0,
        unit_price REAL NOT NULL DEFAULT 0,
        location TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        source_project_id INTEGER,
        created_at TEXT NOT NULL
      )
    ''');
    await d.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await _seedDemo(d);
  }

  Future<void> _seedDemo(Database d) async {
    final demo = DemoCatalog.build();
    final batch = d.batch();
    for (final s in demo.series) {
      batch.insert('series', s.toMap());
    }
    for (final pr in demo.profiles) {
      batch.insert('profiles', pr.toMap());
    }
    for (final g in demo.glassTypes) {
      batch.insert('glass_types', g.toMap());
    }
    for (final gk in demo.gaskets) {
      batch.insert('gaskets', gk.toMap());
    }
    for (final a in demo.accessories) {
      batch.insert('accessories', a.toMap());
    }
    for (final m in demo.models) {
      batch.insert('product_models', m.toMap());
    }
    for (final r in demo.recipes) {
      batch.insert('recipes', r.toMap());
    }
    await batch.commit(noResult: true);

    for (final (proj, items) in demoProjects(demo)) {
      final pid = await d.insert('projects', proj.toMap()..remove('id'));
      for (var i = 0; i < items.length; i++) {
        final it = items[i]
          ..projectId = pid
          ..sortOrder = i;
        await d.insert('project_items', it.toMap()..remove('id'));
      }
    }

    // Seed a couple of example workshop stock items (clearly marked DEMO).
    final demoStock = [
      StockItem(
        type: StockType.bar,
        reference: 'DEMO-B-D01',
        refId: 1,
        name: 'Dormant (DEMO)',
        colour: defaultColours[0],
        finish: defaultFinishes[0],
        length: 6000,
        quantity: 3,
        unitPrice: 450,
        location: 'Rack A1',
        notes: 'Stock de démonstration',
      ),
      StockItem(
        type: StockType.offcut,
        reference: 'DEMO-B-O01',
        refId: 2,
        name: 'Ouvrant (DEMO)',
        colour: defaultColours[0],
        finish: defaultFinishes[0],
        length: 2400,
        quantity: 2,
        unitPrice: 204,
        location: 'Chutes B2',
        notes: 'Chute réutilisable de démonstration',
      ),
    ];
    for (final s in demoStock) {
      await d.insert('inventory', s.toMap()..remove('id'));
    }

    await d.insert(
      'app_settings',
      {'key': 'workshop', 'value': jsonEncode(WorkshopSettings().toJson())},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------------
  // Catalog Snapshot
  // ---------------------------------------------------------------------------

  Future<CatalogSnapshot> loadCatalog() async {
    final d = await db;
    final seriesRows = await d.query('series', orderBy: 'is_demo ASC, name ASC');
    final profileRows = await d.query('profiles', orderBy: 'reference ASC');
    final glassRows = await d.query('glass_types', orderBy: 'name ASC');
    final gasketRows = await d.query('gaskets', orderBy: 'reference ASC');
    final accRows = await d.query('accessories', orderBy: 'category ASC, name ASC');
    final modelRows = await d.query('product_models', orderBy: 'id ASC');
    final recipeRows = await d.query('recipes', orderBy: 'approved DESC, id ASC');

    return CatalogSnapshot(
      series: seriesRows.map(ProfileSeries.fromMap).toList(),
      profiles: profileRows.map(Profile.fromMap).toList(),
      glassTypes: glassRows.map(GlassType.fromMap).toList(),
      gaskets: gasketRows.map(Gasket.fromMap).toList(),
      accessories: accRows.map(Accessory.fromMap).toList(),
      models: modelRows.map(ProductModel.fromMap).toList(),
      recipes: recipeRows.map(Recipe.fromMap).toList(),
    );
  }

  // ---------------------------------------------------------------------------
  // Settings
  // ---------------------------------------------------------------------------

  Future<WorkshopSettings> loadSettings() async {
    final d = await db;
    final rows = await d.query('app_settings', where: 'key = ?', whereArgs: ['workshop']);
    if (rows.isEmpty) return WorkshopSettings();
    final raw = rows.first['value'] as String;
    return WorkshopSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveSettings(WorkshopSettings settings) async {
    final d = await db;
    await d.insert(
      'app_settings',
      {'key': 'workshop', 'value': jsonEncode(settings.toJson())},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------------
  // Series CRUD
  // ---------------------------------------------------------------------------

  Future<int> saveSeries(ProfileSeries s) async {
    final d = await db;
    final map = s.toMap();
    if (s.id == null) {
      map.remove('id');
      return d.insert('series', map);
    }
    await d.update('series', map, where: 'id = ?', whereArgs: [s.id]);
    return s.id!;
  }

  Future<void> deleteSeries(int id) async {
    final d = await db;
    await d.delete('series', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // Profiles CRUD
  // ---------------------------------------------------------------------------

  Future<int> saveProfile(Profile pr) async {
    final d = await db;
    final map = pr.toMap();
    if (pr.id == null) {
      map.remove('id');
      return d.insert('profiles', map);
    }
    await d.update('profiles', map, where: 'id = ?', whereArgs: [pr.id]);
    return pr.id!;
  }

  Future<int> duplicateProfile(Profile pr) async {
    final copy = pr.copy()
      ..id = null
      ..reference = '${pr.reference}-COP'
      ..name = '${pr.name} (copie)'
      ..isDemo = false;
    return saveProfile(copy);
  }

  Future<void> deleteProfile(int id) async {
    final d = await db;
    await d.delete('profiles', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // Glass, Gaskets, Accessories, Product Models CRUD
  // ---------------------------------------------------------------------------

  Future<int> saveGlassType(GlassType g) async {
    final d = await db;
    final map = g.toMap();
    if (g.id == null) {
      map.remove('id');
      return d.insert('glass_types', map);
    }
    await d.update('glass_types', map, where: 'id = ?', whereArgs: [g.id]);
    return g.id!;
  }

  Future<void> deleteGlassType(int id) async {
    final d = await db;
    await d.delete('glass_types', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> saveGasket(Gasket g) async {
    final d = await db;
    final map = g.toMap();
    if (g.id == null) {
      map.remove('id');
      return d.insert('gaskets', map);
    }
    await d.update('gaskets', map, where: 'id = ?', whereArgs: [g.id]);
    return g.id!;
  }

  Future<void> deleteGasket(int id) async {
    final d = await db;
    await d.delete('gaskets', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> saveAccessory(Accessory a) async {
    final d = await db;
    final map = a.toMap();
    if (a.id == null) {
      map.remove('id');
      return d.insert('accessories', map);
    }
    await d.update('accessories', map, where: 'id = ?', whereArgs: [a.id]);
    return a.id!;
  }

  Future<void> deleteAccessory(int id) async {
    final d = await db;
    await d.delete('accessories', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> saveProductModel(ProductModel m) async {
    final d = await db;
    final map = m.toMap();
    if (m.id == null) {
      map.remove('id');
      return d.insert('product_models', map);
    }
    await d.update('product_models', map, where: 'id = ?', whereArgs: [m.id]);
    return m.id!;
  }

  // ---------------------------------------------------------------------------
  // Recipes CRUD
  // ---------------------------------------------------------------------------

  Future<int> saveRecipe(Recipe r) async {
    final d = await db;
    final map = r.toMap();
    if (r.id == null) {
      map.remove('id');
      return d.insert('recipes', map);
    }
    await d.update('recipes', map, where: 'id = ?', whereArgs: [r.id]);
    return r.id!;
  }

  Future<int> duplicateRecipe(Recipe r, {int? targetSeriesId, int? targetModelId}) async {
    final copy = r.copy()
      ..id = null
      ..seriesId = targetSeriesId ?? r.seriesId
      ..productModelId = targetModelId ?? r.productModelId
      ..name = '${r.name} (copie)'
      ..approved = false
      ..approvedBy = ''
      ..approvedAt = null
      ..isDemo = false;
    return saveRecipe(copy);
  }

  Future<void> deleteRecipe(int id) async {
    final d = await db;
    await d.delete('recipes', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // Projects & Items CRUD
  // ---------------------------------------------------------------------------

  Future<List<Project>> listProjects({String? query, ProjectStatus? status}) async {
    final d = await db;
    final where = <String>[];
    final args = <Object?>[];
    if (status != null) {
      where.add('status = ?');
      args.add(status.name);
    }
    if (query != null && query.trim().isNotEmpty) {
      final q = '%${query.trim()}%';
      where.add('(name LIKE ? OR reference LIKE ? OR customer_name LIKE ? OR quotation_number LIKE ?)');
      args.addAll([q, q, q, q]);
    }
    final rows = await d.query(
      'projects',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'updated_at DESC, id DESC',
    );
    return rows.map(Project.fromMap).toList();
  }

  Future<Project?> getProject(int id) async {
    final d = await db;
    final rows = await d.query('projects', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Project.fromMap(rows.first);
  }

  Future<List<ProjectItem>> getProjectItems(int projectId) async {
    final d = await db;
    final rows = await d.query(
      'project_items',
      where: 'project_id = ?',
      whereArgs: [projectId],
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map(ProjectItem.fromMap).toList();
  }

  Future<int> saveProject(Project proj) async {
    final d = await db;
    proj.updatedAt = DateTime.now();
    if (proj.reference.trim().isEmpty) {
      final y = proj.createdAt.year;
      final cnt = Sqflite.firstIntValue(await d.rawQuery('SELECT COUNT(*) FROM projects')) ?? 0;
      proj.reference = 'PRJ-$y-${(cnt + 1).toString().padLeft(3, '0')}';
    }
    final map = proj.toMap();
    if (proj.id == null) {
      map.remove('id');
      return d.insert('projects', map);
    }
    await d.update('projects', map, where: 'id = ?', whereArgs: [proj.id]);
    return proj.id!;
  }

  Future<int> saveProjectItem(ProjectItem item) async {
    final d = await db;
    final map = item.toMap();
    int id;
    if (item.id == null) {
      map.remove('id');
      id = await d.insert('project_items', map);
    } else {
      await d.update('project_items', map, where: 'id = ?', whereArgs: [item.id]);
      id = item.id!;
    }
    await d.update(
      'projects',
      {'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [item.projectId],
    );
    return id;
  }

  Future<void> deleteProjectItem(int id, int projectId) async {
    final d = await db;
    await d.delete('project_items', where: 'id = ?', whereArgs: [id]);
    await d.update(
      'projects',
      {'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [projectId],
    );
  }

  Future<int> duplicateProject(int projectId) async {
    final proj = await getProject(projectId);
    if (proj == null) throw StateError('Project $projectId not found');
    final items = await getProjectItems(projectId);
    final now = DateTime.now();
    final copy = Project(
      reference: '',
      name: '${proj.name} (copie)',
      customerName: proj.customerName,
      customerPhone: proj.customerPhone,
      customerAddress: proj.customerAddress,
      customerEmail: proj.customerEmail,
      status: ProjectStatus.draft,
      createdAt: now,
      updatedAt: now,
      notes: proj.notes,
      costs: proj.costs.copy(),
      productionConfirmed: false,
      isDemo: false,
    );
    final newId = await saveProject(copy);
    for (var i = 0; i < items.length; i++) {
      final it = items[i].copy()
        ..id = null
        ..projectId = newId
        ..sortOrder = i;
      await saveProjectItem(it);
    }
    return newId;
  }

  Future<void> deleteProject(int id) async {
    final d = await db;
    await d.delete('projects', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // Inventory CRUD & Production Confirmation
  // ---------------------------------------------------------------------------

  Future<List<StockItem>> listInventory({StockType? type}) async {
    final d = await db;
    final rows = await d.query(
      'inventory',
      where: type == null ? null : 'type = ?',
      whereArgs: type == null ? null : [type.name],
      orderBy: 'type ASC, reference ASC, length DESC',
    );
    return rows.map(StockItem.fromMap).toList();
  }

  Future<int> saveStockItem(StockItem s) async {
    final d = await db;
    final map = s.toMap();
    if (s.id == null) {
      map.remove('id');
      return d.insert('inventory', map);
    }
    await d.update('inventory', map, where: 'id = ?', whereArgs: [s.id]);
    return s.id!;
  }

  Future<void> deleteStockItem(int id) async {
    final d = await db;
    await d.delete('inventory', where: 'id = ?', whereArgs: [id]);
  }

  /// Explicitly confirms production for a project:
  ///   1. Deducts consumed stock bars/offcuts from inventory (only when called!).
  ///   2. Optionally saves reusable offcuts produced by the cutting plan.
  ///   3. Marks the project as `productionConfirmed = true` and `inProduction`.
  Future<({int deductedCount, int savedOffcuts})> confirmProduction({
    required Project project,
    required OptimizationResult optimization,
    bool saveReusableOffcuts = true,
  }) async {
    final d = await db;
    var deducted = 0;
    var saved = 0;

    await d.transaction((txn) async {
      // 1. Deduct used stock items (grouped by stockItemId).
      final usedById = <int, int>{};
      for (final g in optimization.groups) {
        for (final b in g.bars) {
          if (b.stockItemId != null && (b.source == BarSource.stockBar || b.source == BarSource.offcut)) {
            usedById[b.stockItemId!] = (usedById[b.stockItemId!] ?? 0) + 1;
          }
        }
      }
      for (final entry in usedById.entries) {
        final rows = await txn.query('inventory', where: 'id = ?', whereArgs: [entry.key]);
        if (rows.isEmpty) continue;
        final current = StockItem.fromMap(rows.first);
        final nextQty = current.quantity - entry.value;
        if (nextQty <= 0.0001) {
          await txn.delete('inventory', where: 'id = ?', whereArgs: [entry.key]);
        } else {
          await txn.update('inventory', {'quantity': nextQty}, where: 'id = ?', whereArgs: [entry.key]);
        }
        deducted += entry.value;
      }

      // 2. Save reusable offcuts.
      if (saveReusableOffcuts) {
        for (final g in optimization.groups) {
          final profId = int.tryParse(g.key.split('|').first);
          for (final b in g.bars) {
            if (!b.remainingReusable) continue;
            final offcut = StockItem(
              type: StockType.offcut,
              reference: g.reference,
              refId: profId,
              name: g.name,
              colour: g.colour,
              finish: g.finish,
              length: b.remaining,
              quantity: 1,
              unitPrice: (g.pricePerM ?? 0) * b.remaining / 1000,
              notes: 'Chute issue de ${project.reference}',
              sourceProjectId: project.id,
            );
            await txn.insert('inventory', offcut.toMap()..remove('id'));
            saved++;
          }
        }
      }

      // 3. Mark project confirmed.
      if (project.id != null) {
        await txn.update(
          'projects',
          {
            'production_confirmed': 1,
            'status': ProjectStatus.inProduction.name,
            'updated_at': DateTime.now().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [project.id],
        );
      }
    });

    return (deductedCount: deducted, savedOffcuts: saved);
  }

  /// Removes all seeded demo records (projects, recipes, profiles, demo series).
  Future<void> clearDemoData() async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.delete('projects', where: 'is_demo = 1');
      await txn.delete('recipes', where: 'is_demo = 1');
      await txn.delete('profiles', where: 'is_demo = 1');
      await txn.delete('series', where: 'is_demo = 1');
    });
  }

  // ---------------------------------------------------------------------------
  // Raw Backup / Restore helpers
  // ---------------------------------------------------------------------------

  Future<File> backupSqliteFile(String targetPath) async {
    final src = await resolveDbPath();
    // Flush WAL/journal by closing temporarily or copying cleanly.
    await close();
    final copied = await File(src).copy(targetPath);
    await db; // reopen
    return copied;
  }

  Future<void> restoreSqliteFile(String sourcePath) async {
    final srcFile = File(sourcePath);
    if (!await srcFile.exists()) {
      throw FileSystemException('Backup file not found', sourcePath);
    }
    final dest = await resolveDbPath();
    await close();
    await srcFile.copy(dest);
    await db; // reopen and verify
  }

  /// Exports full database tables as a JSON-serializable map.
  Future<Map<String, dynamic>> exportFullJson() async {
    final d = await db;
    Future<List<Map<String, Object?>>> all(String table) => d.query(table);
    return {
      'format': 'alufab-backup',
      'version': schemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'series': await all('series'),
      'profiles': await all('profiles'),
      'glass_types': await all('glass_types'),
      'gaskets': await all('gaskets'),
      'accessories': await all('accessories'),
      'product_models': await all('product_models'),
      'recipes': await all('recipes'),
      'projects': await all('projects'),
      'project_items': await all('project_items'),
      'inventory': await all('inventory'),
      'app_settings': await all('app_settings'),
    };
  }

  /// Replaces the database contents from an exported full JSON backup.
  Future<void> importFullJson(Map<String, dynamic> data) async {
    if (data['format'] != 'alufab-backup') {
      throw const FormatException('Invalid AluFab backup file');
    }
    final d = await db;
    await d.transaction((txn) async {
      await txn.execute('PRAGMA foreign_keys = OFF');
      const tables = [
        'project_items',
        'projects',
        'recipes',
        'profiles',
        'series',
        'glass_types',
        'gaskets',
        'accessories',
        'product_models',
        'inventory',
        'app_settings',
      ];
      for (final t in tables) {
        await txn.delete(t);
      }
      const insertOrder = [
        'series',
        'profiles',
        'glass_types',
        'gaskets',
        'accessories',
        'product_models',
        'recipes',
        'projects',
        'project_items',
        'inventory',
        'app_settings',
      ];
      for (final t in insertOrder) {
        final rows = data[t];
        if (rows is List) {
          for (final r in rows) {
            if (r is Map) {
              await txn.insert(t, Map<String, Object?>.from(r),
                  conflictAlgorithm: ConflictAlgorithm.replace);
            }
          }
        }
      }
      await txn.execute('PRAGMA foreign_keys = ON');
    });
  }
}
