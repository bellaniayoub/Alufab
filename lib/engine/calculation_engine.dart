/// Calculation engine: turns project items + workshop recipes into cutting
/// lists, glass lists, gasket and accessory requirements.
///
/// The engine never contains manufacturing numbers itself. Every length,
/// deduction and quantity comes from:
///   * the item's dimensions entered by the user,
///   * the series parameters (manufacturer data or workshop rules),
///   * the recipe formulas configured (and approved) by the workshop.
library;

import '../models/models.dart';
import 'calc_models.dart';
import 'catalog_snapshot.dart';
import 'formula_engine.dart';

class EngineOptions {
  /// Cutting lengths are rounded to this step (mm). 0 = no rounding.
  final double lengthRounding;

  /// Glass dimensions are rounded to this step (mm). 0 = no rounding.
  final double glassRounding;

  /// Dimensions above this value raise a warning (mm).
  final double maxDimension;

  const EngineOptions({this.lengthRounding = 0.1, this.glassRounding = 0.5, this.maxDimension = 12000});
}

/// Message codes (also translation keys).
class Msg {
  static const noModel = 'msg_no_model';
  static const noSeries = 'msg_no_series';
  static const noRecipe = 'msg_no_recipe';
  static const recipeNotApproved = 'msg_recipe_not_approved';
  static const demoData = 'msg_demo_data';
  static const seriesUnverified = 'msg_series_unverified';
  static const invalidDimension = 'msg_invalid_dimension';
  static const largeDimension = 'msg_large_dimension';
  static const invalidExtra = 'msg_invalid_extra';
  static const formulaError = 'msg_formula_error';
  static const missingDeduction = 'msg_missing_deduction';
  static const unknownVariable = 'msg_unknown_variable';
  static const nonPositiveLength = 'msg_non_positive_length';
  static const invalidQty = 'msg_invalid_qty';
  static const profileNotFound = 'msg_profile_not_found';
  static const profileWrongSeries = 'msg_profile_wrong_series';
  static const profileIncomplete = 'msg_profile_incomplete';
  static const profileUnverified = 'msg_profile_unverified';
  static const pieceTooLong = 'msg_piece_too_long';
  static const colourUnavailable = 'msg_colour_unavailable';
  static const glassTypeMissing = 'msg_glass_type_missing';
  static const glassInvalid = 'msg_glass_invalid';
  static const gasketNotFound = 'msg_gasket_not_found';
  static const accessoryNotFound = 'msg_accessory_not_found';
  static const tracksInvalid = 'msg_tracks_invalid';
  static const noItems = 'msg_no_items';
}

double roundTo(double v, double step) {
  if (step <= 0) return v;
  final r = (v / step).roundToDouble() * step;
  // Remove floating noise (e.g. 1187.4999999 → 1187.5).
  return double.parse(r.toStringAsFixed(4));
}

class CalculationEngine {
  final CatalogSnapshot catalog;
  final EngineOptions options;

  CalculationEngine(this.catalog, [this.options = const EngineOptions()]);

  /// Base variables available to every formula of an item.
  static const baseVariableNames = [
    'W', 'H', 'D', 'Q', 'N', 'K', 'T', 'S', 'C', 'ND', 'DIR', 'GAW', 'GAH', //
  ];

  /// Variables available after glass calculation.
  static const glassVariableNames = ['GA', 'GW', 'GWMAX'];

  /// Variables specific to a profile line.
  static const profileLineVariableNames = ['PA', 'PGD', 'BAR'];

  ProjectCalculation calculate(List<ProjectItem> items) {
    final results = <ItemResult>[];
    final messages = <CalcMessage>[];
    if (items.isEmpty) messages.add(const CalcMessage(Severity.warning, Msg.noItems));
    for (var i = 0; i < items.length; i++) {
      final r = calculateItem(items[i], i);
      results.add(r);
      messages.addAll(r.messages);
    }
    return ProjectCalculation(
      items: results,
      cutList: aggregateCutList(results.expand((r) => r.pieces)),
      glassList: aggregateGlass(results.expand((r) => r.glass)),
      gaskets: aggregateGaskets(results.expand((r) => r.gaskets)),
      accessories: aggregateAccessories(results.expand((r) => r.accessories)),
      messages: messages,
    );
  }

