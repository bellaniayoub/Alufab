/// Central application state backed by SQLite.
library;

import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../engine/calc_models.dart';
import '../engine/calculation_engine.dart';
import '../engine/catalog_snapshot.dart';
import '../engine/cutting_optimizer.dart';
import '../engine/project_services.dart';
import '../models/models.dart';

class AppState extends ChangeNotifier {
  final AppDatabase database;

  CatalogSnapshot? _catalog;
  WorkshopSettings _settings = WorkshopSettings();
  List<Project> _projects = [];
  List<StockItem> _inventory = [];
  bool _ready = false;
  bool _unlocked = true;

  AppState(this.database);

  bool get ready => _ready;
  bool get unlocked => _unlocked;
  CatalogSnapshot get catalog => _catalog!;
  WorkshopSettings get settings => _settings;
  List<Project> get projects => _projects;
  List<StockItem> get inventory => _inventory;

  ThemeMode get themeMode {
    switch (_settings.themeMode) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Locale get locale => Locale(_settings.language);

  bool get hasDemoSeries => _catalog?.series.values.any((s) => s.isDemo) ?? false;

  Future<void> init() async {
    await reloadAll();
    _unlocked = !_settings.biometricLock;
    _ready = true;
    notifyListeners();
  }

  void setUnlocked(bool value) {
    _unlocked = value;
    notifyListeners();
  }

  Future<void> reloadAll() async {
    _catalog = await database.loadCatalog();
    _settings = await database.loadSettings();
    _projects = await database.listProjects();
    _inventory = await database.listInventory();
    notifyListeners();
  }

  Future<void> updateSettings(WorkshopSettings s) async {
    _settings = s;
    await database.saveSettings(s);
    notifyListeners();
  }

  Future<String> generateQuotationNumber() async {
    final now = DateTime.now();
    final seq = _settings.nextQuotationSeq;
    final numStr = 'DEV-${now.year}-${seq.toString().padLeft(4, '0')}';
    final next = _settings.copy()..nextQuotationSeq = seq + 1;
    await updateSettings(next);
    return numStr;
  }

  // ---------------------------------------------------------------------------
  // Calculations
  // ---------------------------------------------------------------------------

  CalculationEngine get engine => CalculationEngine(catalog);

  ProjectCalculation calculateItems(List<ProjectItem> items) => engine.calculate(items);

  OptimizationResult optimizePieces(
    List<CutPiece> pieces, {
    OptimizerSettings? overrideSettings,
    double? barLengthOverride,
  }) =>
      ProjectOptimizer.optimize(
        pieces: pieces,
        catalog: catalog,
        settings: overrideSettings ?? _settings.optimizerSettings,
        inventory: _inventory,
        barLengthOverride: barLengthOverride,
      );

  CostBreakdown computeCost(
    ProjectCalculation calc,
    CostSettings costSettings, {
    OptimizationResult? optimization,
    ProfileCostBasis? basisOverride,
  }) =>
      CostEngine.compute(
        calc: calc,
        settings: costSettings,
        optimization: optimization,
        basis: basisOverride ?? _settings.costBasis,
      );

  // ---------------------------------------------------------------------------
  // Mutations (all immediately persisted locally)
  // ---------------------------------------------------------------------------

  Future<int> saveSeries(ProfileSeries s) async {
    final id = await database.saveSeries(s);
    _catalog = await database.loadCatalog();
    notifyListeners();
    return id;
  }

  Future<void> deleteSeries(int id) async {
    await database.deleteSeries(id);
    _catalog = await database.loadCatalog();
    notifyListeners();
  }

  Future<int> saveProfile(Profile p) async {
    final id = await database.saveProfile(p);
    _catalog = await database.loadCatalog();
    notifyListeners();
    return id;
  }

  Future<int> duplicateProfile(Profile p) async {
    final id = await database.duplicateProfile(p);
    _catalog = await database.loadCatalog();
    notifyListeners();
    return id;
  }

  Future<void> deleteProfile(int id) async {
    await database.deleteProfile(id);
    _catalog = await database.loadCatalog();
    notifyListeners();
  }

  Future<int> saveGlassType(GlassType g) async {
    final id = await database.saveGlassType(g);
    _catalog = await database.loadCatalog();
    notifyListeners();
    return id;
  }

  Future<void> deleteGlassType(int id) async {
    await database.deleteGlassType(id);
    _catalog = await database.loadCatalog();
    notifyListeners();
  }

  Future<int> saveGasket(Gasket g) async {
    final id = await database.saveGasket(g);
    _catalog = await database.loadCatalog();
    notifyListeners();
    return id;
  }

  Future<void> deleteGasket(int id) async {
    await database.deleteGasket(id);
    _catalog = await database.loadCatalog();
    notifyListeners();
  }

  Future<int> saveAccessory(Accessory a) async {
    final id = await database.saveAccessory(a);
    _catalog = await database.loadCatalog();
    notifyListeners();
    return id;
  }

  Future<void> deleteAccessory(int id) async {
    await database.deleteAccessory(id);
    _catalog = await database.loadCatalog();
    notifyListeners();
  }

  Future<int> saveRecipe(Recipe r) async {
    final id = await database.saveRecipe(r);
    _catalog = await database.loadCatalog();
    notifyListeners();
    return id;
  }

  Future<int> duplicateRecipe(Recipe r, {int? targetSeriesId, int? targetModelId}) async {
    final id = await database.duplicateRecipe(r,
        targetSeriesId: targetSeriesId, targetModelId: targetModelId);
    _catalog = await database.loadCatalog();
    notifyListeners();
    return id;
  }

  Future<void> deleteRecipe(int id) async {
    await database.deleteRecipe(id);
    _catalog = await database.loadCatalog();
    notifyListeners();
  }

  Future<int> saveProject(Project p) async {
    final id = await database.saveProject(p);
    _projects = await database.listProjects();
    notifyListeners();
    return id;
  }

  Future<int> duplicateProject(int projectId) async {
    final id = await database.duplicateProject(projectId);
    _projects = await database.listProjects();
    notifyListeners();
    return id;
  }

  Future<void> deleteProject(int id) async {
    await database.deleteProject(id);
    _projects = await database.listProjects();
    notifyListeners();
  }

  Future<int> saveProjectItem(ProjectItem item) async {
    final id = await database.saveProjectItem(item);
    _projects = await database.listProjects();
    notifyListeners();
    return id;
  }

  Future<void> deleteProjectItem(int id, int projectId) async {
    await database.deleteProjectItem(id, projectId);
    _projects = await database.listProjects();
    notifyListeners();
  }

  Future<int> saveStockItem(StockItem s) async {
    final id = await database.saveStockItem(s);
    _inventory = await database.listInventory();
    notifyListeners();
    return id;
  }

  Future<void> deleteStockItem(int id) async {
    await database.deleteStockItem(id);
    _inventory = await database.listInventory();
    notifyListeners();
  }

  Future<({int deductedCount, int savedOffcuts})> confirmProduction({
    required Project project,
    required OptimizationResult optimization,
    bool saveReusableOffcuts = true,
  }) async {
    final res = await database.confirmProduction(
      project: project,
      optimization: optimization,
      saveReusableOffcuts: saveReusableOffcuts,
    );
    _projects = await database.listProjects();
    _inventory = await database.listInventory();
    notifyListeners();
    return res;
  }

  Future<void> clearDemoData() async {
    await database.clearDemoData();
    await reloadAll();
  }
}
