/// Glue between the calculation results and the cutting optimiser, plus the
/// cost / pricing engine.
library;

import '../models/models.dart';
import 'calc_models.dart';
import 'catalog_snapshot.dart';
import 'cutting_optimizer.dart';

class OptimizationResult {
  final List<GroupPlan> groups;
  final OptimizerSettings settings;
  OptimizationResult(this.groups, this.settings);

  int get totalNewBars => groups.fold(0, (s, g) => s + g.newBars);
  double get totalRequired => groups.fold(0.0, (s, g) => s + g.requiredLength);
  double get totalPurchased => groups.fold(0.0, (s, g) => s + g.purchasedLength);
  double get totalWaste => groups.fold(0.0, (s, g) => s + g.waste);
  double get totalConsumed => groups.fold(0.0, (s, g) => s + g.consumedStockLength);
  double get wastePercent => totalConsumed <= 0 ? 0 : totalWaste / totalConsumed * 100;
  double get reusable => groups.fold(0.0, (s, g) => s + g.reusableRemaining);
  bool get hasUnplaced => groups.any((g) => g.unplaced.isNotEmpty);
}

class ProjectOptimizer {
  /// Groups pieces by (profile, colour, finish) and optimises each group.
  /// [barLengthOverride] replaces each profile's standard bar length.
  static OptimizationResult optimize({
    required List<CutPiece> pieces,
    required CatalogSnapshot catalog,
    OptimizerSettings settings = const OptimizerSettings(),
    List<StockItem> inventory = const [],
    double? barLengthOverride,
  }) {
    final groups = <String, List<CutPiece>>{};
    for (final p in pieces) {
      groups.putIfAbsent(p.groupKey, () => []).add(p);
    }
    final plans = <GroupPlan>[];
    for (final entry in groups.entries) {
      final first = entry.value.first;
      final profile = first.profileId == null ? null : catalog.profiles[first.profileId];
      final barLength = barLengthOverride ?? profile?.barLength ?? first.barLength;
      // Merge identical lengths/labels.
      final merged = <String, CutRequest>{};
      for (final p in entry.value) {
        final key = '${p.length}|${p.itemLabel}';
        final e = merged[key];
        merged[key] = CutRequest(p.length, (e?.qty ?? 0) + p.qty, p.itemLabel);
      }
      final stock = <StockPiece>[];
      if (settings.useStock) {
        for (final s in inventory) {
          if (s.type != StockType.bar && s.type != StockType.offcut) continue;
          final sameProfile = (s.refId != null && s.refId == first.profileId) ||
              (s.refId == null && s.reference == first.reference);
          if (!sameProfile || s.colour != first.colour || s.finish != first.finish) continue;
          final q = s.quantity.floor();
          if (q <= 0 || s.length <= 0) continue;
          stock.add(StockPiece(
              stockItemId: s.id, length: s.length, quantity: q, isOffcut: s.type == StockType.offcut));
        }
      }
      plans.add(CuttingOptimizer.optimizeGroup(
        key: entry.key,
        reference: first.reference,
        name: first.profileName,
        colour: first.colour,
        finish: first.finish,
        barLength: barLength,
        pieces: merged.values.toList(),
        stock: stock,
        settings: settings,
        pricePerBar: profile == null
            ? null
            : (barLengthOverride == null
                ? profile.effectivePricePerBar
                : (profile.effectivePricePerM == null ? null : profile.effectivePricePerM! * barLength / 1000)),
        pricePerM: profile?.effectivePricePerM,
      ));
    }
    plans.sort((a, b) => a.reference.compareTo(b.reference));
    return OptimizationResult(plans, settings);
  }
}

class CostBreakdown {
  final double profiles;
  final double glass;
  final double gaskets;
  final double accessories;
  final double wasteAllowance;
  final double labour;
  final double transport;
  final double extras;
  final double sellingHT;
  final double discount;
  final double tax;
  final double taxPercent;
  final PricingMode mode;
  final double ratePercent;

  CostBreakdown({
    required this.profiles,
    required this.glass,
    required this.gaskets,
    required this.accessories,
    required this.wasteAllowance,
    required this.labour,
    required this.transport,
    required this.extras,
    required this.sellingHT,
    required this.discount,
    required this.tax,
    required this.taxPercent,
    required this.mode,
    required this.ratePercent,
  });

