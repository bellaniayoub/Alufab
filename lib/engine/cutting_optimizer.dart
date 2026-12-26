/// One-dimensional cutting stock optimiser for aluminium bars.
///
/// Objectives (lexicographic):
///   1. minimise the number of new bars purchased,
///   2. minimise total material waste,
///   3. minimise the number of unusable remnants (prefer one large reusable
///      offcut over several small scraps).
///
/// Method: two constructive strategies are run and the best plan is kept:
///   A. "Maximum fill" pattern generation — every bar is filled with the
///      subset of remaining pieces that maximises the used length (exact
///      bounded subset-sum dynamic programming at 0.1 mm resolution).
///   B. Best-Fit Decreasing.
/// Existing workshop offcuts and stock bars are consumed before new bars.
///
/// Kerf model: every piece consumes `length + tolerance + kerf`; the last
/// piece of a bar may end exactly on the usable end without a kerf. Trims are
/// removed from both bar ends before cutting.
library;

import 'dart:math' as math;
import 'dart:typed_data';

class OptimizerSettings {
  final double kerf;
  final double trimStart;
  final double trimEnd;
  final double tolerance;
  final double minReusable;
  final bool useStock;

  const OptimizerSettings({
    this.kerf = 4,
    this.trimStart = 10,
    this.trimEnd = 10,
    this.tolerance = 0,
    this.minReusable = 500,
    this.useStock = true,
  });

  Map<String, dynamic> toJson() => {
        'kerf': kerf,
        'trimStart': trimStart,
        'trimEnd': trimEnd,
        'tolerance': tolerance,
        'minReusable': minReusable,
        'useStock': useStock,
      };
}

/// A piece to cut.
class CutRequest {
  final double length;
  final int qty;
  final String label;
  const CutRequest(this.length, this.qty, [this.label = '']);
}

/// Available stock (inventory bar or offcut) for one group.
class StockPiece {
  final int? stockItemId;
  final double length;
  final int quantity;
  final bool isOffcut;
  const StockPiece({this.stockItemId, required this.length, required this.quantity, this.isOffcut = true});
}

enum BarSource { newBar, stockBar, offcut }

class PlacedCut {
  final int order;
  final double length;
  final String label;
  final double start;
  const PlacedCut(this.order, this.length, this.label, this.start);
  double get end => start + length;
}

class BarPlan {
  final double stockLength;
  final BarSource source;
  final int? stockItemId;
  final List<PlacedCut> cuts;
  final double kerf;
  final double tolerance;
  final double trimStart;
  final double trimEnd;
  final double minReusable;

  BarPlan({
    required this.stockLength,
    required this.source,
    required this.stockItemId,
    required this.cuts,
    required this.kerf,
    required this.tolerance,
    required this.trimStart,
    required this.trimEnd,
    required this.minReusable,
  });

  double get usable => stockLength - trimStart - trimEnd;
  double get piecesLength => cuts.fold(0.0, (s, c) => s + c.length);
  double get toleranceLoss => cuts.length * tolerance;

  /// Saw blade loss: one kerf per piece, except when the last piece ends
  /// exactly at the usable end.
  double get kerfLoss => math.max(0, math.min(cuts.length * kerf, usable - piecesLength - toleranceLoss));
  double get trimLoss => trimStart + trimEnd;

  /// Material left after cutting (≥ 0).
  double get remaining =>
      math.max(0, _r(stockLength - piecesLength - toleranceLoss - kerfLoss - trimLoss));
  bool get remainingReusable => remaining >= minReusable && remaining > 0;

  /// Loss: trims, saw blade, tolerance and non-reusable remnant.
  double get waste => trimLoss + kerfLoss + toleranceLoss + (remainingReusable ? 0 : remaining);
  double get efficiency => stockLength <= 0 ? 0 : piecesLength / stockLength;
}

double _r(double v) => double.parse(v.toStringAsFixed(3));

class GroupPlan {
  final String key;
  final String reference;
  final String name;
  final String colour;
  final String finish;
  final double barLength;
  final List<BarPlan> bars;
  final List<CutRequest> unplaced;
  final int lowerBound;
  final double? pricePerBar;
  final double? pricePerM;

  GroupPlan({
    required this.key,
    required this.reference,
    required this.name,
    required this.colour,
    required this.finish,
    required this.barLength,
    required this.bars,
    required this.unplaced,
    required this.lowerBound,
    this.pricePerBar,
    this.pricePerM,
  });