  String itemLabel(ProjectItem item, int index, ProductModel? model) {
    if (item.label.trim().isNotEmpty) return item.label.trim();
    return 'P${index + 1}${model != null ? ' ${model.nameFr}' : ''}';
  }

  /// Builds the base variable map for an item (no recipe variables).
  Map<String, double> baseVariables(ProjectItem item, ProductModel? model) {
    final glass = item.glassTypeId == null ? null : catalog.glassTypes[item.glassTypeId];
    final vars = <String, double>{
      'W': item.width,
      'H': item.height,
      'D': item.depth,
      'Q': item.quantity.toDouble(),
      'N': item.panels.toDouble(),
      'K': item.tracks.toDouble(),
      'T': item.glassThickness ?? glass?.thickness ?? 0,
      'S': item.shelves.toDouble(),
      'C': item.compartments.toDouble(),
      'ND': item.doors.toDouble(),
      'DIR': item.openingDirection == 'right' ? 1 : 0,
      'GAW': item.glassAdjustW,
      'GAH': item.glassAdjustH,
    };
    if (model != null) {
      for (final p in model.extraParams) {
        vars[p.key] = item.extra[p.key] ?? p.defaultValue;
      }
    }
    return vars;
  }

  List<CalcMessage> validateItem(ProjectItem item, ProductModel model, String label) {
    final m = <CalcMessage>[];
    void err(String field, String value) =>
        m.add(CalcMessage(Severity.error, Msg.invalidDimension, {'field': field, 'value': value}, label));
    if (!(item.width > 0)) err('W', _fmt(item.width));
    if (!(item.height > 0)) err('H', _fmt(item.height));
    if (model.isCabinet && !(item.depth > 0)) err('D', _fmt(item.depth));
    if (item.quantity < 1) err('Q', '${item.quantity}');
    if (item.panels < 1) err('N', '${item.panels}');
    if (model.isCabinet) {
      if (item.shelves < 0) err('S', '${item.shelves}');
      if (item.compartments < 1) err('C', '${item.compartments}');
      if (item.doors < 0) err('ND', '${item.doors}');
    }
    if (model.drawingType == DrawingType.sliding) {
      if (item.tracks < 1) {
        m.add(CalcMessage(Severity.error, Msg.tracksInvalid, {'k': '${item.tracks}', 'n': '${item.panels}'}, label));
      } else if (item.tracks > item.panels) {
        m.add(CalcMessage(Severity.warning, Msg.tracksInvalid, {'k': '${item.tracks}', 'n': '${item.panels}'}, label));
      }
    }
    for (final dim in [('W', item.width), ('H', item.height), ('D', item.depth)]) {
      if (dim.$2 > options.maxDimension) {
        m.add(CalcMessage(Severity.warning, Msg.largeDimension,
            {'field': dim.$1, 'value': _fmt(dim.$2), 'max': _fmt(options.maxDimension)}, label));
      }
    }
    for (final p in model.extraParams) {
      final v = item.extra[p.key] ?? p.defaultValue;
      var ok = v >= 0;
      if (p.key == 'TH' && v >= item.height) ok = false;
      if (p.key == 'SPW' && v >= item.width) ok = false;
      if (!ok) {
        m.add(CalcMessage(Severity.error, Msg.invalidExtra, {'field': p.key, 'value': _fmt(v)}, label));
      }
    }
    return m;
  }

