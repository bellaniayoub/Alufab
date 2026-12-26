/// Catalogue entities: aluminium series, profiles, fillings (glass), gaskets,
/// accessories, product models and calculation recipes.
library;

import 'dart:convert';

import 'enums.dart';

double? _d(Object? v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.replaceAll(',', '.'));
  return null;
}

double _dd(Object? v, [double def = 0]) => _d(v) ?? def;
int _ii(Object? v, [int def = 0]) {
  if (v == null) return def;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? def;
}

int? _iN(Object? v) => v == null ? null : _ii(v);
bool _bb(Object? v) => v == true || v == 1 || v == '1' || v == 'true';
String _ss(Object? v) => v?.toString() ?? '';

List<dynamic> _jsonList(Object? v) {
  if (v == null) return const [];
  if (v is List) return v;
  if (v is String && v.isNotEmpty) {
    final d = jsonDecode(v);
    if (d is List) return d;
  }
  return const [];
}

Map<String, dynamic> _jsonMap(Object? v) {
  if (v == null) return {};
  if (v is Map) return Map<String, dynamic>.from(v);
  if (v is String && v.isNotEmpty) {
    final d = jsonDecode(v);
    if (d is Map) return Map<String, dynamic>.from(d);
  }
  return {};
}

// Helpers exported for other model files.
double? parseDoubleOrNull(Object? v) => _d(v);
double parseDouble(Object? v, [double def = 0]) => _dd(v, def);
int parseInt(Object? v, [int def = 0]) => _ii(v, def);
int? parseIntOrNull(Object? v) => _iN(v);
bool parseBool(Object? v) => _bb(v);
String parseString(Object? v) => _ss(v);
List<dynamic> parseJsonList(Object? v) => _jsonList(v);
Map<String, dynamic> parseJsonMap(Object? v) => _jsonMap(v);

/// A user/manufacturer rule value (deduction, clearance, overlap …) attached to
/// a series. `value == null` means "not yet provided" and any formula that
/// uses it will fail with a "missing deduction" error.
class SeriesParam {
  String key;
  double? value;
  String label;
  String unit;
  bool verified;
  String source;

  SeriesParam({
    required this.key,
    this.value,
    this.label = '',
    this.unit = 'mm',
    this.verified = false,
    this.source = '',
  });

  SeriesParam copy() => SeriesParam.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'key': key,
        'value': value,
        'label': label,
        'unit': unit,
        'verified': verified,
        'source': source,
      };

  factory SeriesParam.fromJson(Map<String, dynamic> j) => SeriesParam(
        key: _ss(j['key']),
        value: _d(j['value']),
        label: _ss(j['label']),
        unit: j['unit'] == null ? 'mm' : _ss(j['unit']),
        verified: _bb(j['verified']),
        source: _ss(j['source']),
      );
}

/// An aluminium series (organisational category, e.g. "Série 40").
class ProfileSeries {
  int? id;
  String name;
  String manufacturer;
  String kind; // hinged | sliding | cabinet | mixed | custom
  String notes;
  bool isDemo;
  List<SeriesParam> params;

  ProfileSeries({
    this.id,
    required this.name,
    this.manufacturer = '',
    this.kind = 'mixed',
    this.notes = '',
    this.isDemo = false,
    List<SeriesParam>? params,
  }) : params = params ?? [];

  /// True when every parameter has a value and is marked verified.
  bool get fullyVerified => params.every((p) => p.value != null && p.verified);
  int get missingCount => params.where((p) => p.value == null).length;
  int get unverifiedCount => params.where((p) => !p.verified).length;

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'manufacturer': manufacturer,
        'kind': kind,
        'notes': notes,
        'is_demo': isDemo ? 1 : 0,
        'params': jsonEncode(params.map((e) => e.toJson()).toList()),
      };

  factory ProfileSeries.fromMap(Map<String, dynamic> m) => ProfileSeries(
        id: _iN(m['id']),
        name: _ss(m['name']),
        manufacturer: _ss(m['manufacturer']),
        kind: m['kind'] == null ? 'mixed' : _ss(m['kind']),
        notes: _ss(m['notes']),
        isDemo: _bb(m['is_demo']),
        params: _jsonList(m['params'])
            .map((e) => SeriesParam.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );

  ProfileSeries copy() => ProfileSeries.fromMap(toMap());
}

class Profile {
  int? id;
  int seriesId;
  String reference;
  String name;
  String manufacturer;
  ProfileCategory category;
  String? imagePath;
  double barLength;
  double? weightPerM;
  double? pricePerM;
  double? pricePerBar;
  double cutAngle;
  double? assemblyAllowance;
  double? glassDeduction;
  String compatibleAccessories;
  String compatibleGaskets;
  List<String> colours;
  bool verified;
  String notes;
  bool isDemo;