  double get materialTotal => profiles + glass + gaskets + accessories;
  double get manufacturingCost => materialTotal + wasteAllowance + labour + transport + extras;
  double get netHT => sellingHT - discount;
  double get sellingTTC => netHT + tax;
  double get profit => netHT - manufacturingCost;
  double get marginPercent => netHT <= 0 ? 0 : profit / netHT * 100;
  double get markupPercent => manufacturingCost <= 0 ? 0 : profit / manufacturingCost * 100;
}

class CostEngine {
  /// Selling price from cost.
  ///  * markup: price = cost × (1 + p/100)
  ///  * margin: price = cost / (1 − p/100)   (p must be < 100)
  static double sellingPrice(double cost, double percent, PricingMode mode) {
    if (mode == PricingMode.markup) return cost * (1 + percent / 100);
    if (percent >= 100) throw ArgumentError('Margin must be below 100%');
    return cost / (1 - percent / 100);
  }

  /// Profile material cost. With [ProfileCostBasis.purchasedBars], each
  /// consumed bar is charged in full (new or stock bars) and offcuts are
  /// charged by length; otherwise only the used length is charged.
  static double profileCost(
      ProjectCalculation calc, OptimizationResult? opt, ProfileCostBasis basis) {
    if (basis == ProfileCostBasis.usedLength || opt == null) {
      return calc.cutList.fold(0.0, (s, r) => s + (r.cost ?? 0));
    }
    var c = 0.0;
    for (final g in opt.groups) {
      final ppm = g.pricePerM ?? 0;
      for (final b in g.bars) {
        if (b.source == BarSource.offcut) {
          c += b.stockLength / 1000 * ppm;
        } else {
          c += b.source == BarSource.newBar && g.pricePerBar != null
              ? g.pricePerBar!
              : b.stockLength / 1000 * ppm;
        }
      }
    }
    return c;
  }

  static CostBreakdown compute({
    required ProjectCalculation calc,
    required CostSettings settings,
    OptimizationResult? optimization,
    ProfileCostBasis basis = ProfileCostBasis.purchasedBars,
  }) {
    final profiles = profileCost(calc, optimization, basis);
    final glass = calc.glassCost;
    final gaskets = calc.gasketCost;
    final accessories = calc.accessoryCost;
    final material = profiles + glass + gaskets + accessories;
    final wasteAllowance = material * settings.wastePercent / 100;
    final cost = material + wasteAllowance + settings.labour + settings.transport + settings.extras;
    final price = sellingPrice(cost, settings.marginPercent, settings.mode);
    final discount = price * settings.discountPercent / 100;
    final tax = settings.applyTax ? (price - discount) * settings.taxPercent / 100 : 0.0;
    return CostBreakdown(
      profiles: profiles,
      glass: glass,
      gaskets: gaskets,
      accessories: accessories,
      wasteAllowance: wasteAllowance,
      labour: settings.labour,
      transport: settings.transport,
      extras: settings.extras,
      sellingHT: price,
      discount: discount,
      tax: tax,
      taxPercent: settings.applyTax ? settings.taxPercent : 0,
      mode: settings.mode,
      ratePercent: settings.marginPercent,
    );
  }

  /// Splits the net selling price (HT, after discount) across items
  /// proportionally to their direct material cost (or equally if all costs
  /// are zero). Returns unit prices rounded to 0.01; the rounding difference
  /// is absorbed by the last line so that the sum is exact.
  static List<QuoteLine> quoteLines(ProjectCalculation calc, CostBreakdown cost) {
    final items = calc.items;
    if (items.isEmpty) return const [];
    final weights = items.map((i) => i.directMaterialCost).toList();
    final sumW = weights.fold(0.0, (a, b) => a + b);
    final net = cost.netHT;
    final lines = <QuoteLine>[];
    var allocated = 0.0;
    for (var k = 0; k < items.length; k++) {
      final it = items[k];
      final share = sumW > 0 ? weights[k] / sumW : 1 / items.length;
      final q = it.item.quantity < 1 ? 1 : it.item.quantity;
      double total;
      if (k == items.length - 1) {
        total = _round2(net - allocated);
      } else {
        total = _round2(net * share);
      }
      allocated += total;
      lines.add(QuoteLine(it, q, total / q, total));
    }
    return lines;
  }

  static double _round2(double v) => (v * 100).roundToDouble() / 100;
}

class QuoteLine {
  final ItemResult item;
  final int qty;
  final double unitPrice;
  final double total;
  QuoteLine(this.item, this.qty, this.unitPrice, this.total);
}