  ItemResult calculateItem(ProjectItem item, int index) {
    final model = catalog.models[item.productModelId];
    final series = item.seriesId == null ? null : catalog.series[item.seriesId];
    final label = itemLabel(item, index, model);
    final messages = <CalcMessage>[];
    final pieces = <CutPiece>[];
    final glass = <GlassPiece>[];
    final gaskets = <GasketRequirement>[];
    final accessories = <AccessoryRequirement>[];

    ItemResult done(Map<String, double> vars, Recipe? recipe) => ItemResult(
          index: index,
          item: item,
          model: model,
          series: series,
          recipe: recipe,
          variables: vars,
          pieces: pieces,
          glass: glass,
          gaskets: gaskets,
          accessories: accessories,
          messages: messages,
        );

    if (model == null) {
      messages.add(CalcMessage(Severity.error, Msg.noModel, const {}, label));
      return done({}, null);
    }
    messages.addAll(validateItem(item, model, label));
    final vars = baseVariables(item, model);
    if (series == null) {
      messages.add(CalcMessage(Severity.error, Msg.noSeries, const {}, label));
      return done(vars, null);
    }
    final recipe = catalog.recipeFor(model.id!, series.id);
    if (recipe == null) {
      messages.add(CalcMessage(Severity.error, Msg.noRecipe, {'model': model.nameFr, 'series': series.name}, label));
      return done(vars, null);
    }
    if (!recipe.approved) {
      messages.add(CalcMessage(Severity.warning, Msg.recipeNotApproved, {'recipe': recipe.name}, label));
    }
    if (recipe.isDemo || series.isDemo) {
      messages.add(CalcMessage(Severity.warning, Msg.demoData, {'series': series.name}, label));
    }
    if (!series.fullyVerified) {
      messages.add(CalcMessage(Severity.warning, Msg.seriesUnverified,
          {'series': series.name, 'missing': '${series.missingCount}', 'unverified': '${series.unverifiedCount}'},
          label));
    }
    // Stop when dimensions are invalid: formulas would produce nonsense.
    if (messages.any((m) => m.isError)) return done(vars, recipe);

    final missingParams = <String>{};
    for (final p in series.params) {
      if (p.value != null) {
        vars[p.key] = p.value!;
      } else {
        missingParams.add(p.key);
      }
    }

    // Evaluates a formula and converts failures into messages.
    double? ev(String formula, String lineLabel, Map<String, double> ctx) {
      try {
        return FormulaEngine.eval(formula, ctx);
      } on MissingVariableException catch (e) {
        if (missingParams.contains(e.variable)) {
          messages.add(CalcMessage(Severity.error, Msg.missingDeduction,
              {'param': e.variable, 'line': lineLabel, 'series': series.name}, label));
        } else {
          messages.add(CalcMessage(Severity.error, Msg.unknownVariable,
              {'var': e.variable, 'line': lineLabel, 'formula': formula}, label));
        }
      } on FormulaException catch (e) {
        messages.add(CalcMessage(
            Severity.error, Msg.formulaError, {'line': lineLabel, 'formula': formula, 'error': e.message}, label));
      }
      return null;
    }

    bool cond(String c, String lineLabel, Map<String, double> ctx) {
      if (c.trim().isEmpty) return true;
      final v = ev(c, lineLabel, ctx);
      return v != null && v != 0;
    }

    int? qty(String formula, String lineLabel, Map<String, double> ctx) {
      final v = ev(formula, lineLabel, ctx);
      if (v == null) return null;
      final r = v.roundToDouble();
      if ((v - r).abs() > 1e-6 || r < 0) {
        messages.add(CalcMessage(Severity.error, Msg.invalidQty, {'line': lineLabel, 'value': _fmt(v)}, label));
        return null;
      }
      return r.toInt();
    }

    // 1. Recipe intermediate variables (in order).
    for (final v in recipe.variables) {
      final val = ev(v.formula, '${v.name} =', vars);
      if (val != null) vars[v.name] = val;
    }

    // 2. Glass / fillings.
    for (final gl in recipe.glassLines) {
      if (!cond(gl.condition, gl.label, vars)) continue;
      int? typeId;
      switch (gl.source) {
        case GlassSource.item:
          typeId = item.glassTypeId;
          break;
        case GlassSource.backPanel:
          typeId = item.backPanelTypeId;
          break;
        case GlassSource.shelf:
          typeId = item.shelfMaterialId;
          break;
        case GlassSource.fixedType:
          typeId = gl.glassTypeId;
          break;
      }
      final type = typeId == null ? null : catalog.glassTypes[typeId];
      final w = ev(gl.widthFormula, gl.label, vars);
      final h = ev(gl.heightFormula, gl.label, vars);
      final q = qty(gl.qtyFormula, gl.label, vars);
      if (w == null || h == null || q == null) continue;
      if (q == 0) continue;
      final adjW = gl.source == GlassSource.item ? item.glassAdjustW : 0.0;
      final adjH = gl.source == GlassSource.item ? item.glassAdjustH : 0.0;
      final gw = roundTo(w + adjW, options.glassRounding);
      final gh = roundTo(h + adjH, options.glassRounding);
      if (gw <= 0 || gh <= 0) {
        messages.add(
            CalcMessage(Severity.error, Msg.glassInvalid, {'line': gl.label, 'w': _fmt(gw), 'h': _fmt(gh)}, label));
        continue;
      }
      if (type == null) {
        messages.add(CalcMessage(Severity.error, Msg.glassTypeMissing, {'line': gl.label}, label));
      }
      final thickness = gl.source == GlassSource.item ? (item.glassThickness ?? type?.thickness ?? 0) : (type?.thickness ?? 0);
      glass.add(GlassPiece(
        itemIndex: index,
        itemLabel: label,
        lineLabel: gl.label,
        glassTypeId: type?.id,
        glassName: type?.name ?? '?',
        kind: type?.kind ?? FillingKind.custom,
        thickness: thickness,
        width: gw,
        height: gh,
        qty: q * item.quantity,
        pricePerM2: type?.pricePerM2 ?? 0,
        weightPerM2: type?.weightPerM2 ?? 0,
      )..items.add(label));
    }
    // Glass variables per ONE product unit.
    var ga = 0.0, gwt = 0.0, gmax = 0.0;
    for (final g in glass) {
      final perUnitQty = g.qty / item.quantity;
      ga += g.unitArea * perUnitQty;
      gwt += g.unitArea * g.weightPerM2 * perUnitQty;
      final single = g.unitArea * g.weightPerM2;
      if (single > gmax) gmax = single;
    }
    vars['GA'] = ga;
    vars['GW'] = gwt;
    vars['GWMAX'] = gmax;

    // 3. Profiles.
    for (final pl in recipe.profileLines) {
      if (!cond(pl.condition, pl.label, vars)) continue;
      final profile = pl.profileId == null ? null : catalog.profiles[pl.profileId];
      if (profile == null) {
        messages.add(CalcMessage(Severity.error, Msg.profileNotFound, {'line': pl.label}, label));
        continue;
      }
      if (profile.seriesId != series.id) {
        messages.add(CalcMessage(Severity.warning, Msg.profileWrongSeries,
            {'line': pl.label, 'ref': profile.reference, 'series': series.name}, label));
      }
      final ctx = Map<String, double>.from(vars);
      if (profile.assemblyAllowance != null) ctx['PA'] = profile.assemblyAllowance!;
      if (profile.glassDeduction != null) ctx['PGD'] = profile.glassDeduction!;
      ctx['BAR'] = profile.barLength;
      final len = ev(pl.lengthFormula, pl.label, ctx);
      final q = qty(pl.qtyFormula, pl.label, ctx);
      if (len == null || q == null) continue;
      if (q == 0) continue;
      final l = roundTo(len, options.lengthRounding);
      if (l <= 0) {
        messages.add(
            CalcMessage(Severity.error, Msg.nonPositiveLength, {'line': pl.label, 'value': _fmt(l)}, label));
        continue;
      }
      if (l > profile.barLength) {
        messages.add(CalcMessage(Severity.error, Msg.pieceTooLong,
            {'ref': profile.reference, 'length': _fmt(l), 'bar': _fmt(profile.barLength)}, label));
      }
      if (item.colour.isNotEmpty && profile.colours.isNotEmpty && !profile.colours.contains(item.colour)) {
        messages.add(CalcMessage(
            Severity.warning, Msg.colourUnavailable, {'ref': profile.reference, 'colour': item.colour}, label));
      }
      pieces.add(CutPiece(
        itemIndex: index,
        itemLabel: label,
        lineLabel: pl.label,
        profileId: profile.id,
        reference: profile.reference,
        profileName: profile.name,
        category: profile.category,
        colour: item.colour,
        finish: item.finish,
        length: l,
        qty: q * item.quantity,
        angleA: pl.angleA,
        angleB: pl.angleB,
        weightPerM: profile.weightPerM,
        pricePerM: profile.effectivePricePerM,
        barLength: profile.barLength,
      ));
    }
    // Profile data quality warnings (once per profile).
    final seenProfiles = <int>{};
    for (final p in pieces) {
      if (p.profileId == null || !seenProfiles.add(p.profileId!)) continue;
      final profile = catalog.profiles[p.profileId]!;
      if (!profile.isComplete) {
        messages.add(CalcMessage(Severity.warning, Msg.profileIncomplete,
            {'ref': profile.reference, 'fields': profile.missingFields.join(', ')}, label));
      }
      if (!profile.verified) {
        messages.add(CalcMessage(Severity.warning, Msg.profileUnverified, {'ref': profile.reference}, label));
      }
    }

    // 4. Gaskets (length per unit in mm).
    for (final gl in recipe.gasketLines) {
      if (!cond(gl.condition, gl.label, vars)) continue;
      final gasket = gl.gasketId == null ? null : catalog.gaskets[gl.gasketId];
      if (gasket == null) {
        messages.add(CalcMessage(Severity.error, Msg.gasketNotFound, {'line': gl.label}, label));
        continue;
      }
      final len = ev(gl.lengthFormula, gl.label, vars);
      if (len == null) continue;
      if (len < 0) {
        messages.add(
            CalcMessage(Severity.error, Msg.nonPositiveLength, {'line': gl.label, 'value': _fmt(len)}, label));
        continue;
      }
      if (len == 0) continue;
      gaskets.add(GasketRequirement(
        gasketId: gasket.id,
        reference: gasket.reference,
        name: gasket.name,
        type: gasket.type,
        compatibleProfiles: gasket.compatibleProfiles,
        netLengthMm: len * item.quantity,
        wastePercent: gasket.wastePercent,
        pricePerM: gasket.pricePerM,
        rollLength: gasket.rollLength,
      )..lines.add('$label: ${gl.label}'));
    }

    // 5. Accessories (quantity per unit).
    for (final al in recipe.accessoryLines) {
      if (!cond(al.condition, al.label, vars)) continue;
      final acc = al.accessoryId == null ? null : catalog.accessories[al.accessoryId];
      if (acc == null) {
        messages.add(CalcMessage(Severity.error, Msg.accessoryNotFound, {'line': al.label}, label));
        continue;
      }
      final q = qty(al.qtyFormula, al.label, vars);
      if (q == null || q == 0) continue;
      accessories.add(AccessoryRequirement(
        accessoryId: acc.id,
        reference: acc.reference,
        name: acc.name,
        category: acc.category,
        imagePath: acc.imagePath,
        unit: acc.unit,
        qty: (q * item.quantity).toDouble(),
        unitPrice: acc.unitPrice,
      )..lines.add('$label: ${al.label}'));
    }

    return done(vars, recipe);
  }