  Profile({
    this.id,
    required this.seriesId,
    required this.reference,
    required this.name,
    this.manufacturer = '',
    this.category = ProfileCategory.frame,
    this.imagePath,
    this.barLength = 6000,
    this.weightPerM,
    this.pricePerM,
    this.pricePerBar,
    this.cutAngle = 45,
    this.assemblyAllowance,
    this.glassDeduction,
    this.compatibleAccessories = '',
    this.compatibleGaskets = '',
    List<String>? colours,
    this.verified = false,
    this.notes = '',
    this.isDemo = false,
  }) : colours = colours ?? [];

  /// Effective price per metre (derived from bar price if needed).
  double? get effectivePricePerM {
    if (pricePerM != null) return pricePerM;
    if (pricePerBar != null && barLength > 0) return pricePerBar! / (barLength / 1000);
    return null;
  }

  /// Effective price for one full bar.
  double? get effectivePricePerBar {
    if (pricePerBar != null) return pricePerBar;
    if (pricePerM != null) return pricePerM! * barLength / 1000;
    return null;
  }

  /// List of fields still missing (used to flag incomplete data).
  List<String> get missingFields {
    final m = <String>[];
    if (weightPerM == null) m.add('weightPerM');
    if (effectivePricePerM == null) m.add('price');
    if (barLength <= 0) m.add('barLength');
    return m;
  }

  bool get isComplete => missingFields.isEmpty;

  Map<String, dynamic> toMap() => {
        'id': id,
        'series_id': seriesId,
        'reference': reference,
        'name': name,
        'manufacturer': manufacturer,
        'category': category.name,
        'image_path': imagePath,
        'bar_length': barLength,
        'weight_per_m': weightPerM,
        'price_per_m': pricePerM,
        'price_per_bar': pricePerBar,
        'cut_angle': cutAngle,
        'assembly_allowance': assemblyAllowance,
        'glass_deduction': glassDeduction,
        'compatible_accessories': compatibleAccessories,
        'compatible_gaskets': compatibleGaskets,
        'colours': jsonEncode(colours),
        'verified': verified ? 1 : 0,
        'notes': notes,
        'is_demo': isDemo ? 1 : 0,
      };

  factory Profile.fromMap(Map<String, dynamic> m) => Profile(
        id: _iN(m['id']),
        seriesId: _ii(m['series_id']),
        reference: _ss(m['reference']),
        name: _ss(m['name']),
        manufacturer: _ss(m['manufacturer']),
        category: enumFromName(ProfileCategory.values, m['category'] as String?, ProfileCategory.other),
        imagePath: m['image_path'] as String?,
        barLength: _dd(m['bar_length'], 6000),
        weightPerM: _d(m['weight_per_m']),
        pricePerM: _d(m['price_per_m']),
        pricePerBar: _d(m['price_per_bar']),
        cutAngle: _dd(m['cut_angle'], 90),
        assemblyAllowance: _d(m['assembly_allowance']),
        glassDeduction: _d(m['glass_deduction']),
        compatibleAccessories: _ss(m['compatible_accessories']),
        compatibleGaskets: _ss(m['compatible_gaskets']),
        colours: _jsonList(m['colours']).map((e) => e.toString()).toList(),
        verified: _bb(m['verified']),
        notes: _ss(m['notes']),
        isDemo: _bb(m['is_demo']),
      );

  Profile copy() => Profile.fromMap(toMap());
}

/// Glass or other filling material (ACP, mirror, panel …).
class GlassType {
  int? id;
  String name;
  FillingKind kind;
  double thickness;
  String composition;
  double pricePerM2;
  double weightPerM2;
  bool isDemo;
  String notes;

  GlassType({
    this.id,
    required this.name,
    this.kind = FillingKind.single,
    this.thickness = 4,
    this.composition = '',
    this.pricePerM2 = 0,
    this.weightPerM2 = 0,
    this.isDemo = false,
    this.notes = '',
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'thickness': thickness,
        'composition': composition,
        'price_per_m2': pricePerM2,
        'weight_per_m2': weightPerM2,
        'is_demo': isDemo ? 1 : 0,
        'notes': notes,
      };

  factory GlassType.fromMap(Map<String, dynamic> m) => GlassType(
        id: _iN(m['id']),
        name: _ss(m['name']),
        kind: enumFromName(FillingKind.values, m['kind'] as String?, FillingKind.custom),
        thickness: _dd(m['thickness']),
        composition: _ss(m['composition']),
        pricePerM2: _dd(m['price_per_m2']),
        weightPerM2: _dd(m['weight_per_m2']),
        isDemo: _bb(m['is_demo']),
        notes: _ss(m['notes']),
      );
}

class Gasket {
  int? id;
  String reference;
  String name;
  GasketType type;
  String compatibleProfiles;
  double pricePerM;
  double wastePercent;
  double? rollLength;
  bool isDemo;
  String notes;

