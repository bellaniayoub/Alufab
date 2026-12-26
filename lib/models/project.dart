/// Projects, project items and inventory entities.
library;

import 'dart:convert';

import 'catalog.dart';
import 'enums.dart';

class CostSettings {
  double labour;
  double transport;
  double extras;
  double wastePercent;
  double marginPercent;
  PricingMode mode;
  double taxPercent;
  bool applyTax;
  double discountPercent;

  CostSettings({
    this.labour = 0,
    this.transport = 0,
    this.extras = 0,
    this.wastePercent = 0,
    this.marginPercent = 25,
    this.mode = PricingMode.markup,
    this.taxPercent = 20,
    this.applyTax = true,
    this.discountPercent = 0,
  });

  Map<String, dynamic> toJson() => {
        'labour': labour,
        'transport': transport,
        'extras': extras,
        'wastePercent': wastePercent,
        'marginPercent': marginPercent,
        'mode': mode.name,
        'taxPercent': taxPercent,
        'applyTax': applyTax,
        'discountPercent': discountPercent,
      };

  factory CostSettings.fromJson(Map<String, dynamic> j) => CostSettings(
        labour: parseDouble(j['labour']),
        transport: parseDouble(j['transport']),
        extras: parseDouble(j['extras']),
        wastePercent: parseDouble(j['wastePercent']),
        marginPercent: parseDouble(j['marginPercent'], 25),
        mode: enumFromName(PricingMode.values, j['mode'] as String?, PricingMode.markup),
        taxPercent: parseDouble(j['taxPercent'], 20),
        applyTax: j['applyTax'] == null ? true : parseBool(j['applyTax']),
        discountPercent: parseDouble(j['discountPercent']),
      );

  CostSettings copy() => CostSettings.fromJson(toJson());
}

class Project {
  int? id;
  String reference;
  String name;
  String customerName;
  String customerPhone;
  String customerAddress;
  String customerEmail;
  ProjectStatus status;
  DateTime createdAt;
  DateTime updatedAt;
  String notes;
  CostSettings costs;
  String quotationNumber;
  DateTime? quotationDate;
  bool productionConfirmed;
  bool isDemo;

