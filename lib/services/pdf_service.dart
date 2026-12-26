/// Professional PDF generation (offline fonts, French/Arabic/English, embedded
/// 2D technical drawings, visual bar cutting diagrams) and sharing/printing.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../drawing/technical_drawing.dart';
import '../engine/calc_models.dart';
import '../engine/cutting_optimizer.dart';
import '../engine/project_services.dart';
import '../engine/units.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import 'backup_service.dart';

class _PdfFonts {
  final pw.Font regular;
  final pw.Font bold;
  final pw.Font arabicRegular;
  final pw.Font arabicBold;

  _PdfFonts(this.regular, this.bold, this.arabicRegular, this.arabicBold);
}

class PdfService {
  static _PdfFonts? _cachedFonts;

  static Future<_PdfFonts> _loadFonts() async {
    if (_cachedFonts != null) return _cachedFonts!;
    final reg = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-Regular.ttf'));
    final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-Bold.ttf'));
    final arReg = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoNaskhArabic-Regular.ttf'));
    final arBold = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoNaskhArabic-Bold.ttf'));
    _cachedFonts = _PdfFonts(reg, bold, arReg, arBold);
    return _cachedFonts!;
  }

  static pw.ThemeData _theme(_PdfFonts f, bool rtl) => pw.ThemeData.withFont(
        base: rtl ? f.arabicRegular : f.regular,
        bold: rtl ? f.arabicBold : f.bold,
        fontFallback: rtl ? [f.regular, f.bold] : [f.arabicRegular, f.arabicBold],
      );

  static Future<pw.MemoryImage?> _loadLogo(String? logoPath) async {
    if (logoPath == null || logoPath.isEmpty) return null;
    final file = File(logoPath);
    if (!await file.exists()) return null;
    try {
      return pw.MemoryImage(await file.readAsBytes());
    } catch (_) {
      return null;
    }
  }

  static const _navy = PdfColor.fromInt(0xFF16324F);
  static const _slate = PdfColor.fromInt(0xFF475569);
  static const _lightBg = PdfColor.fromInt(0xFFF1F5F9);
  static const _border = PdfColor.fromInt(0xFFCBD5E1);
  static const _amber = PdfColor.fromInt(0xFFB45309);
  static const _green = PdfColor.fromInt(0xFF15803D);
  static const _red = PdfColor.fromInt(0xFFB91C1C);

  // ---------------------------------------------------------------------------
  // 1. Manufacturing Sheet (Fiche de fabrication)
  // ---------------------------------------------------------------------------