  Gasket({
    this.id,
    required this.reference,
    required this.name,
    this.type = GasketType.glazing,
    this.compatibleProfiles = '',
    this.pricePerM = 0,
    this.wastePercent = 5,
    this.rollLength,
    this.isDemo = false,
    this.notes = '',
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'reference': reference,
        'name': name,
        'type': type.name,
        'compatible_profiles': compatibleProfiles,
        'price_per_m': pricePerM,
        'waste_percent': wastePercent,
        'roll_length': rollLength,
        'is_demo': isDemo ? 1 : 0,
        'notes': notes,
      };

  factory Gasket.fromMap(Map<String, dynamic> m) => Gasket(
        id: _iN(m['id']),
        reference: _ss(m['reference']),
        name: _ss(m['name']),
        type: enumFromName(GasketType.values, m['type'] as String?, GasketType.epdm),
        compatibleProfiles: _ss(m['compatible_profiles']),
        pricePerM: _dd(m['price_per_m']),
        wastePercent: _dd(m['waste_percent']),
        rollLength: _d(m['roll_length']),
        isDemo: _bb(m['is_demo']),
        notes: _ss(m['notes']),
      );
}

class Accessory {
  int? id;
  String reference;
  String name;
  AccessoryCategory category;
  String? imagePath;
  double unitPrice;
  String unit;
  String compatibility;
  bool isDemo;
  String notes;

  Accessory({
    this.id,
    required this.reference,
    required this.name,
    this.category = AccessoryCategory.other,
    this.imagePath,
    this.unitPrice = 0,
    this.unit = 'pcs',
    this.compatibility = '',
    this.isDemo = false,
    this.notes = '',
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'reference': reference,
        'name': name,
        'category': category.name,
        'image_path': imagePath,
        'unit_price': unitPrice,
        'unit': unit,
        'compatibility': compatibility,
        'is_demo': isDemo ? 1 : 0,
        'notes': notes,
      };

  factory Accessory.fromMap(Map<String, dynamic> m) => Accessory(
        id: _iN(m['id']),
        reference: _ss(m['reference']),
        name: _ss(m['name']),
        category: enumFromName(AccessoryCategory.values, m['category'] as String?, AccessoryCategory.other),
        imagePath: m['image_path'] as String?,
        unitPrice: _dd(m['unit_price']),
        unit: m['unit'] == null ? 'pcs' : _ss(m['unit']),
        compatibility: _ss(m['compatibility']),
        isDemo: _bb(m['is_demo']),
        notes: _ss(m['notes']),
      );
}

/// Additional numeric input required by a product model (e.g. transom
/// height `TH`, side-panel width `SPW`).
class ExtraParam {
  String key;
  String labelFr;
  String labelEn;
  String labelAr;
  double defaultValue;

  ExtraParam({
    required this.key,
    required this.labelFr,
    this.labelEn = '',
    this.labelAr = '',
    this.defaultValue = 0,
  });

  String label(String lang) {
    if (lang == 'ar' && labelAr.isNotEmpty) return labelAr;
    if (lang == 'en' && labelEn.isNotEmpty) return labelEn;
    return labelFr;
  }

  Map<String, dynamic> toJson() =>
      {'key': key, 'fr': labelFr, 'en': labelEn, 'ar': labelAr, 'default': defaultValue};

  factory ExtraParam.fromJson(Map<String, dynamic> j) => ExtraParam(
        key: _ss(j['key']),
        labelFr: _ss(j['fr']),
        labelEn: _ss(j['en']),
        labelAr: _ss(j['ar']),
        defaultValue: _dd(j['default']),
      );
}

/// A product model (template) such as "Fenêtre 2 vantaux".
class ProductModel {
  int? id;
  String code;
  ProductCategory category;
  DrawingType drawingType;
  String nameFr;
  String nameEn;
  String nameAr;

  /// Default values: N (panels), K (tracks), ND (doors), S (shelves),
  /// C (compartments), W, H, D.
  Map<String, dynamic> defaults;

  /// Drawing flags: door, transom, sidePanel, panelFill, glassFront,
  /// slidingDoors, wall, base.
  Map<String, dynamic> flags;
  List<ExtraParam> extraParams;
  bool builtIn;

