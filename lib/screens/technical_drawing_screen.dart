/// Full-screen interactive 2D technical drawing viewer with PNG & PDF export.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../drawing/technical_drawing.dart';
import '../engine/calc_models.dart';
import '../engine/units.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../services/pdf_service.dart';
import '../state/app_state.dart';
import '../widgets/common_widgets.dart';

class TechnicalDrawingScreen extends StatefulWidget {
  final ProductModel model;
  final ProjectItem item;
  final ItemResult? result;

  const TechnicalDrawingScreen({
    super.key,
    required this.model,
    required this.item,
    this.result,
  });

  @override
  State<TechnicalDrawingScreen> createState() => _TechnicalDrawingScreenState();
}

class _TechnicalDrawingScreenState extends State<TechnicalDrawingScreen> {
  bool _showDetails = true;
  bool _exporting = false;

  Future<void> _exportPng() async {
    setState(() => _exporting = true);
    try {
      final png = await renderTechnicalDrawingPng(
        model: widget.model,
        item: widget.item,
        result: widget.result,
        width: 1400,
        height: 1000,
        showDetails: _showDetails,
      );
      final name =
          'dessin_${widget.model.code}_${Units.fmtMm(widget.item.width)}x${Units.fmtMm(widget.item.height)}.png';
      await PdfService.shareBytes(png, name, mimeType: 'image/png', subject: widget.model.nameFr);
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportPdf({bool share = false}) async {
    setState(() => _exporting = true);
    try {
      final state = context.read<AppState>();
      final l10n = AppL10n.of(context);
      final bytes = await PdfService.buildDrawingPdf(
        model: widget.model,
        item: widget.item,
        result: widget.result,
        settings: state.settings,
        l10n: l10n,
      );
      final name =
          'dessin_${widget.model.code}_${Units.fmtMm(widget.item.width)}x${Units.fmtMm(widget.item.height)}.pdf';
      if (share) {
        await PdfService.shareBytes(bytes, name, subject: widget.model.name(l10n.lang));
      } else {
        await PdfService.previewAndPrint(bytes, name);
      }
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final res = widget.result;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.model.name(l10n.lang)),
        actions: [
          IconButton(
            tooltip: l10n.t('show_details'),
            icon: Icon(_showDetails ? Icons.label : Icons.label_off_outlined),
            onPressed: () => setState(() => _showDetails = !_showDetails),
          ),
          IconButton(
            tooltip: l10n.t('export_png'),
            icon: const Icon(Icons.image_outlined),
            onPressed: _exporting ? null : _exportPng,
          ),
          IconButton(
            tooltip: l10n.t('print'),
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: _exporting ? null : () => _exportPdf(share: false),
          ),
          IconButton(
            tooltip: l10n.t('share'),
            icon: const Icon(Icons.share_outlined),
            onPressed: _exporting ? null : () => _exportPdf(share: true),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: InteractiveViewer(
              minScale: 0.7,
              maxScale: 4.0,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: TechnicalDrawingWidget(
                  model: widget.model,
                  item: widget.item,
                  result: res,
                  showDetails: _showDetails,
                ),
              ),
            ),
          ),
          if (res != null && (res.pieces.isNotEmpty || res.glass.isNotEmpty))
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  Text(
                    'L×H: ${Units.fmtMm(widget.item.width)} × ${Units.fmtMm(widget.item.height)} mm',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                  if (res.variables['SW'] != null && res.variables['SH'] != null)
                    Text(
                      'Ouvrant: ${Units.fmtMm(res.variables['SW']!)} × ${Units.fmtMm(res.variables['SH']!)} mm',
                      style: const TextStyle(fontSize: 12),
                    ),
                  for (final g in res.glass)
                    Text(
                      '${g.lineLabel}: ${Units.fmtMm(g.width)} × ${Units.fmtMm(g.height)} mm (×${g.qty})',
                      style: const TextStyle(fontSize: 12),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