  // ---------------------------------------------------------------------
  // Aggregation
  // ---------------------------------------------------------------------

  static List<CutListRow> aggregateCutList(Iterable<CutPiece> pieces) {
    final map = <String, CutListRow>{};
    for (final p in pieces) {
      final key =
          '${p.groupKey}|${p.length.toStringAsFixed(2)}|${p.angleA}|${p.angleB}|${p.lineLabel}';
      final row = map.putIfAbsent(
          key,
          () => CutListRow(
                profileId: p.profileId,
                reference: p.reference,
                profileName: p.profileName,
                lineLabel: p.lineLabel,
                colour: p.colour,
                finish: p.finish,
                length: p.length,
                qty: 0,
                angleA: p.angleA,
                angleB: p.angleB,
                weightPerM: p.weightPerM,
                pricePerM: p.pricePerM,
              ));
      row.qty += p.qty;
      row.items.add(p.itemLabel);
    }
    final rows = map.values.toList();
    rows.sort((a, b) {
      final c = a.reference.compareTo(b.reference);
      if (c != 0) return c;
      final c2 = '${a.colour}${a.finish}'.compareTo('${b.colour}${b.finish}');
      if (c2 != 0) return c2;
      return b.length.compareTo(a.length);
    });
    return rows;
  }

  static List<GlassPiece> aggregateGlass(Iterable<GlassPiece> glass) {
    final map = <String, GlassPiece>{};
    for (final g in glass) {
      final key = '${g.glassTypeId}|${g.thickness}|${g.width}|${g.height}';
      final existing = map[key];
      if (existing == null) {
        map[key] = GlassPiece(
          itemIndex: g.itemIndex,
          itemLabel: g.itemLabel,
          lineLabel: g.lineLabel,
          glassTypeId: g.glassTypeId,
          glassName: g.glassName,
          kind: g.kind,
          thickness: g.thickness,
          width: g.width,
          height: g.height,
          qty: g.qty,
          pricePerM2: g.pricePerM2,
          weightPerM2: g.weightPerM2,
        )..items.addAll(g.items);
      } else {
        existing.qty += g.qty;
        existing.items.addAll(g.items);
      }
    }
    final list = map.values.toList();
    list.sort((a, b) {
      final c = a.glassName.compareTo(b.glassName);
      if (c != 0) return c;
      return (b.width * b.height).compareTo(a.width * a.height);
    });
    return list;
  }