  ProductModel({
    this.id,
    required this.code,
    required this.category,
    required this.drawingType,
    required this.nameFr,
    this.nameEn = '',
    this.nameAr = '',
    Map<String, dynamic>? defaults,
    Map<String, dynamic>? flags,
    List<ExtraParam>? extraParams,
    this.builtIn = true,
  })  : defaults = defaults ?? {},
        flags = flags ?? {},
        extraParams = extraParams ?? [];

  String name(String lang) {
    if (lang == 'ar' && nameAr.isNotEmpty) return nameAr;
    if (lang == 'en' && nameEn.isNotEmpty) return nameEn;
    return nameFr;
  }

  bool flag(String k) => flags[k] == true;
  double def(String k, double fallback) => _d(defaults[k]) ?? fallback;
  bool get isCabinet => drawingType == DrawingType.cabinet;

  Map<String, dynamic> toMap() => {
        'id': id,
        'code': code,
        'category': category.name,
        'drawing_type': drawingType.name,
        'name_fr': nameFr,
        'name_en': nameEn,
        'name_ar': nameAr,
        'defaults': jsonEncode(defaults),
        'flags': jsonEncode(flags),
        'extra_params': jsonEncode(extraParams.map((e) => e.toJson()).toList()),
        'built_in': builtIn ? 1 : 0,
      };

  factory ProductModel.fromMap(Map<String, dynamic> m) => ProductModel(
        id: _iN(m['id']),
        code: _ss(m['code']),
        category: enumFromName(ProductCategory.values, m['category'] as String?, ProductCategory.window),
        drawingType: enumFromName(DrawingType.values, m['drawing_type'] as String?, DrawingType.fixed),
        nameFr: _ss(m['name_fr']),
        nameEn: _ss(m['name_en']),
        nameAr: _ss(m['name_ar']),
        defaults: _jsonMap(m['defaults']),
        flags: _jsonMap(m['flags']),
        extraParams: _jsonList(m['extra_params'])
            .map((e) => ExtraParam.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        builtIn: _bb(m['built_in']),
      );
}

// ---------------------------------------------------------------------------
// Recipes: configurable formulas per (product model, series)
// ---------------------------------------------------------------------------

class RecipeVariable {
  String name;
  String formula;
  String description;
  RecipeVariable({required this.name, required this.formula, this.description = ''});
  Map<String, dynamic> toJson() => {'name': name, 'formula': formula, 'description': description};
  factory RecipeVariable.fromJson(Map<String, dynamic> j) => RecipeVariable(
      name: _ss(j['name']), formula: _ss(j['formula']), description: _ss(j['description']));
}

class ProfileLine {
  String label;
  int? profileId;
  String lengthFormula;
  String qtyFormula;
  double angleA;
  double angleB;
  String condition;

  ProfileLine({
    required this.label,
    this.profileId,
    required this.lengthFormula,
    this.qtyFormula = '1',
    this.angleA = 90,
    this.angleB = 90,
    this.condition = '',
  });

  Map<String, dynamic> toJson() => {
        'label': label,
        'profileId': profileId,
        'length': lengthFormula,
        'qty': qtyFormula,
        'angleA': angleA,
        'angleB': angleB,
        'condition': condition,
      };

  factory ProfileLine.fromJson(Map<String, dynamic> j) => ProfileLine(
        label: _ss(j['label']),
        profileId: _iN(j['profileId']),
        lengthFormula: _ss(j['length']),
        qtyFormula: j['qty'] == null ? '1' : _ss(j['qty']),
        angleA: _dd(j['angleA'], 90),
        angleB: _dd(j['angleB'], 90),
        condition: _ss(j['condition']),
      );
}

class GlassLine {
  String label;
  GlassSource source;
  int? glassTypeId;
  String widthFormula;
  String heightFormula;
  String qtyFormula;
  String condition;

  GlassLine({
    required this.label,
    this.source = GlassSource.item,
    this.glassTypeId,
    required this.widthFormula,
    required this.heightFormula,
    this.qtyFormula = '1',
    this.condition = '',
  });

  Map<String, dynamic> toJson() => {
        'label': label,
        'source': source.name,
        'glassTypeId': glassTypeId,
        'width': widthFormula,
        'height': heightFormula,
        'qty': qtyFormula,
        'condition': condition,
      };

  factory GlassLine.fromJson(Map<String, dynamic> j) => GlassLine(
        label: _ss(j['label']),
        source: enumFromName(GlassSource.values, j['source'] as String?, GlassSource.item),
        glassTypeId: _iN(j['glassTypeId']),
        widthFormula: _ss(j['width']),
        heightFormula: _ss(j['height']),
        qtyFormula: j['qty'] == null ? '1' : _ss(j['qty']),
        condition: _ss(j['condition']),
      );
}

class GasketLine {
  String label;
  int? gasketId;

