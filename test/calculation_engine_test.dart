import 'package:alufab/data/demo_catalog.dart';
import 'package:alufab/engine/calculation_engine.dart';
import 'package:alufab/engine/catalog_snapshot.dart';
import 'package:alufab/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

CatalogSnapshot _demoSnapshot() {
  final c = DemoCatalog.build();
  return CatalogSnapshot(
    series: c.series,
    profiles: c.profiles,
    glassTypes: c.glassTypes,
    gaskets: c.gaskets,
    accessories: c.accessories,
    models: c.models,
    recipes: c.recipes,
  );
}

void main() {
  late CatalogSnapshot snap;
  late CalculationEngine engine;

  setUp(() {
    snap = _demoSnapshot();
    engine = CalculationEngine(snap);
  });

  int modelId(String code) => snap.models.values.firstWhere((m) => m.code == code).id!;

  group('Cutting length, glass, gasket & accessory accuracy', () {
    test('double-leaf hinged window calculates exact cuts, glass, gaskets and accessories', () {
      // W=1200, H=1500, N=2, Q=2
      // Demo hinged params: FRW=50, SOV=8, MGAP=4, GDW=90, GDH=90, BDD=80
      // OW = 1200 - 100 = 1100; OH = 1500 - 100 = 1400
      // SW = (1100 + 16 - 4)/2 = 556; SH = 1400 + 16 = 1416
      // Glass = (556 - 90) x (1416 - 90) = 466 x 1326, qty = 2*2 = 4
      final item = ProjectItem(
        productModelId: modelId('win_double'),
        seriesId: DemoCatalog.hingedSeriesId,
        width: 1200,
        height: 1500,
        quantity: 2,
        panels: 2,
        glassTypeId: 1, // 4mm, 120 MAD/m2, 10 kg/m2
        colour: 'Blanc RAL 9016',
      );
      final calc = engine.calculate([item]);
      expect(calc.hasErrors, isFalse);

      final res = calc.items.single;
      expect(res.variables['SW'], closeTo(556, 1e-6));
      expect(res.variables['SH'], closeTo(1416, 1e-6));

      // Frame cuts: 1200 x 4, 1500 x 4
      final frameW = calc.cutList.firstWhere((r) => r.lineLabel == 'Dormant horizontal');
      expect(frameW.length, 1200);
      expect(frameW.qty, 4);
      expect(frameW.angleA, 45);

      // Sash cuts: 556 x 8, 1416 x 8
      final sashW = calc.cutList.firstWhere((r) => r.lineLabel == 'Ouvrant horizontal');
      expect(sashW.length, 556);
      expect(sashW.qty, 8);
      final sashH = calc.cutList.firstWhere((r) => r.lineLabel == 'Ouvrant vertical');
      expect(sashH.length, 1416);
      expect(sashH.qty, 8);

      // Glass
      final gl = calc.glassList.single;
      expect(gl.width, 466);
      expect(gl.height, 1326);
      expect(gl.qty, 4);
      expect(gl.area, closeTo(466 * 1326 / 1e6 * 4, 1e-6));
      expect(gl.weight, closeTo(gl.area * 10, 1e-6));
      expect(gl.cost, closeTo(gl.area * 120, 1e-6));

      // Gaskets: glazing rubber = 4*(466+1326)*2 * Q(2) = 28672 mm = 28.672 m net, +5% waste
      final glazingGasket = calc.gaskets.firstWhere((g) => g.reference == 'DEMO-JV01');
      expect(glazingGasket.netMetres, closeTo(28.672, 1e-6));
      expect(glazingGasket.totalMetres, closeTo(28.672 * 1.05, 1e-6));
      expect(glazingGasket.cost, closeTo(28.672 * 1.05 * 4, 1e-6));

      // Accessories: SH=1416 <= 1600 and single pane weight < 40kg => 2 hinges/sash * 2 sashes * 2 qty = 8
      final hinges = calc.accessories.firstWhere((a) => a.reference == 'DEMO-PAU');
      expect(hinges.qty, 8);
    });

    test('manual glass clearance adjustment modifies glass dimensions', () {
      final item = ProjectItem(
        productModelId: modelId('win_single'),
        seriesId: DemoCatalog.hingedSeriesId,
        width: 800,
        height: 1000,
        quantity: 1,
        panels: 1,
        glassTypeId: 1,
        glassAdjustW: -4,
        glassAdjustH: 2,
      );
      final calc = engine.calculate([item]);
      expect(calc.hasErrors, isFalse);
      // OW=700, OH=900, SW=716, SH=916 -> raw glass 626 x 826 -> adjusted 622 x 828
      final g = calc.glassList.single;
      expect(g.width, 622);
      expect(g.height, 828);
    });

    test('heavy/tall door triggers 3 hinges per leaf automatically', () {
      final item = ProjectItem(
        productModelId: modelId('door_single'),
        seriesId: DemoCatalog.hingedSeriesId,
        width: 950,
        height: 2100,
        quantity: 1,
        panels: 1,
        glassTypeId: 3, // double glazing
      );
      final calc = engine.calculate([item]);
      expect(calc.hasErrors, isFalse);
      final hinges = calc.accessories.firstWhere((a) => a.reference == 'DEMO-PAU');
      expect(hinges.qty, 3);
      // Door has lock, cylinder and door handle
      expect(calc.accessories.any((a) => a.reference == 'DEMO-SER' && a.qty == 1), isTrue);
      expect(calc.accessories.any((a) => a.reference == 'DEMO-CYL' && a.qty == 1), isTrue);
    });

    test('sliding window 3 panels calculates exact sash width, interlocks and rollers', () {
      // W=1800, H=1200, N=3, K=3
      // Demo sliding: FDW=50, FDH=60, OVL=30, SGW=70, SGH=90
      // SW = (1800 - 50 + 2*30) / 3 = 1810 / 3 = 603.333... -> rounded 603.3
      // SH = 1200 - 60 = 1140
      final item = ProjectItem(
        productModelId: modelId('win_sliding3'),
        seriesId: DemoCatalog.slidingSeriesId,
        width: 1800,
        height: 1200,
        quantity: 1,
        panels: 3,
        tracks: 3,
        glassTypeId: 1,
      );
      final calc = engine.calculate([item]);
      expect(calc.hasErrors, isFalse);
      final rail = calc.cutList.firstWhere((r) => r.lineLabel == 'Traverse vantail');
      expect(rail.length, closeTo(603.3, 0.05));
      expect(rail.qty, 6);
      final rollers = calc.accessories.firstWhere((a) => a.reference == 'DEMO-ROU');
      expect(rollers.qty, 6); // 2 per panel * 3
    });

    test('kitchen cabinet calculates structure, doors, back panel and shelves', () {
      // W=800, H=700, D=320, ND=2, S=2, C=2
      final item = ProjectItem(
        productModelId: modelId('cab_custom'),
        seriesId: DemoCatalog.cabinetSeriesId,
        width: 800,
        height: 700,
        depth: 320,
        quantity: 1,
        doors: 2,
        shelves: 2,
        compartments: 2,
        glassTypeId: 8,
        backPanelTypeId: 10,
        shelfMaterialId: 9,
      );
      final calc = engine.calculate([item]);
      expect(calc.hasErrors, isFalse);
      // 3 distinct filling items: door panels (qty 2), back panel (qty 1), shelves (2*2 = 4)
      expect(calc.glassList.length, 3);
      final shelves = calc.items.single.glass.firstWhere((g) => g.lineLabel == 'Étagère');
      expect(shelves.qty, 4);
      final shelfSupports = calc.accessories.firstWhere((a) => a.reference == 'DEMO-TAQ');
      expect(shelfSupports.qty, 16); // 4 * 2 * 2
    });
  });

  group('Validation & Error Prevention', () {
    test('rejects invalid / zero / negative dimensions', () {
      final bad = ProjectItem(
        productModelId: modelId('win_single'),
        seriesId: DemoCatalog.hingedSeriesId,
        width: 0,
        height: -500,
        quantity: 0,
        panels: 1,
        glassTypeId: 1,
      );
      final calc = engine.calculate([bad]);
      expect(calc.hasErrors, isTrue);
      expect(calc.errors.where((e) => e.code == Msg.invalidDimension).length, greaterThanOrEqualTo(3));
    });

    test('prevents negative cutting or glass lengths when dimensions are too small', () {
      final tiny = ProjectItem(
        productModelId: modelId('win_single'),
        seriesId: DemoCatalog.hingedSeriesId,
        width: 120, // OW = 20, SW = 36, glass = 36 - 90 = -54!
        height: 120,
        quantity: 1,
        panels: 1,
        glassTypeId: 1,
      );
      final calc = engine.calculate([tiny]);
      expect(calc.hasErrors, isTrue);
      expect(calc.errors.any((e) => e.code == Msg.glassInvalid || e.code == Msg.nonPositiveLength), isTrue);
    });

    test('reports missing deduction parameter without inventing a value', () {
      final customSeries = ProfileSeries(
        id: 99,
        name: 'Série 45 Test',
        params: [
          SeriesParam(key: 'FRW', value: null, label: 'Missing deduction'),
        ],
      );
      final p = Profile(id: 999, seriesId: 99, reference: 'S45-D01', name: 'Dormant');
      final r = Recipe(
        id: 999,
        productModelId: modelId('win_single'),
        seriesId: 99,
        name: 'Test',
        profileLines: [ProfileLine(label: 'Traverse', profileId: 999, lengthFormula: 'W - 2*FRW', qtyFormula: '2')],
      );
      final customSnap = CatalogSnapshot(
        series: [customSeries],
        profiles: [p],
        glassTypes: snap.glassTypes.values.toList(),
        gaskets: const [],
        accessories: const [],
        models: snap.models.values.toList(),
        recipes: [r],
      );
      final customEng = CalculationEngine(customSnap);
      final calc = customEng.calculate([
        ProjectItem(productModelId: modelId('win_single'), seriesId: 99, width: 1000, height: 1000),
      ]);
      expect(calc.hasErrors, isTrue);
      expect(calc.errors.any((e) => e.code == Msg.missingDeduction), isTrue);
    });

    test('flags piece longer than standard bar length as an error', () {
      final huge = ProjectItem(
        productModelId: modelId('win_fixed'),
        seriesId: DemoCatalog.hingedSeriesId,
        width: 6500, // bar length is 6000 mm
        height: 1200,
        quantity: 1,
        panels: 1,
        glassTypeId: 1,
      );
      final calc = engine.calculate([huge]);
      expect(calc.hasErrors, isTrue);
      expect(calc.errors.any((e) => e.code == Msg.pieceTooLong), isTrue);
    });

    test('flags unapproved demo recipes with clear warnings', () {
      final item = ProjectItem(
        productModelId: modelId('win_single'),
        seriesId: DemoCatalog.hingedSeriesId,
        width: 800,
        height: 1000,
        quantity: 1,
        panels: 1,
        glassTypeId: 1,
      );
      final calc = engine.calculate([item]);
      expect(calc.hasErrors, isFalse);
      expect(calc.warnings.any((w) => w.code == Msg.recipeNotApproved), isTrue);
      expect(calc.warnings.any((w) => w.code == Msg.demoData), isTrue);
    });
  });
}