  Project({
    this.id,
    this.reference = '',
    required this.name,
    this.customerName = '',
    this.customerPhone = '',
    this.customerAddress = '',
    this.customerEmail = '',
    this.status = ProjectStatus.draft,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.notes = '',
    CostSettings? costs,
    this.quotationNumber = '',
    this.quotationDate,
    this.productionConfirmed = false,
    this.isDemo = false,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now(),
        costs = costs ?? CostSettings();

  Map<String, dynamic> toMap() => {
        'id': id,
        'reference': reference,
        'name': name,
        'customer_name': customerName,
        'customer_phone': customerPhone,
        'customer_address': customerAddress,
        'customer_email': customerEmail,
        'status': status.name,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'notes': notes,
        'costs': jsonEncode(costs.toJson()),
        'quotation_number': quotationNumber,
        'quotation_date': quotationDate?.toIso8601String(),
        'production_confirmed': productionConfirmed ? 1 : 0,
        'is_demo': isDemo ? 1 : 0,
      };

  factory Project.fromMap(Map<String, dynamic> m) => Project(
        id: parseIntOrNull(m['id']),
        reference: parseString(m['reference']),
        name: parseString(m['name']),
        customerName: parseString(m['customer_name']),
        customerPhone: parseString(m['customer_phone']),
        customerAddress: parseString(m['customer_address']),
        customerEmail: parseString(m['customer_email']),
        status: enumFromName(ProjectStatus.values, m['status'] as String?, ProjectStatus.draft),
        createdAt: DateTime.tryParse(parseString(m['created_at'])) ?? DateTime.now(),
        updatedAt: DateTime.tryParse(parseString(m['updated_at'])) ?? DateTime.now(),
        notes: parseString(m['notes']),
        costs: CostSettings.fromJson(parseJsonMap(m['costs'])),
        quotationNumber: parseString(m['quotation_number']),
        quotationDate: m['quotation_date'] == null ? null : DateTime.tryParse(m['quotation_date'].toString()),
        productionConfirmed: parseBool(m['production_confirmed']),
        isDemo: parseBool(m['is_demo']),
      );
}

/// One product line of a project (e.g. "Fenêtre cuisine, 2 vantaux, ×3").
class ProjectItem {
  int? id;
  int projectId;
  int productModelId;
  int? seriesId;
  String label;
  double width;
  double height;
  double depth;
  int quantity;
  int panels;
  int tracks;
  String openingDirection;
  String frameType;
  int? glassTypeId;
  double? glassThickness;
  String colour;
  String finish;
  int shelves;
  int compartments;
  int doors;
  int? backPanelTypeId;
  int? shelfMaterialId;
  double glassAdjustW;
  double glassAdjustH;

  /// Values for the product model's extra parameters (TH, SPW …).
  Map<String, double> extra;
  String options;
  String notes;
  int sortOrder;

  ProjectItem({
    this.id,
    this.projectId = 0,
    required this.productModelId,
    this.seriesId,
    this.label = '',
    this.width = 1200,
    this.height = 1200,
    this.depth = 0,
    this.quantity = 1,
    this.panels = 1,
    this.tracks = 0,
    this.openingDirection = 'left',
    this.frameType = 'standard',
    this.glassTypeId,
    this.glassThickness,
    this.colour = '',
    this.finish = '',
    this.shelves = 0,
    this.compartments = 1,
    this.doors = 0,
    this.backPanelTypeId,
    this.shelfMaterialId,
    this.glassAdjustW = 0,
    this.glassAdjustH = 0,
    Map<String, double>? extra,
    this.options = '',
    this.notes = '',
    this.sortOrder = 0,
  }) : extra = extra ?? {};

  Map<String, dynamic> toMap() => {
        'id': id,
        'project_id': projectId,
        'product_model_id': productModelId,
        'series_id': seriesId,
        'label': label,
        'width': width,
        'height': height,
        'depth': depth,
        'quantity': quantity,
        'panels': panels,
        'tracks': tracks,
        'opening_direction': openingDirection,
        'frame_type': frameType,
        'glass_type_id': glassTypeId,
        'glass_thickness': glassThickness,
        'colour': colour,
        'finish': finish,
        'shelves': shelves,
        'compartments': compartments,
        'doors': doors,
        'back_panel_type_id': backPanelTypeId,
        'shelf_material_id': shelfMaterialId,
        'glass_adjust_w': glassAdjustW,
        'glass_adjust_h': glassAdjustH,
        'extra': jsonEncode(extra),
        'options': options,
        'notes': notes,
        'sort_order': sortOrder,
      };

  factory ProjectItem.fromMap(Map<String, dynamic> m) => ProjectItem(
        id: parseIntOrNull(m['id']),
        projectId: parseInt(m['project_id']),
        productModelId: parseInt(m['product_model_id']),
        seriesId: parseIntOrNull(m['series_id']),
        label: parseString(m['label']),
        width: parseDouble(m['width']),
        height: parseDouble(m['height']),
        depth: parseDouble(m['depth']),
        quantity: parseInt(m['quantity'], 1),
        panels: parseInt(m['panels'], 1),
        tracks: parseInt(m['tracks']),
        openingDirection: parseString(m['opening_direction']),
        frameType: parseString(m['frame_type']),
        glassTypeId: parseIntOrNull(m['glass_type_id']),
        glassThickness: parseDoubleOrNull(m['glass_thickness']),
        colour: parseString(m['colour']),
        finish: parseString(m['finish']),
        shelves: parseInt(m['shelves']),
        compartments: parseInt(m['compartments'], 1),
        doors: parseInt(m['doors']),
        backPanelTypeId: parseIntOrNull(m['back_panel_type_id']),
        shelfMaterialId: parseIntOrNull(m['shelf_material_id']),
        glassAdjustW: parseDouble(m['glass_adjust_w']),
        glassAdjustH: parseDouble(m['glass_adjust_h']),
        extra: parseJsonMap(m['extra']).map((k, v) => MapEntry(k, parseDouble(v))),
        options: parseString(m['options']),
        notes: parseString(m['notes']),
        sortOrder: parseInt(m['sort_order']),
      );

  ProjectItem copy() => ProjectItem.fromMap(toMap());
}

/// Inventory record: full bars, offcuts, glass sheets, gaskets, accessories.
class StockItem {
  int? id;
  StockType type;
  String reference;
  int? refId;
  String name;
  String colour;
  String finish;

  /// Length in mm (bars, offcuts) or metres (gaskets).
  double length;
  double width;
  double height;
  double quantity;
  double unitPrice;
  String location;
  String notes;
  int? sourceProjectId;
  DateTime createdAt;

  StockItem({
    this.id,
    required this.type,
    required this.reference,
    this.refId,
    this.name = '',
    this.colour = '',
    this.finish = '',
    this.length = 0,
    this.width = 0,
    this.height = 0,
    this.quantity = 0,
    this.unitPrice = 0,
    this.location = '',
    this.notes = '',
    this.sourceProjectId,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'type': type.name,
        'reference': reference,
        'ref_id': refId,
        'name': name,
        'colour': colour,
        'finish': finish,
        'length': length,
        'width': width,
        'height': height,
        'quantity': quantity,
        'unit_price': unitPrice,
        'location': location,
        'notes': notes,
        'source_project_id': sourceProjectId,
        'created_at': createdAt.toIso8601String(),
      };

  factory StockItem.fromMap(Map<String, dynamic> m) => StockItem(
        id: parseIntOrNull(m['id']),
        type: enumFromName(StockType.values, m['type'] as String?, StockType.accessory),
        reference: parseString(m['reference']),
        refId: parseIntOrNull(m['ref_id']),
        name: parseString(m['name']),
        colour: parseString(m['colour']),
        finish: parseString(m['finish']),
        length: parseDouble(m['length']),
        width: parseDouble(m['width']),
        height: parseDouble(m['height']),
        quantity: parseDouble(m['quantity']),
        unitPrice: parseDouble(m['unit_price']),
        location: parseString(m['location']),
        notes: parseString(m['notes']),
        sourceProjectId: parseIntOrNull(m['source_project_id']),
        createdAt: DateTime.tryParse(parseString(m['created_at'])) ?? DateTime.now(),
      );
}