  static List<GasketRequirement> aggregateGaskets(Iterable<GasketRequirement> gaskets) {
    final map = <String, GasketRequirement>{};
    for (final g in gaskets) {
      final key = '${g.gasketId ?? g.reference}';
      final e = map[key];
      if (e == null) {
        map[key] = GasketRequirement(
          gasketId: g.gasketId,
          reference: g.reference,
          name: g.name,
          type: g.type,
          compatibleProfiles: g.compatibleProfiles,
          netLengthMm: g.netLengthMm,
          wastePercent: g.wastePercent,
          pricePerM: g.pricePerM,
          rollLength: g.rollLength,
        )..lines.addAll(g.lines);
      } else {
        e.netLengthMm += g.netLengthMm;
        e.lines.addAll(g.lines);
      }
    }
    return map.values.toList()..sort((a, b) => a.reference.compareTo(b.reference));
  }

  static List<AccessoryRequirement> aggregateAccessories(Iterable<AccessoryRequirement> list) {
    final map = <String, AccessoryRequirement>{};
    for (final a in list) {
      final key = '${a.accessoryId ?? a.reference}';
      final e = map[key];
      if (e == null) {
        map[key] = AccessoryRequirement(
          accessoryId: a.accessoryId,
          reference: a.reference,
          name: a.name,
          category: a.category,
          imagePath: a.imagePath,
          unit: a.unit,
          qty: a.qty,
          unitPrice: a.unitPrice,
        )..lines.addAll(a.lines);
      } else {
        e.qty += a.qty;
        e.lines.addAll(a.lines);
      }
    }
    return map.values.toList()..sort((a, b) => a.category.index.compareTo(b.category.index));
  }

