/// Result structures produced by the calculation engines.
library;

import '../models/models.dart';

/// A localisable message produced by the engines. `code` is a translation key
/// (see lib/l10n) and `args` are substituted into the template.
class CalcMessage {
  final Severity severity;
  final String code;
  final Map<String, String> args;
  final String itemLabel;

  const CalcMessage(this.severity, this.code, [this.args = const {}, this.itemLabel = '']);

  bool get isError => severity == Severity.error;

  @override
  String toString() => '[${severity.name}] $itemLabel $code $args';
}

class CutPiece {
  final int itemIndex;
  final String itemLabel;
  final String lineLabel;
  final int? profileId;
  final String reference;
  final String profileName;
  final ProfileCategory category;
  final String colour;
  final String finish;
  final double length;
  final int qty;
  final double angleA;
  final double angleB;
  final double? weightPerM;
  final double? pricePerM;
  final double barLength;

  const CutPiece({
    required this.itemIndex,
    required this.itemLabel,
    required this.lineLabel,
    required this.profileId,
    required this.reference,
    required this.profileName,
    required this.category,
    required this.colour,
    required this.finish,
    required this.length,
    required this.qty,
    required this.angleA,
    required this.angleB,
    required this.weightPerM,
    required this.pricePerM,
    required this.barLength,
  });

  double get totalLength => length * qty;
  double? get weight => weightPerM == null ? null : totalLength / 1000 * weightPerM!;
  double? get cost => pricePerM == null ? null : totalLength / 1000 * pricePerM!;

  /// Optimisation group key: never mix references, colours or finishes.
  String get groupKey => '${profileId ?? reference}|$colour|$finish';
}

/// Aggregated row of the cutting list.
class CutListRow {
  final int? profileId;
  final String reference;
  final String profileName;
  final String lineLabel;
  final String colour;
  final String finish;
  final double length;
  int qty;
  final double angleA;
  final double angleB;
  final double? weightPerM;
  final double? pricePerM;
  final Set<String> items = {};

  CutListRow({
    required this.profileId,
    required this.reference,
    required this.profileName,
    required this.lineLabel,
    required this.colour,
    required this.finish,
    required this.length,
    required this.qty,
    required this.angleA,
    required this.angleB,
    required this.weightPerM,
    required this.pricePerM,
  });

  double get totalLength => length * qty;
  double? get weight => weightPerM == null ? null : totalLength / 1000 * weightPerM!;
  double? get cost => pricePerM == null ? null : totalLength / 1000 * pricePerM!;
}

class GlassPiece {
  final int itemIndex;
  final String itemLabel;
  final String lineLabel;
  final int? glassTypeId;
  final String glassName;
  final FillingKind kind;
  final double thickness;
  final double width;
  final double height;
  int qty;
  final double pricePerM2;
  final double weightPerM2;
  final Set<String> items = {};

  GlassPiece({
    required this.itemIndex,
    required this.itemLabel,
    required this.lineLabel,
    required this.glassTypeId,
    required this.glassName,
    required this.kind,
    required this.thickness,
    required this.width,
    required this.height,
    required this.qty,
    required this.pricePerM2,
    required this.weightPerM2,
  });

  double get unitArea => width * height / 1e6;
  double get area => unitArea * qty;
  double get weight => area * weightPerM2;
  double get cost => area * pricePerM2;
}

class GasketRequirement {
  final int? gasketId;
  final String reference;
  final String name;
  final GasketType type;
  final String compatibleProfiles;
  double netLengthMm;
  final double wastePercent;
  final double pricePerM;
  final double? rollLength;
  final Set<String> lines = {};

  GasketRequirement({
    required this.gasketId,
    required this.reference,
    required this.name,
    required this.type,
    required this.compatibleProfiles,
    required this.netLengthMm,
    required this.wastePercent,
    required this.pricePerM,
    required this.rollLength,
  });

  double get netMetres => netLengthMm / 1000;
  double get allowanceMetres => netMetres * wastePercent / 100;
  double get totalMetres => netMetres + allowanceMetres;
  int? get rolls => rollLength == null || rollLength! <= 0 ? null : (totalMetres / rollLength! - 1e-9).ceil();
  double get cost => totalMetres * pricePerM;
}

class AccessoryRequirement {
  final int? accessoryId;
  final String reference;
  final String name;
  final AccessoryCategory category;
  final String? imagePath;
  final String unit;
  double qty;
  final double unitPrice;
  final Set<String> lines = {};

  AccessoryRequirement({
    required this.accessoryId,
    required this.reference,
    required this.name,
    required this.category,
    required this.imagePath,
    required this.unit,
    required this.qty,
    required this.unitPrice,
  });

  double get total => qty * unitPrice;
}

/// Result for one project item.
class ItemResult {
  final int index;
  final ProjectItem item;
  final ProductModel? model;
  final ProfileSeries? series;
  final Recipe? recipe;
  final Map<String, double> variables;
  final List<CutPiece> pieces;
  final List<GlassPiece> glass;
  final List<GasketRequirement> gaskets;
  final List<AccessoryRequirement> accessories;
  final List<CalcMessage> messages;

  ItemResult({
    required this.index,
    required this.item,
    required this.model,
    required this.series,
    required this.recipe,
    required this.variables,
    required this.pieces,
    required this.glass,
    required this.gaskets,
    required this.accessories,
    required this.messages,
  });

  bool get hasErrors => messages.any((m) => m.isError);

  /// Direct material cost (profiles by used length + glass + gaskets + accessories)
  /// for the whole item quantity. Used to apportion quotation prices.
  double get directMaterialCost {
    var c = 0.0;
    for (final p in pieces) {
      c += p.cost ?? 0;
    }
    for (final g in glass) {
      c += g.cost;
    }
    for (final g in gaskets) {
      c += g.cost;
    }
    for (final a in accessories) {
      c += a.total;
    }
    return c;
  }
}

/// Complete calculation for a project (before optimisation and costing).
class ProjectCalculation {
  final List<ItemResult> items;
  final List<CutListRow> cutList;
  final List<GlassPiece> glassList;
  final List<GasketRequirement> gaskets;
  final List<AccessoryRequirement> accessories;
  final List<CalcMessage> messages;

  ProjectCalculation({
    required this.items,
    required this.cutList,
    required this.glassList,
    required this.gaskets,
    required this.accessories,
    required this.messages,
  });

  List<CutPiece> get allPieces => [for (final i in items) ...i.pieces];
  bool get hasErrors => messages.any((m) => m.isError);
  List<CalcMessage> get errors => messages.where((m) => m.isError).toList();
  List<CalcMessage> get warnings => messages.where((m) => m.severity == Severity.warning).toList();

  double get totalProfileLength => cutList.fold(0.0, (s, r) => s + r.totalLength);
  double get totalProfileWeight => cutList.fold(0.0, (s, r) => s + (r.weight ?? 0));
  double get totalGlassArea => glassList.fold(0.0, (s, g) => s + g.area);
  double get totalGlassWeight => glassList.fold(0.0, (s, g) => s + g.weight);
  double get glassCost => glassList.fold(0.0, (s, g) => s + g.cost);
  double get gasketCost => gaskets.fold(0.0, (s, g) => s + g.cost);
  double get accessoryCost => accessories.fold(0.0, (s, a) => s + a.total);
}
