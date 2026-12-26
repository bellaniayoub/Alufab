/// JSON & CSV import/export and local backup helpers.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/app_database.dart';
import '../engine/calc_models.dart';
import '../engine/units.dart';
import '../models/models.dart';

class BackupService {
  /// Directory where exports and backups are staged before sharing or saving.
  static Future<Directory> exportDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'alufab_exports'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static String _stamp() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}${two(n.month)}${two(n.day)}_${two(n.hour)}${two(n.minute)}${two(n.second)}';
  }

  // ---------------------------------------------------------------------------
  // Full Database & SQLite Backup
  // ---------------------------------------------------------------------------

  static Future<File> createSqliteBackup(AppDatabase database) async {
    final dir = await exportDir();
    final path = p.join(dir.path, 'alufab_db_${_stamp()}.db');
    return database.backupSqliteFile(path);
  }

  static Future<File> exportFullJsonFile(AppDatabase database) async {
    final data = await database.exportFullJson();
    final dir = await exportDir();
    final file = File(p.join(dir.path, 'alufab_backup_${_stamp()}.json'));
    return file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
  }

  // ---------------------------------------------------------------------------
  // Profile Library JSON Export / Import
  // ---------------------------------------------------------------------------

  static Future<String> exportProfileLibraryJson(AppDatabase database) async {
    final cat = await database.loadCatalog();
    final payload = {
      'format': 'alufab-profiles',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'series': cat.series.values.map((s) => s.toMap()).toList(),
      'profiles': cat.profiles.values.map((pr) => pr.toMap()).toList(),
      'glass_types': cat.glassTypes.values.map((g) => g.toMap()).toList(),
      'gaskets': cat.gaskets.values.map((g) => g.toMap()).toList(),
      'accessories': cat.accessories.values.map((a) => a.toMap()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static Future<({int seriesAdded, int profilesAdded})> importProfileLibraryJson(
      AppDatabase database, String jsonText) async {
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map<String, dynamic> || decoded['format'] != 'alufab-profiles') {
      throw const FormatException('Invalid profile library JSON');
    }
    final cat = await database.loadCatalog();
    final seriesIdMap = <int, int>{};
    var sAdded = 0, pAdded = 0;

    for (final raw in (decoded['series'] as List? ?? const [])) {
      final s = ProfileSeries.fromMap(Map<String, dynamic>.from(raw as Map));
      final oldId = s.id;
      final existing = cat.series.values
          .where((e) => e.name.toLowerCase() == s.name.toLowerCase())
          .firstOrNull;
      if (existing != null) {
        if (oldId != null) seriesIdMap[oldId] = existing.id!;
      } else {
        s.id = null;
        s.isDemo = false;
        final newId = await database.saveSeries(s);
        if (oldId != null) seriesIdMap[oldId] = newId;
        sAdded++;
      }
    }

    for (final raw in (decoded['profiles'] as List? ?? const [])) {
      final pr = Profile.fromMap(Map<String, dynamic>.from(raw as Map));
      final mappedSeries = seriesIdMap[pr.seriesId];
      if (mappedSeries == null) continue;
      pr.id = null;
      pr.seriesId = mappedSeries;
      pr.isDemo = false;
      await database.saveProfile(pr);
      pAdded++;
    }
    return (seriesAdded: sAdded, profilesAdded: pAdded);
  }

  // ---------------------------------------------------------------------------
  // Single Project JSON Export / Import
  // ---------------------------------------------------------------------------

  static Future<String> exportProjectJson(AppDatabase database, int projectId) async {
    final proj = await database.getProject(projectId);
    if (proj == null) throw StateError('Project not found');
    final items = await database.getProjectItems(projectId);
    final payload = {
      'format': 'alufab-project',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'project': proj.toMap(),
      'items': items.map((e) => e.toMap()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static Future<int> importProjectJson(AppDatabase database, String jsonText) async {
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map<String, dynamic> || decoded['format'] != 'alufab-project') {
      throw const FormatException('Invalid project JSON');
    }
    final proj = Project.fromMap(Map<String, dynamic>.from(decoded['project'] as Map))
      ..id = null
      ..reference = ''
      ..productionConfirmed = false
      ..isDemo = false;
    final newId = await database.saveProject(proj);
    final items = decoded['items'] as List? ?? const [];
    for (var i = 0; i < items.length; i++) {
      final it = ProjectItem.fromMap(Map<String, dynamic>.from(items[i] as Map))
        ..id = null
        ..projectId = newId
        ..sortOrder = i;
      await database.saveProjectItem(it);
    }
    return newId;
  }

  // ---------------------------------------------------------------------------
  // CSV Export & Import
  // ---------------------------------------------------------------------------

  static String _csvCell(Object? v) {
    final s = '${v ?? ''}';
    if (s.contains(';') || s.contains(',') || s.contains('"') || s.contains('\n')) {
      return '"${s.replaceAll('"', '""')}"';
    }
    return s;
  }

  static String _csvRow(List<Object?> cells) => cells.map(_csvCell).join(';');

  static List<List<String>> parseCsv(String text) {
    final lines = const LineSplitter().convert(text).where((l) => l.trim().isNotEmpty).toList();
    if (lines.isEmpty) return const [];
    final sep = lines.first.contains(';') ? ';' : ',';
    final out = <List<String>>[];
    for (final line in lines) {
      final row = <String>[];
      final buf = StringBuffer();
      var inQuotes = false;
      for (var i = 0; i < line.length; i++) {
        final c = line[i];
        if (inQuotes) {
          if (c == '"' && i + 1 < line.length && line[i + 1] == '"') {
            buf.write('"');
            i++;
          } else if (c == '"') {
            inQuotes = false;
          } else {
            buf.write(c);
          }
        } else {
          if (c == '"') {
            inQuotes = true;
          } else if (c == sep) {
            row.add(buf.toString().trim());
            buf.clear();
          } else {
            buf.write(c);
          }
        }
      }
      row.add(buf.toString().trim());
      out.add(row);
    }
    return out;
  }

  static String profilesToCsv(List<Profile> profiles, Map<int, ProfileSeries> seriesById) {
    final sb = StringBuffer();
    sb.writeln(_csvRow([
      'series',
      'reference',
      'name',
      'manufacturer',
      'category',
      'bar_length_mm',
      'weight_kg_m',
      'price_per_m',
      'price_per_bar',
      'cut_angle',
      'assembly_allowance',
      'glass_deduction',
      'colours',
      'verified',
      'notes',
    ]));
    for (final pr in profiles) {
      sb.writeln(_csvRow([
        seriesById[pr.seriesId]?.name ?? '',
        pr.reference,
        pr.name,
        pr.manufacturer,
        pr.category.name,
        pr.barLength,
        pr.weightPerM ?? '',
        pr.pricePerM ?? '',
        pr.pricePerBar ?? '',
        pr.cutAngle,
        pr.assemblyAllowance ?? '',
        pr.glassDeduction ?? '',
        pr.colours.join('|'),
        pr.verified ? '1' : '0',
        pr.notes,
      ]));
    }
    return sb.toString();
  }

  /// Imports profiles from CSV. Creates missing series automatically.
  static Future<({int imported, int skipped})> importProfilesCsv(
      AppDatabase database, String csvText) async {
    final rows = parseCsv(csvText);
    if (rows.length < 2) return (imported: 0, skipped: 0);
    final header = rows.first.map((h) => h.toLowerCase()).toList();
    int col(String name) => header.indexOf(name);
    String val(List<String> r, String name) {
      final i = col(name);
      return (i < 0 || i >= r.length) ? '' : r[i];
    }

    final cat = await database.loadCatalog();
    final seriesByName = <String, int>{
      for (final s in cat.series.values) s.name.toLowerCase(): s.id!,
    };
    var imported = 0, skipped = 0;

    for (var i = 1; i < rows.length; i++) {
      final r = rows[i];
      final ref = val(r, 'reference');
      final name = val(r, 'name');
      final seriesName = val(r, 'series').isEmpty ? 'Série personnalisée' : val(r, 'series');
      if (ref.isEmpty || name.isEmpty) {
        skipped++;
        continue;
      }
      var sid = seriesByName[seriesName.toLowerCase()];
      if (sid == null) {
        sid = await database.saveSeries(ProfileSeries(name: seriesName, kind: 'custom'));
        seriesByName[seriesName.toLowerCase()] = sid;
      }
      final pr = Profile(
        seriesId: sid,
        reference: ref,
        name: name,
        manufacturer: val(r, 'manufacturer'),
        category: enumFromName(ProfileCategory.values, val(r, 'category'), ProfileCategory.other),
        barLength: Units.parseNumber(val(r, 'bar_length_mm')) ?? 6000,
        weightPerM: Units.parseNumber(val(r, 'weight_kg_m')),
        pricePerM: Units.parseNumber(val(r, 'price_per_m')),
        pricePerBar: Units.parseNumber(val(r, 'price_per_bar')),
        cutAngle: Units.parseNumber(val(r, 'cut_angle')) ?? 90,
        assemblyAllowance: Units.parseNumber(val(r, 'assembly_allowance')),
        glassDeduction: Units.parseNumber(val(r, 'glass_deduction')),
        colours: val(r, 'colours').isEmpty
            ? []
            : val(r, 'colours').split('|').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
        verified: val(r, 'verified') == '1' || val(r, 'verified').toLowerCase() == 'true',
        notes: val(r, 'notes'),
      );
      await database.saveProfile(pr);
      imported++;
    }
    return (imported: imported, skipped: skipped);
  }

  static String cutListToCsv(List<CutListRow> rows) {
    final sb = StringBuffer();
    sb.writeln(_csvRow([
      'Reference',
      'Profile',
      'Element',
      'Colour',
      'Finish',
      'Length_mm',
      'Qty',
      'Angle_A',
      'Angle_B',
      'Total_m',
      'Weight_kg',
      'Cost',
    ]));
    for (final r in rows) {
      sb.writeln(_csvRow([
        r.reference,
        r.profileName,
        r.lineLabel,
        r.colour,
        r.finish,
        r.length.toStringAsFixed(1),
        r.qty,
        r.angleA.toStringAsFixed(0),
        r.angleB.toStringAsFixed(0),
        (r.totalLength / 1000).toStringAsFixed(3),
        r.weight?.toStringAsFixed(3) ?? '',
        r.cost?.toStringAsFixed(2) ?? '',
      ]));
    }
    return sb.toString();
  }

  static String glassListToCsv(List<GlassPiece> rows) {
    final sb = StringBuffer();
    sb.writeln(_csvRow([
      'Glass',
      'Thickness_mm',
      'Width_mm',
      'Height_mm',
      'Qty',
      'Area_m2',
      'Weight_kg',
      'Cost',
      'Items',
    ]));
    for (final g in rows) {
      sb.writeln(_csvRow([
        g.glassName,
        g.thickness,
        g.width.toStringAsFixed(1),
        g.height.toStringAsFixed(1),
        g.qty,
        g.area.toStringAsFixed(3),
        g.weight.toStringAsFixed(2),
        g.cost.toStringAsFixed(2),
        g.items.join(' / '),
      ]));
    }
    return sb.toString();
  }

  static String inventoryToCsv(List<StockItem> items) {
    final sb = StringBuffer();
    sb.writeln(_csvRow([
      'Type',
      'Reference',
      'Name',
      'Colour',
      'Finish',
      'Length_mm',
      'Width_mm',
      'Height_mm',
      'Quantity',
      'UnitPrice',
      'Location',
      'Notes',
    ]));
    for (final s in items) {
      sb.writeln(_csvRow([
        s.type.name,
        s.reference,
        s.name,
        s.colour,
        s.finish,
        s.length,
        s.width,
        s.height,
        s.quantity,
        s.unitPrice,
        s.location,
        s.notes,
      ]));
    }
    return sb.toString();
  }

  static Future<File> writeTempTextFile(String fileName, String content) async {
    final dir = await exportDir();
    final f = File(p.join(dir.path, fileName));
    return f.writeAsString(content, encoding: utf8);
  }
}