  // ---------------------------------------------------------------------
  // Recipe validation (used by the recipe editor before approval)
  // ---------------------------------------------------------------------

  /// Static validation of a recipe: syntax, unknown variables, missing
  /// references. Returns human-readable problems (empty = valid).
  List<String> validateRecipe(Recipe recipe) {
    final problems = <String>[];
    final model = catalog.models[recipe.productModelId];
    final series = catalog.series[recipe.seriesId];
    if (model == null) problems.add('Product model not found');
    if (series == null) problems.add('Series not found');
    final known = <String>{...baseVariableNames};
    if (model != null) known.addAll(model.extraParams.map((e) => e.key));
    final missing = <String>{};
    if (series != null) {
      for (final p in series.params) {
        known.add(p.key);
        if (p.value == null) missing.add(p.key);
      }
    }
    void check(String where, String formula, Set<String> scope, {bool allowEmpty = false}) {
      if (formula.trim().isEmpty) {
        if (!allowEmpty) problems.add('$where: empty formula');
        return;
      }
      final v = FormulaEngine.validate(formula, scope);
      if (!v.ok) {
        problems.add('$where: ${v.error}');
      } else {
        final usesMissing = Formula.parse(formula).variables.intersection(missing);
        if (usesMissing.isNotEmpty) {
          problems.add('$where: missing value for ${usesMissing.join(', ')}');
        }
      }
    }

    for (final v in recipe.variables) {
      if (!FormulaEngine.isValidIdentifier(v.name)) {
        problems.add('Variable "${v.name}": invalid name');
      }
      if (known.contains(v.name) && baseVariableNames.contains(v.name)) {
        problems.add('Variable "${v.name}": reserved name');
      }
      check('Variable ${v.name}', v.formula, known);
      known.add(v.name);
    }
    for (final g in recipe.glassLines) {
      check('Glass "${g.label}" width', g.widthFormula, known);
      check('Glass "${g.label}" height', g.heightFormula, known);
      check('Glass "${g.label}" qty', g.qtyFormula, known);
      check('Glass "${g.label}" condition', g.condition, known, allowEmpty: true);
      if (g.source == GlassSource.fixedType && (g.glassTypeId == null || catalog.glassTypes[g.glassTypeId] == null)) {
        problems.add('Glass "${g.label}": filling type not selected');
      }
    }
    known.addAll(glassVariableNames);
    for (final p in recipe.profileLines) {
      final profile = p.profileId == null ? null : catalog.profiles[p.profileId];
      if (profile == null) problems.add('Profile line "${p.label}": profile not selected');
      final scope = {...known, 'BAR'};
      if (profile?.assemblyAllowance != null) scope.add('PA');
      if (profile?.glassDeduction != null) scope.add('PGD');
      check('Profile "${p.label}" length', p.lengthFormula, scope);
      check('Profile "${p.label}" qty', p.qtyFormula, scope);
      check('Profile "${p.label}" condition', p.condition, scope, allowEmpty: true);
      if (p.angleA <= 0 || p.angleA > 90 || p.angleB <= 0 || p.angleB > 90) {
        problems.add('Profile "${p.label}": angle must be in ]0°, 90°]');
      }
    }
    for (final g in recipe.gasketLines) {
      if (g.gasketId == null || catalog.gaskets[g.gasketId] == null) {
        problems.add('Gasket "${g.label}": gasket not selected');
      }
      check('Gasket "${g.label}" length', g.lengthFormula, known);
      check('Gasket "${g.label}" condition', g.condition, known, allowEmpty: true);
    }
    for (final a in recipe.accessoryLines) {
      if (a.accessoryId == null || catalog.accessories[a.accessoryId] == null) {
        problems.add('Accessory "${a.label}": accessory not selected');
      }
      check('Accessory "${a.label}" qty', a.qtyFormula, known);
      check('Accessory "${a.label}" condition', a.condition, known, allowEmpty: true);
    }
    return problems;
  }
}

String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