  int get newBars => bars.where((b) => b.source == BarSource.newBar).length;
  int get stockBars => bars.where((b) => b.source == BarSource.stockBar).length;
  int get offcutsUsed => bars.where((b) => b.source == BarSource.offcut).length;
  double get requiredLength => bars.fold(0.0, (s, b) => s + b.piecesLength);
  double get purchasedLength => newBars * barLength;
  double get consumedStockLength => bars.fold(0.0, (s, b) => s + b.stockLength);
  double get usedLength => requiredLength;
  double get waste => bars.fold(0.0, (s, b) => s + b.waste);
  double get kerfLoss => bars.fold(0.0, (s, b) => s + b.kerfLoss);
  double get reusableRemaining =>
      bars.where((b) => b.remainingReusable).fold(0.0, (s, b) => s + b.remaining);
  int get unusableRemnants => bars.where((b) => b.remaining > 0 && !b.remainingReusable).length;
  double get wastePercent => consumedStockLength <= 0 ? 0 : waste / consumedStockLength * 100;
  int get totalPieces => bars.fold(0, (s, b) => s + b.cuts.length);

  /// Cost of the new bars purchased.
  double? get purchaseCost => pricePerBar == null ? null : newBars * pricePerBar!;
}

class CuttingOptimizer {
  static const int _scale = 10; // 0.1 mm resolution

  /// Optimises one group (same reference, colour and finish).
  static GroupPlan optimizeGroup({
    required String key,
    required String reference,
    String name = '',
    String colour = '',
    String finish = '',
    required double barLength,
    required List<CutRequest> pieces,
    List<StockPiece> stock = const [],
    OptimizerSettings settings = const OptimizerSettings(),
    double? pricePerBar,
    double? pricePerM,
  }) {
    final s = settings;
    // Expand + validate pieces.
    final valid = <_Piece>[];
    final unplaced = <CutRequest>[];
    final maxStock = [barLength, ...(s.useStock ? stock.map((e) => e.length) : <double>[])].reduce(math.max);
    for (final p in pieces) {
      if (p.qty <= 0) continue;
      if (p.length <= 0 || p.length + s.tolerance > maxStock - s.trimStart - s.trimEnd + 1e-9) {
        unplaced.add(p);
        continue;
      }
      for (var i = 0; i < p.qty; i++) {
        valid.add(_Piece(p.length, p.label, _units(p.length + s.tolerance + s.kerf)));
      }
    }
    final stockList = s.useStock ? stock : const <StockPiece>[];

    final planA = _plan(valid, barLength, stockList, s, _Strategy.maxFill);
    final planB = _plan(valid, barLength, stockList, s, _Strategy.bestFitDecreasing);
    final best = _better(planA, planB) ? planA : planB;

    // Lower bound on new bars if no stock were available.
    final cap = _capacity(barLength, s);
    final totalUnits = valid.fold<int>(0, (a, p) => a + p.units);
    final lb = cap <= 0 ? 0 : (totalUnits / cap).ceil();

    return GroupPlan(
      key: key,
      reference: reference,
      name: name,
      colour: colour,
      finish: finish,
      barLength: barLength,
      bars: best,
      unplaced: unplaced,
      lowerBound: lb,
      pricePerBar: pricePerBar,
      pricePerM: pricePerM,
    );
  }

  static int _units(double mm) => (mm * _scale - 1e-6).ceil();
  static int _capacity(double length, OptimizerSettings s) =>
      ((length - s.trimStart - s.trimEnd + s.kerf) * _scale + 1e-6).floor();

  /// Returns true if plan a is better than plan b.
  static bool _better(List<BarPlan> a, List<BarPlan> b) {
    int newBars(List<BarPlan> p) => p.where((x) => x.source == BarSource.newBar).length;
    double stockUsed(List<BarPlan> p) =>
        p.where((x) => x.source != BarSource.newBar).fold(0.0, (s, x) => s + x.stockLength);
    double waste(List<BarPlan> p) => p.fold(0.0, (s, x) => s + x.waste);
    int scraps(List<BarPlan> p) => p.where((x) => x.remaining > 0 && !x.remainingReusable).length;
    if (newBars(a) != newBars(b)) return newBars(a) < newBars(b);
    final wa = waste(a), wb = waste(b);
    if ((wa - wb).abs() > 0.05) return wa < wb;
    if (scraps(a) != scraps(b)) return scraps(a) < scraps(b);
    return stockUsed(a) <= stockUsed(b);
  }

