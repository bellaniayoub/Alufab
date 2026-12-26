import 'package:alufab/data/demo_catalog.dart';
import 'package:alufab/engine/calc_models.dart';
import 'package:alufab/engine/calculation_engine.dart';
import 'package:alufab/engine/catalog_snapshot.dart';
import 'package:alufab/engine/cutting_optimizer.dart';
import 'package:alufab/engine/project_services.dart';
import 'package:alufab/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CuttingOptimizer (1D Cutting Stock)', () {
    test('packs optimal number of bars and accounts for kerf and end trims', () {
      // Bar 6000 mm, trim 10+10 => usable 5980 mm, kerf 4 mm.
      // 4 pieces of 1490 mm => 4*1490 + 3*4 = 5960 + 12 = 5972 <= 5980 => fits in 1 bar!
      final plan = CuttingOptimizer.optimizeGroup(
        key: 'D01',
        reference: 'D01',
        barLength: 6000,
        pieces: const [CutRequest(1490, 4, 'Frame')],
        settings: const OptimizerSettings(kerf: 4, trimStart: 10, trimEnd: 10, minReusable: 500),
      );
      expect(plan.newBars, 1);
      expect(plan.bars.single.cuts.length, 4);
      expect(plan.bars.single.trimLoss, 20);
      // Remaining = 5980 - 5960 - 16 (4 kerfs) = 4 mm (since remaining >= kerf)
      expect(plan.bars.single.remaining, closeTo(4, 0.01));
    });

    test('triggers extra bar when kerf pushes pieces past usable length', () {
      // Usable = 5980 mm; 4 * 1495 = 5980 with 0 kerf, but with 4mm kerf -> 5980 + 12 = 5992 > 5980 => 2 bars!
      final plan = CuttingOptimizer.optimizeGroup(
        key: 'D01',
        reference: 'D01',
        barLength: 6000,
        pieces: const [CutRequest(1495, 4)],
        settings: const OptimizerSettings(kerf: 4, trimStart: 10, trimEnd: 10),
      );
      expect(plan.newBars, 2);
    });

    test('max-fill outperforms greedy on classic bin-packing instance', () {
      // Bar 6000 (0 trim, 0 kerf): pieces 3100, 2900, 3000, 3000 => exactly 2 bars (3100+2900 & 3000+3000)
      final plan = CuttingOptimizer.optimizeGroup(
        key: 'OPT',
        reference: 'OPT',
        barLength: 6000,
        pieces: const [
          CutRequest(3100, 1),
          CutRequest(3000, 2),
          CutRequest(2900, 1),
        ],
        settings: const OptimizerSettings(kerf: 0, trimStart: 0, trimEnd: 0),
      );
      expect(plan.newBars, 2);
      expect(plan.waste, closeTo(0, 1e-6));
    });

    test('uses existing workshop offcuts before purchasing new bars', () {
      final plan = CuttingOptimizer.optimizeGroup(
        key: 'O01',
        reference: 'O01',
        barLength: 6000,
        pieces: const [CutRequest(1200, 2)],
        stock: const [StockPiece(stockItemId: 42, length: 2600, quantity: 1, isOffcut: true)],
        settings: const OptimizerSettings(kerf: 4, trimStart: 10, trimEnd: 10, useStock: true),
      );
      expect(plan.newBars, 0);
      expect(plan.offcutsUsed, 1);
      expect(plan.bars.single.stockItemId, 42);
    });

    test('marks leftover >= minReusable as reusable offcut and excludes it from waste', () {
      final plan = CuttingOptimizer.optimizeGroup(
        key: 'O02',
        reference: 'O02',
        barLength: 6000,
        pieces: const [CutRequest(2000, 2)],
        settings: const OptimizerSettings(kerf: 4, trimStart: 10, trimEnd: 10, minReusable: 500),
      );
      final bar = plan.bars.single;
      // 6000 - 20 trim - 4000 pieces - 8 kerf = 1972 mm reusable!
      expect(bar.remaining, closeTo(1972, 0.01));
      expect(bar.remainingReusable, isTrue);
      expect(bar.waste, closeTo(28, 0.01)); // only trim + kerf, NOT reusable offcut
      expect(plan.reusableRemaining, closeTo(1972, 0.01));
    });

    test('never combines different profile references, colours or finishes', () {
      final c = DemoCatalog.build();
      final snap = CatalogSnapshot(
        series: c.series,
        profiles: c.profiles,
        glassTypes: c.glassTypes,
        gaskets: c.gaskets,
        accessories: c.accessories,
        models: c.models,
        recipes: c.recipes,
      );
      final pieces = [
        const CutPiece(
          itemIndex: 0,
          itemLabel: 'A',
          lineLabel: 'Dormant',
          profileId: 1,
          reference: 'DEMO-B-D01',
          profileName: 'Dormant',
          category: ProfileCategory.frame,
          colour: 'Blanc RAL 9016',
          finish: 'Laqué mat',
          length: 1200,
          qty: 2,
          angleA: 45,
          angleB: 45,
          weightPerM: 1.1,
          pricePerM: 75,
          barLength: 6000,
        ),
        const CutPiece(
          itemIndex: 1,
          itemLabel: 'B',
          lineLabel: 'Dormant',
          profileId: 1,
          reference: 'DEMO-B-D01',
          profileName: 'Dormant',
          category: ProfileCategory.frame,
          colour: 'Gris anthracite RAL 7016',
          finish: 'Laqué mat',
          length: 1200,
          qty: 2,
          angleA: 45,
          angleB: 45,
          weightPerM: 1.1,
          pricePerM: 75,
          barLength: 6000,
        ),
        const CutPiece(
          itemIndex: 2,
          itemLabel: 'C',
          lineLabel: 'Dormant',
          profileId: 1,
          reference: 'DEMO-B-D01',
          profileName: 'Dormant',
          category: ProfileCategory.frame,
          colour: 'Blanc RAL 9016',
          finish: 'Anodisé',
          length: 1200,
          qty: 2,
          angleA: 45,
          angleB: 45,
          weightPerM: 1.1,
          pricePerM: 75,
          barLength: 6000,
        ),
      ];
      final opt = ProjectOptimizer.optimize(pieces: pieces, catalog: snap);
      expect(opt.groups.length, 3);
      expect(opt.totalNewBars, 3);
    });

    test('supports custom bar lengths and flags pieces longer than usable bar as unplaced', () {
      final plan = CuttingOptimizer.optimizeGroup(
        key: 'CUSTOM',
        reference: 'CUSTOM',
        barLength: 3000,
        pieces: const [CutRequest(3100, 1), CutRequest(1200, 2)],
        settings: const OptimizerSettings(kerf: 4, trimStart: 10, trimEnd: 10),
      );
      expect(plan.unplaced.length, 1);
      expect(plan.unplaced.single.length, 3100);
      expect(plan.newBars, 1);
    });
  });

  group('CostEngine & Quotations', () {
    test('markup vs profit margin math is exact', () {
      // Markup 25% on 1000 => 1250
      expect(CostEngine.sellingPrice(1000, 25, PricingMode.markup), closeTo(1250, 1e-6));
      // Profit margin 25% on 1000 => 1000 / 0.75 = 1333.3333...
      expect(CostEngine.sellingPrice(1000, 25, PricingMode.margin), closeTo(1333.3333, 1e-3));
      expect(() => CostEngine.sellingPrice(1000, 100, PricingMode.margin), throwsArgumentError);
    });

    test('computes full manufacturing cost, discount, TVA and exact quote line apportionment', () {
      final c = DemoCatalog.build();
      final snap = CatalogSnapshot(
        series: c.series,
        profiles: c.profiles,
        glassTypes: c.glassTypes,
        gaskets: c.gaskets,
        accessories: c.accessories,
        models: c.models,
        recipes: c.recipes,
      );
      final eng = CalculationEngine(snap);
      final items = [
        ProjectItem(
          productModelId: snap.models.values.firstWhere((m) => m.code == 'win_double').id!,
          seriesId: DemoCatalog.hingedSeriesId,
          width: 1200,
          height: 1200,
          quantity: 2,
          panels: 2,
          glassTypeId: 1,
        ),
        ProjectItem(
          productModelId: snap.models.values.firstWhere((m) => m.code == 'door_single').id!,
          seriesId: DemoCatalog.hingedSeriesId,
          width: 900,
          height: 2100,
          quantity: 1,
          panels: 1,
          glassTypeId: 3,
        ),
      ];
      final calc = eng.calculate(items);
      final opt = ProjectOptimizer.optimize(pieces: calc.allPieces, catalog: snap);
      final cost = CostEngine.compute(
        calc: calc,
        optimization: opt,
        settings: CostSettings(
          labour: 1000,
          transport: 200,
          extras: 100,
          wastePercent: 5,
          marginPercent: 25,
          mode: PricingMode.margin,
          discountPercent: 10,
          applyTax: true,
          taxPercent: 20,
        ),
      );
      expect(cost.manufacturingCost,
          closeTo(cost.materialTotal * 1.05 + 1300, 1e-6));
      expect(cost.sellingHT, closeTo(cost.manufacturingCost / 0.75, 1e-6));
      expect(cost.discount, closeTo(cost.sellingHT * 0.10, 1e-6));
      expect(cost.tax, closeTo(cost.netHT * 0.20, 1e-6));
      expect(cost.sellingTTC, closeTo(cost.netHT + cost.tax, 1e-6));

      // Quote line totals must sum strictly to netHT!
      final lines = CostEngine.quoteLines(calc, cost);
      expect(lines.length, 2);
      final sumLines = lines.fold(0.0, (s, l) => s + l.total);
      expect(sumLines, closeTo(cost.netHT, 0.01));
    });
  });
}