  static Future<Uint8List> buildManufacturingSheet({
    required Project project,
    required ProjectCalculation calc,
    required OptimizationResult opt,
    required WorkshopSettings settings,
    required AppL10n l10n,
  }) async {
    final fonts = await _loadFonts();
    final logo = await _loadLogo(settings.logoPath);
    final rtl = l10n.isRtl;
    final doc = pw.Document(theme: _theme(fonts, rtl));
    final dateStr = DateFormat('dd/MM/yyyy').format(DateTime.now());

    // Pre-render technical drawings for every item.
    final itemDrawings = <int, pw.MemoryImage>{};
    for (final r in calc.items) {
      if (r.model == null) continue;
      final png = await renderTechnicalDrawingPng(
        model: r.model!,
        item: r.item,
        result: r,
        width: 720,
        height: 460,
        showDetails: true,
      );
      itemDrawings[r.index] = pw.MemoryImage(png);
    }

    final hasUnverified =
        calc.items.any((r) => (r.recipe?.approved != true) || (r.series?.isDemo == true));

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        header: (ctx) => _header(
          title: l10n.t('manufacturing_pdf').toUpperCase(),
          subtitle: '${project.reference} — ${project.name}',
          settings: settings,
          logo: logo,
          dateStr: dateStr,
        ),
        footer: (ctx) => _footer(ctx, settings, project.reference),
        build: (ctx) => [
          if (hasUnverified)
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              margin: const pw.EdgeInsets.only(bottom: 10),
              decoration: pw.BoxDecoration(
                color: const PdfColor.fromInt(0xFFFEF3C7),
                border: pw.Border.all(color: _amber),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Text(
                l10n.t('demo_banner'),
                style: pw.TextStyle(color: _amber, fontSize: 8.5, fontWeight: pw.FontWeight.bold),
              ),
            ),
          // Project & customer info block.
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: _lightBg,
              borderRadius: pw.BorderRadius.circular(4),
              border: pw.Border.all(color: _border),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      _kv(l10n.t('project_name'), '${project.name} (${project.reference})'),
                      _kv(l10n.t('customer_name'), project.customerName),
                      if (project.customerPhone.isNotEmpty)
                        _kv(l10n.t('customer_phone'), project.customerPhone),
                    ],
                  ),
                ),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      _kv('Date', dateStr),
                      _kv(l10n.t('tab_items'), '${calc.items.length}'),
                      _kv(l10n.t('bars_required'), '${opt.totalNewBars}'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),

          // Items + Technical Drawings
          _sectionTitle(l10n.t('tab_items')),
          for (final r in calc.items) ...[
            pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 10),
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: _border),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (itemDrawings[r.index] != null)
                    pw.Container(
                      width: 210,
                      height: 135,
                      decoration: pw.BoxDecoration(border: pw.Border.all(color: _border)),
                      child: pw.Image(itemDrawings[r.index]!, fit: pw.BoxFit.contain),
                    ),
                  pw.SizedBox(width: 10),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          '${r.index + 1}. ${r.item.label.isNotEmpty ? r.item.label : (r.model?.name(l10n.lang) ?? '')}',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: _navy),
                        ),
                        pw.SizedBox(height: 3),
                        if (r.model != null) _kv(l10n.t('select_product'), r.model!.name(l10n.lang)),
                        _kv(
                          'Dimensions',
                          '${Units.fmtMm(r.item.width)} × ${Units.fmtMm(r.item.height)}'
                              '${r.item.depth > 0 ? ' × ${Units.fmtMm(r.item.depth)}' : ''} mm  (×${r.item.quantity})',
                        ),
                        if (r.series != null) _kv(l10n.t('aluminium_series'), r.series!.name),
                        if (r.item.colour.isNotEmpty)
                          _kv(l10n.t('aluminium_colour'), '${r.item.colour} ${r.item.finish}'),
                        if (r.item.options.isNotEmpty)
                          _kv(l10n.t('additional_options'), r.item.options),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Cutting List
          _sectionTitle(l10n.t('cut_list')),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 8),
            headerDecoration: const pw.BoxDecoration(color: _navy),
            cellStyle: const pw.TextStyle(fontSize: 8),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
            border: pw.TableBorder.all(color: _border, width: 0.5),
            headers: [
              l10n.t('profile'),
              l10n.t('reference'),
              l10n.t('aluminium_colour'),
              l10n.t('length_mm'),
              l10n.t('qty'),
              l10n.t('angle'),
              l10n.t('total_m'),
              l10n.t('weight_kg'),
            ],
            data: [
              for (final row in calc.cutList)
                [
                  '${row.profileName} (${row.lineLabel})',
                  row.reference,
                  row.colour,
                  Units.fmtMm(row.length),
                  '${row.qty}',
                  '${row.angleA.round()}°/${row.angleB.round()}°',
                  (row.totalLength / 1000).toStringAsFixed(2),
                  row.weight?.toStringAsFixed(2) ?? '-',
                ],
            ],
          ),
          pw.SizedBox(height: 12),

          // Glass List
          if (calc.glassList.isNotEmpty) ...[
            _sectionTitle(l10n.t('glass_cutting_list')),
            _glassTable(calc.glassList, l10n),
            pw.SizedBox(height: 12),
          ],

          // Gaskets
          if (calc.gaskets.isNotEmpty) ...[
            _sectionTitle(l10n.t('gaskets_seals')),
            pw.TableHelper.fromTextArray(
              headerStyle:
                  pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 8),
              headerDecoration: const pw.BoxDecoration(color: _navy),
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
              border: pw.TableBorder.all(color: _border, width: 0.5),
              headers: [l10n.t('reference'), l10n.t('gaskets_seals'), 'Net (m)', '+%', l10n.t('total_m')],
              data: [
                for (final g in calc.gaskets)
                  [
                    g.reference,
                    g.name,
                    g.netMetres.toStringAsFixed(2),
                    '${g.wastePercent.toStringAsFixed(0)}%',
                    g.totalMetres.toStringAsFixed(2),
                  ],
              ],
            ),
            pw.SizedBox(height: 12),
          ],

          // Accessories
          if (calc.accessories.isNotEmpty) ...[
            _sectionTitle(l10n.t('accessories')),
            pw.TableHelper.fromTextArray(
              headerStyle:
                  pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 8),
              headerDecoration: const pw.BoxDecoration(color: _navy),
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
              border: pw.TableBorder.all(color: _border, width: 0.5),
              headers: [l10n.t('reference'), l10n.t('accessories'), l10n.t('qty'), 'Unité'],
              data: [
                for (final a in calc.accessories)
                  [a.reference, a.name, Units.fmtMm(a.qty), a.unit],
              ],
            ),
            pw.SizedBox(height: 12),
          ],

          // Cutting Optimization Diagrams
          if (opt.groups.isNotEmpty) ...[
            _sectionTitle(l10n.t('cutting_optimization')),
            for (final g in opt.groups) ..._pdfGroupPlan(g, l10n),
          ],
        ],
      ),
    );
    return doc.save();
  }

  // ---------------------------------------------------------------------------
  // 2. Customer Quotation (Devis)
  // ---------------------------------------------------------------------------

  static Future<Uint8List> buildQuotationPdf({
    required Project project,
    required ProjectCalculation calc,
    required CostBreakdown cost,
    required WorkshopSettings settings,
    required AppL10n l10n,
  }) async {
    final fonts = await _loadFonts();
    final logo = await _loadLogo(settings.logoPath);
    final rtl = l10n.isRtl;
    final doc = pw.Document(theme: _theme(fonts, rtl));
    final qDate = DateFormat('dd/MM/yyyy').format(project.quotationDate ?? DateTime.now());
    final qNo = project.quotationNumber.isNotEmpty ? project.quotationNumber : project.reference;
    final lines = CostEngine.quoteLines(calc, cost);
    final cur = settings.currency;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        header: (ctx) => _header(
          title: l10n.t('quotations').toUpperCase(),
          subtitle: '$qNo · $qDate',
          settings: settings,
          logo: logo,
          dateStr: qDate,
        ),
        footer: (ctx) => _footer(ctx, settings, qNo),
        build: (ctx) => [
          // Company & Customer cards
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: _lightBg,
                    border: pw.Border.all(color: _border),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(settings.workshopName,
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: _navy)),
                      if (settings.workshopAddress.isNotEmpty)
                        pw.Text(settings.workshopAddress, style: const pw.TextStyle(fontSize: 8.5)),
                      if (settings.workshopPhone.isNotEmpty)
                        pw.Text(settings.workshopPhone, style: const pw.TextStyle(fontSize: 8.5)),
                      if (settings.workshopEmail.isNotEmpty)
                        pw.Text(settings.workshopEmail, style: const pw.TextStyle(fontSize: 8.5)),
                      if (settings.workshopTaxId.isNotEmpty)
                        pw.Text(settings.workshopTaxId, style: const pw.TextStyle(fontSize: 8, color: _slate)),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: _border),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(l10n.t('customer_name').toUpperCase(),
                          style: pw.TextStyle(fontSize: 8, color: _slate, fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        project.customerName.isNotEmpty ? project.customerName : '-',
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
                      ),
                      if (project.customerAddress.isNotEmpty)
                        pw.Text(project.customerAddress, style: const pw.TextStyle(fontSize: 8.5)),
                      if (project.customerPhone.isNotEmpty)
                        pw.Text(project.customerPhone, style: const pw.TextStyle(fontSize: 8.5)),
                      if (project.customerEmail.isNotEmpty)
                        pw.Text(project.customerEmail, style: const pw.TextStyle(fontSize: 8.5)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 16),

          // Quotation Line Items Table
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 8.5),
            headerDecoration: const pw.BoxDecoration(color: _navy),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            border: pw.TableBorder.all(color: _border, width: 0.5),
            columnWidths: {
              0: const pw.FlexColumnWidth(4),
              1: const pw.FlexColumnWidth(1),
              2: const pw.FlexColumnWidth(1.6),
              3: const pw.FlexColumnWidth(1.8),
            },
            headers: [
              'Désignation',
              l10n.t('qty'),
              'P.U. HT ($cur)',
              'Total HT ($cur)',
            ],
            data: [
              for (final ql in lines)
                [
                  _itemQuoteDesc(ql.item, l10n),
                  '${ql.qty}',
                  ql.unitPrice.toStringAsFixed(2),
                  ql.total.toStringAsFixed(2),
                ],
            ],
          ),
          pw.SizedBox(height: 14),

          // Totals Box
          pw.Align(
            alignment: rtl ? pw.Alignment.centerLeft : pw.Alignment.centerRight,
            child: pw.Container(
              width: 240,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _lightBg,
                border: pw.Border.all(color: _navy, width: 1),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Column(
                children: [
                  _totalRow(l10n.t('selling_ht'), l10n.formatMoney(cost.sellingHT, cur)),
                  if (cost.discount > 0)
                    _totalRow(l10n.t('discount_pct'), '- ${l10n.formatMoney(cost.discount, cur)}'),
                  if (cost.taxPercent > 0)
                    _totalRow('${l10n.t('tax_amount')} (${cost.taxPercent.toStringAsFixed(0)}%)',
                        l10n.formatMoney(cost.tax, cur)),
                  pw.Divider(color: _navy),
                  _totalRow(l10n.t('selling_ttc'), l10n.formatMoney(cost.sellingTTC, cur), bold: true),
                ],
              ),
            ),
          ),
          pw.SizedBox(height: 18),

          // Terms & Conditions
          if (settings.quotationTerms.isNotEmpty) ...[
            pw.Text(l10n.t('quotation_terms'),
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: _navy)),
            pw.SizedBox(height: 4),
            pw.Text(settings.quotationTerms, style: const pw.TextStyle(fontSize: 8.5, color: _slate)),
            pw.SizedBox(height: 24),
          ],

          // Signature Area
          pw.Row(
            children: [
              pw.Expanded(
                child: pw.Container(
                  height: 70,
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(border: pw.Border.all(color: _border)),
                  child: pw.Text('Signature Atelier / Cachet',
                      style: const pw.TextStyle(fontSize: 8.5, color: _slate)),
                ),
              ),
              pw.SizedBox(width: 20),
              pw.Expanded(
                child: pw.Container(
                  height: 70,
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(border: pw.Border.all(color: _border)),
                  child: pw.Text('Bon pour accord — Signature Client',
                      style: const pw.TextStyle(fontSize: 8.5, color: _slate)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    return doc.save();
  }

  // ---------------------------------------------------------------------------
  // 3. Glass Supplier Order PDF
  // ---------------------------------------------------------------------------

  static Future<Uint8List> buildGlassOrderPdf({
    required Project project,
    required List<GlassPiece> glassList,
    required WorkshopSettings settings,
    required AppL10n l10n,
  }) async {
    final fonts = await _loadFonts();
    final logo = await _loadLogo(settings.logoPath);
    final rtl = l10n.isRtl;
    final doc = pw.Document(theme: _theme(fonts, rtl));
    final dateStr = DateFormat('dd/MM/yyyy').format(DateTime.now());
    final totalArea = glassList.fold(0.0, (s, g) => s + g.area);
    final totalWeight = glassList.fold(0.0, (s, g) => s + g.weight);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        header: (ctx) => _header(
          title: l10n.t('glass_cutting_list').toUpperCase(),
          subtitle: '${project.reference} — ${project.name}',
          settings: settings,
          logo: logo,
          dateStr: dateStr,
        ),
        footer: (ctx) => _footer(ctx, settings, project.reference),
        build: (ctx) => [
          _glassTable(glassList, l10n),
          pw.SizedBox(height: 12),
          pw.Text(
            '${l10n.t('total_area')}: ${totalArea.toStringAsFixed(2)} m²   ·   '
            '${l10n.t('total_weight')}: ${totalWeight.toStringAsFixed(1)} kg',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: _navy),
          ),
        ],
      ),
    );
    return doc.save();
  }

  // ---------------------------------------------------------------------------
  // 4. Cutting Optimization Plan PDF
  // ---------------------------------------------------------------------------

  static Future<Uint8List> buildCuttingPlanPdf({
    required String title,
    required OptimizationResult opt,
    required WorkshopSettings settings,
    required AppL10n l10n,
  }) async {
    final fonts = await _loadFonts();
    final logo = await _loadLogo(settings.logoPath);
    final rtl = l10n.isRtl;
    final doc = pw.Document(theme: _theme(fonts, rtl));
    final dateStr = DateFormat('dd/MM/yyyy').format(DateTime.now());

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        header: (ctx) => _header(
          title: l10n.t('cutting_plan_pdf').toUpperCase(),
          subtitle: title,
          settings: settings,
          logo: logo,
          dateStr: dateStr,
        ),
        footer: (ctx) => _footer(ctx, settings, title),
        build: (ctx) => [
          pw.Text(
            '${l10n.t('bars_required')}: ${opt.totalNewBars}  ·  '
            '${l10n.t('waste_pct')}: ${opt.wastePercent.toStringAsFixed(1)}%  ·  '
            'Lame: ${Units.fmtMm(opt.settings.kerf)} mm  ·  '
            'Affr.: ${Units.fmtMm(opt.settings.trimStart)}/${Units.fmtMm(opt.settings.trimEnd)} mm',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9.5, color: _navy),
          ),
          pw.SizedBox(height: 10),
          for (final g in opt.groups) ..._pdfGroupPlan(g, l10n),
        ],
      ),
    );
    return doc.save();
  }

  // ---------------------------------------------------------------------------
  // 5. Standalone Technical Drawing PDF
  // ---------------------------------------------------------------------------

  static Future<Uint8List> buildDrawingPdf({
    required ProductModel model,
    required ProjectItem item,
    ItemResult? result,
    required WorkshopSettings settings,
    required AppL10n l10n,
  }) async {
    final fonts = await _loadFonts();
    final logo = await _loadLogo(settings.logoPath);
    final rtl = l10n.isRtl;
    final doc = pw.Document(theme: _theme(fonts, rtl));
    final dateStr = DateFormat('dd/MM/yyyy').format(DateTime.now());
    final png = await renderTechnicalDrawingPng(
      model: model,
      item: item,
      result: result,
      width: 1200,
      height: 820,
      showDetails: true,
    );

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            _header(
              title: model.name(l10n.lang).toUpperCase(),
              subtitle:
                  '${item.label} · ${Units.fmtMm(item.width)} × ${Units.fmtMm(item.height)} mm',
              settings: settings,
              logo: logo,
              dateStr: dateStr,
            ),
            pw.SizedBox(height: 10),
            pw.Expanded(
              child: pw.Container(
                decoration: pw.BoxDecoration(border: pw.Border.all(color: _border)),
                child: pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.contain),
              ),
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  // ---------------------------------------------------------------------------
  // Print / Share helpers
  // ---------------------------------------------------------------------------

  static Future<void> previewAndPrint(Uint8List bytes, String filename) async {
    await Printing.layoutPdf(name: filename, onLayout: (_) async => bytes);
  }

  static Future<void> shareBytes(
    Uint8List bytes,
    String filename, {
    String mimeType = 'application/pdf',
    String? subject,
  }) async {
    final dir = await BackupService.exportDir();
    final file = File(p.join(dir.path, filename));
    await file.writeAsBytes(bytes);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType, name: filename)],
        subject: subject ?? filename,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Internal PDF blocks
  // ---------------------------------------------------------------------------

  static pw.Widget _header({
    required String title,
    required String subtitle,
    required WorkshopSettings settings,
    required pw.MemoryImage? logo,
    required String dateStr,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 8),
      margin: const pw.EdgeInsets.only(bottom: 10),
      decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _navy, width: 1.5))),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Row(
            children: [
              if (logo != null) ...[
                pw.Container(width: 42, height: 42, child: pw.Image(logo, fit: pw.BoxFit.contain)),
                pw.SizedBox(width: 8),
              ],
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(settings.workshopName,
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11, color: _navy)),
                  if (settings.workshopPhone.isNotEmpty)
                    pw.Text(settings.workshopPhone, style: const pw.TextStyle(fontSize: 8, color: _slate)),
                ],
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(title,
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12, color: _navy)),
              pw.Text(subtitle, style: const pw.TextStyle(fontSize: 8.5, color: _slate)),
              pw.Text(dateStr, style: const pw.TextStyle(fontSize: 8, color: _slate)),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _footer(pw.Context ctx, WorkshopSettings settings, String ref) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 6),
        decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _border))),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('${settings.workshopName} · $ref', style: const pw.TextStyle(fontSize: 7.5, color: _slate)),
            pw.Text('Page ${ctx.pageNumber} / ${ctx.pagesCount}',
                style: const pw.TextStyle(fontSize: 7.5, color: _slate)),
          ],
        ),
      );

  static pw.Widget _sectionTitle(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 6),
        child: pw.Text(
          text.toUpperCase(),
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: _navy),
        ),
      );

  static pw.Widget _kv(String k, String v) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 2),
        child: pw.RichText(
          text: pw.TextSpan(
            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.black),
            children: [
              pw.TextSpan(text: '$k : ', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _slate)),
              pw.TextSpan(text: v),
            ],
          ),
        ),
      );

  static pw.Widget _totalRow(String label, String val, {bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(label,
                style: pw.TextStyle(
                    fontSize: bold ? 10 : 8.5, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
            pw.Text(val,
                style: pw.TextStyle(
                    fontSize: bold ? 10.5 : 8.5,
                    fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                    color: bold ? _navy : PdfColors.black)),
          ],
        ),
      );

  static pw.Widget _glassTable(List<GlassPiece> list, AppL10n l10n) => pw.TableHelper.fromTextArray(
        headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 8),
        headerDecoration: const pw.BoxDecoration(color: _navy),
        cellStyle: const pw.TextStyle(fontSize: 8),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
        border: pw.TableBorder.all(color: _border, width: 0.5),
        headers: [
          l10n.t('glass_type'),
          'Ep. (mm)',
          'L × H (mm)',
          l10n.t('qty'),
          'm²',
          l10n.t('weight_kg'),
          l10n.t('tab_items'),
        ],
        data: [
          for (final g in list)
            [
              g.glassName,
              Units.fmtMm(g.thickness),
              '${Units.fmtMm(g.width)} × ${Units.fmtMm(g.height)}',
              '${g.qty}',
              g.area.toStringAsFixed(2),
              g.weight.toStringAsFixed(1),
              g.items.join(', '),
            ],
        ],
      );

  static List<pw.Widget> _pdfGroupPlan(GroupPlan g, AppL10n l10n) {
    final palette = [
      const PdfColor.fromInt(0xFF1D4E89),
      const PdfColor.fromInt(0xFF0F766E),
      const PdfColor.fromInt(0xFF2563EB),
      const PdfColor.fromInt(0xFF0284C7),
    ];
    return [
      pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 8),
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: _border),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              '${g.reference} — ${g.name}${g.colour.isNotEmpty ? ' · ${g.colour}' : ''}'
              '  |  ${l10n.t('bars_required')}: ${g.newBars}  ·  ${l10n.t('waste_pct')}: ${g.wastePercent.toStringAsFixed(1)}%',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: _navy),
            ),
            pw.SizedBox(height: 6),
            for (var bi = 0; bi < g.bars.length; bi++) ...[
              _pdfBarRow(bi, g.bars[bi], palette),
              pw.SizedBox(height: 5),
            ],
          ],
        ),
      ),
    ];
  }

  static pw.Widget _pdfBarRow(int index, BarPlan b, List<PdfColor> palette) {
    final total = b.stockLength <= 0 ? 1.0 : b.stockLength;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Barre #${index + 1} (${Units.fmtMm(b.stockLength)} mm${b.source == BarSource.offcut ? ' · Chute' : b.source == BarSource.stockBar ? ' · Stock' : ''})',
              style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(
              'Lame: ${Units.fmtMm(b.kerfLoss)} mm · Reste: ${Units.fmtMm(b.remaining)} mm${b.remainingReusable ? ' [Réutilisable]' : ''}',
              style: pw.TextStyle(fontSize: 7.5, color: b.remainingReusable ? _green : _slate),
            ),
          ],
        ),
        pw.SizedBox(height: 2),
        pw.Container(
          height: 18,
          decoration: pw.BoxDecoration(border: pw.Border.all(color: _slate, width: 0.5)),
          child: pw.Row(
            children: [
              for (var i = 0; i < b.cuts.length; i++)
                pw.Expanded(
                  flex: (b.cuts[i].length * 10).round().clamp(1, 100000),
                  child: pw.Container(
                    color: palette[i % palette.length],
                    alignment: pw.Alignment.center,
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(right: pw.BorderSide(color: PdfColors.white, width: 0.7)),
                    ),
                    child: pw.Text(
                      Units.fmtMm(b.cuts[i].length),
                      style: pw.TextStyle(
                          color: PdfColors.white, fontSize: 6.5, fontWeight: pw.FontWeight.bold),
                    ),
                  ),
                ),
              if (b.remaining > 0)
                pw.Expanded(
                  flex: (b.remaining * 10).round().clamp(1, 100000),
                  child: pw.Container(
                    color: b.remainingReusable
                        ? const PdfColor.fromInt(0xFFDCFCE7)
                        : const PdfColor.fromInt(0xFFFEE2E2),
                    alignment: pw.Alignment.center,
                    child: pw.Text(
                      b.remaining / total > 0.08 ? Units.fmtMm(b.remaining) : '',
                      style: pw.TextStyle(
                        fontSize: 6.5,
                        color: b.remainingReusable ? _green : _red,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  static String _itemQuoteDesc(ItemResult r, AppL10n l10n) {
    final buf = StringBuffer();
    buf.write(r.model?.name(l10n.lang) ?? r.item.label);
    if (r.item.label.isNotEmpty) buf.write(' (${r.item.label})');
    buf.write('\n${Units.fmtMm(r.item.width)} × ${Units.fmtMm(r.item.height)}');
    if (r.item.depth > 0) buf.write(' × ${Units.fmtMm(r.item.depth)}');
    buf.write(' mm');
    if (r.series != null) buf.write(' · ${r.series!.name}');
    if (r.item.colour.isNotEmpty) buf.write(' · ${r.item.colour}');
    if (r.glass.isNotEmpty) buf.write(' · ${r.glass.first.glassName}');
    return buf.toString();
  }
}