  static List<BarPlan> _plan(
      List<_Piece> pieces, double barLength, List<StockPiece> stock, OptimizerSettings s, _Strategy strategy) {
    // Sort descending by length.
    final remaining = [...pieces]..sort((a, b) => b.length.compareTo(a.length));
    final bars = <BarPlan>[];

    // Stock sources: offcuts (shortest first), then stock bars.
    final sources = <_Source>[];
    final offcuts = stock.where((e) => e.isOffcut).toList()..sort((a, b) => a.length.compareTo(b.length));
    for (final o in offcuts) {
      for (var i = 0; i < o.quantity; i++) {
        sources.add(_Source(o.length, BarSource.offcut, o.stockItemId));
      }
    }
    final stockBars = stock.where((e) => !e.isOffcut).toList()..sort((a, b) => b.length.compareTo(a.length));
    for (final o in stockBars) {
      for (var i = 0; i < o.quantity; i++) {
        sources.add(_Source(o.length, BarSource.stockBar, o.stockItemId));
      }
    }

    if (strategy == _Strategy.maxFill) {
      for (final src in sources) {
        if (remaining.isEmpty) break;
        final chosen = _maxFill(remaining, _capacity(src.length, s));
        if (chosen.isEmpty) continue;
        bars.add(_makeBar(src, chosen, s));
        for (final c in chosen) {
          remaining.remove(c);
        }
      }
      while (remaining.isNotEmpty) {
        final chosen = _maxFill(remaining, _capacity(barLength, s));
        if (chosen.isEmpty) break; // should not happen (validated)
        bars.add(_makeBar(_Source(barLength, BarSource.newBar, null), chosen, s));
        for (final c in chosen) {
          remaining.remove(c);
        }
      }
    } else {
      // Best-fit decreasing over an open list of bins; stock sources are
      // opened before new bars.
      final bins = <_Bin>[];
      var srcIdx = 0;
      for (final p in remaining) {
        _Bin? best;
        for (final b in bins) {
          if (b.free >= p.units && (best == null || b.free < best.free)) best = b;
        }
        if (best == null) {
          // Open the first stock source that can host the piece.
          while (srcIdx < sources.length) {
            final src = sources[srcIdx++];
            final cap = _capacity(src.length, s);
            if (cap >= p.units) {
              best = _Bin(src, cap);
              bins.add(best);
              break;
            }
          }
          if (best == null) {
            best = _Bin(_Source(barLength, BarSource.newBar, null), _capacity(barLength, s));
            bins.add(best);
          }
        }
        best.items.add(p);
        best.free -= p.units;
      }
      for (final b in bins) {
        bars.add(_makeBar(b.source, b.items, s));
      }
    }
    return bars;
  }

  /// Exact bounded subset-sum: returns the subset of [pieces] whose total
  /// units is maximal without exceeding [cap].
  static List<_Piece> _maxFill(List<_Piece> pieces, int cap) {
    if (cap <= 0 || pieces.isEmpty) return const [];
    // Group identical unit sizes.
    final groups = <int, List<_Piece>>{};
    for (final p in pieces) {
      groups.putIfAbsent(p.units, () => []).add(p);
    }
    final sizes = groups.keys.where((u) => u <= cap).toList()..sort((a, b) => b.compareTo(a));
    if (sizes.isEmpty) return const [];
    final total = sizes.fold<int>(0, (a, u) => a + u * groups[u]!.length);
    if (total <= cap) {
      return [for (final u in sizes) ...groups[u]!];
    }
    final reach = Int32List(cap + 1); // 0 = unreached, -1 = origin, k+1 = size index
    final used = Int32List(cap + 1);
    reach[0] = -1;
    var best = 0;
    for (var k = 0; k < sizes.length; k++) {
      final w = sizes[k];
      final count = groups[w]!.length;
      used.fillRange(0, cap + 1, 0);
      for (var x = w; x <= cap; x++) {
        if (reach[x] == 0 && reach[x - w] != 0 && used[x - w] < count) {
          reach[x] = k + 1;
          used[x] = used[x - w] + 1;
          if (x > best) best = x;
        }
      }
      if (best == cap) break;
    }
    final result = <_Piece>[];
    final taken = <int, int>{};
    var x = best;
    while (x > 0) {
      final k = reach[x] - 1;
      final w = sizes[k];
      final n = taken[w] ?? 0;
      result.add(groups[w]![n]);
      taken[w] = n + 1;
      x -= w;
    }
    return result;
  }

  static BarPlan _makeBar(_Source src, List<_Piece> chosen, OptimizerSettings s) {
    final sorted = [...chosen]..sort((a, b) => b.length.compareTo(a.length));
    final cuts = <PlacedCut>[];
    var pos = s.trimStart;
    for (var i = 0; i < sorted.length; i++) {
      cuts.add(PlacedCut(i + 1, sorted[i].length, sorted[i].label, _r(pos)));
      pos += sorted[i].length + s.tolerance + s.kerf;
    }
    return BarPlan(
      stockLength: src.length,
      source: src.source,
      stockItemId: src.stockItemId,
      cuts: cuts,
      kerf: s.kerf,
      tolerance: s.tolerance,
      trimStart: s.trimStart,
      trimEnd: s.trimEnd,
      minReusable: s.minReusable,
    );
  }
}

enum _Strategy { maxFill, bestFitDecreasing }

class _Piece {
  final double length;
  final String label;
  final int units;
  _Piece(this.length, this.label, this.units);
}

class _Source {
  final double length;
  final BarSource source;
  final int? stockItemId;
  _Source(this.length, this.source, this.stockItemId);
}

class _Bin {
  final _Source source;
  int free;
  final List<_Piece> items = [];
  _Bin(this.source, this.free);
}