  /// Net gasket length in mm for ONE product unit.
  String lengthFormula;
  String condition;

  GasketLine({required this.label, this.gasketId, required this.lengthFormula, this.condition = ''});

  Map<String, dynamic> toJson() =>
      {'label': label, 'gasketId': gasketId, 'length': lengthFormula, 'condition': condition};

  factory GasketLine.fromJson(Map<String, dynamic> j) => GasketLine(
        label: _ss(j['label']),
        gasketId: _iN(j['gasketId']),
        lengthFormula: _ss(j['length']),
        condition: _ss(j['condition']),
      );
}

class AccessoryLine {
  String label;
  int? accessoryId;

  /// Quantity for ONE product unit.
  String qtyFormula;
  String condition;

  AccessoryLine({required this.label, this.accessoryId, required this.qtyFormula, this.condition = ''});

  Map<String, dynamic> toJson() =>
      {'label': label, 'accessoryId': accessoryId, 'qty': qtyFormula, 'condition': condition};

  factory AccessoryLine.fromJson(Map<String, dynamic> j) => AccessoryLine(
        label: _ss(j['label']),
        accessoryId: _iN(j['accessoryId']),
        qtyFormula: _ss(j['qty']),
        condition: _ss(j['condition']),
      );
}

/// A calculation recipe: the complete set of workshop formulas that turn a
/// product's dimensions into a cutting list, glass list, gaskets and
/// accessories for ONE (product model, series) combination.
class Recipe {
  int? id;
  int productModelId;
  int seriesId;
  String name;
  List<RecipeVariable> variables;
  List<ProfileLine> profileLines;
  List<GlassLine> glassLines;
  List<GasketLine> gasketLines;
  List<AccessoryLine> accessoryLines;
  bool approved;
  String approvedBy;
  DateTime? approvedAt;
  String notes;
  bool isDemo;

  Recipe({
    this.id,
    required this.productModelId,
    required this.seriesId,
    required this.name,
    List<RecipeVariable>? variables,
    List<ProfileLine>? profileLines,
    List<GlassLine>? glassLines,
    List<GasketLine>? gasketLines,
    List<AccessoryLine>? accessoryLines,
    this.approved = false,
    this.approvedBy = '',
    this.approvedAt,
    this.notes = '',
    this.isDemo = false,
  })  : variables = variables ?? [],
        profileLines = profileLines ?? [],
        glassLines = glassLines ?? [],
        gasketLines = gasketLines ?? [],
        accessoryLines = accessoryLines ?? [];

  Map<String, dynamic> toMap() => {
        'id': id,
        'product_model_id': productModelId,
        'series_id': seriesId,
        'name': name,
        'variables': jsonEncode(variables.map((e) => e.toJson()).toList()),
        'profile_lines': jsonEncode(profileLines.map((e) => e.toJson()).toList()),
        'glass_lines': jsonEncode(glassLines.map((e) => e.toJson()).toList()),
        'gasket_lines': jsonEncode(gasketLines.map((e) => e.toJson()).toList()),
        'accessory_lines': jsonEncode(accessoryLines.map((e) => e.toJson()).toList()),
        'approved': approved ? 1 : 0,
        'approved_by': approvedBy,
        'approved_at': approvedAt?.toIso8601String(),
        'notes': notes,
        'is_demo': isDemo ? 1 : 0,
      };

  factory Recipe.fromMap(Map<String, dynamic> m) => Recipe(
        id: _iN(m['id']),
        productModelId: _ii(m['product_model_id']),
        seriesId: _ii(m['series_id']),
        name: _ss(m['name']),
        variables: _jsonList(m['variables'])
            .map((e) => RecipeVariable.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        profileLines: _jsonList(m['profile_lines'])
            .map((e) => ProfileLine.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        glassLines: _jsonList(m['glass_lines'])
            .map((e) => GlassLine.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        gasketLines: _jsonList(m['gasket_lines'])
            .map((e) => GasketLine.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        accessoryLines: _jsonList(m['accessory_lines'])
            .map((e) => AccessoryLine.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        approved: _bb(m['approved']),
        approvedBy: _ss(m['approved_by']),
        approvedAt: m['approved_at'] == null ? null : DateTime.tryParse(m['approved_at'].toString()),
        notes: _ss(m['notes']),
        isDemo: _bb(m['is_demo']),
      );

  Recipe copy() => Recipe.fromMap(toMap());
}
