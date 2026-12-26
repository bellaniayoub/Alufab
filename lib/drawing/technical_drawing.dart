/// Dynamic 2D engineering technical drawing generator for aluminium products.
///
/// Supports:
///  - Live preview & full-screen interactive view (`TechnicalDrawingWidget`)
///  - Compact technical illustrations on dashboard & product cards (`compact: true`)
///  - Off-screen rasterisation to high-DPI PNG (`renderTechnicalDrawingPng`) for
///    PNG export and embedding into Manufacturing Sheet PDFs.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../engine/calc_models.dart';
import '../engine/units.dart';
import '../models/models.dart';

/// Builds a synthetic preview [ProjectItem] from a [ProductModel]'s defaults
/// for category / model illustrations.
ProjectItem previewItemForModel(ProductModel m) => ProjectItem(
      productModelId: m.id ?? 0,
      width: m.def('W', 1200),
      height: m.def('H', 1200),
      depth: m.def('D', m.isCabinet ? 350 : 0),
      quantity: 1,
      panels: m.def('N', 1).round(),
      tracks: m.def('K', m.drawingType == DrawingType.sliding ? 2 : 0).round(),
      shelves: m.def('S', 0).round(),
      compartments: m.def('C', 1).round(),
      doors: m.def('ND', 0).round(),
      openingDirection: 'left',
      extra: {for (final p in m.extraParams) p.key: p.defaultValue},
    );

/// Renders a technical drawing to PNG bytes off-screen (works offline on Android/iOS).
Future<Uint8List> renderTechnicalDrawingPng({
  required ProductModel model,
  required ProjectItem item,
  ItemResult? result,
  double width = 900,
  double height = 680,
  bool showDetails = true,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height));
  final painter = TechnicalDrawingPainter(
    model: model,
    item: item,
    result: result,
    showDetails: showDetails,
    compact: false,
    darkMode: false,
  );
  painter.paint(canvas, Size(width, height));
  final picture = recorder.endRecording();
  final image = await picture.toImage(width.round(), height.round());
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return byteData!.buffer.asUint8List();
}

class TechnicalDrawingWidget extends StatelessWidget {
  final ProductModel model;
  final ProjectItem item;
  final ItemResult? result;
  final bool showDetails;
  final bool compact;
  final double? height;

  const TechnicalDrawingWidget({
    super.key,
    required this.model,
    required this.item,
    this.result,
    this.showDetails = true,
    this.compact = false,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: TechnicalDrawingPainter(
          model: model,
          item: item,
          result: result,
          showDetails: showDetails,
          compact: compact,
          darkMode: dark,
        ),
      ),
    );
  }
}

class TechnicalDrawingPainter extends CustomPainter {
  final ProductModel model;
  final ProjectItem item;
  final ItemResult? result;
  final bool showDetails;
  final bool compact;
  final bool darkMode;

  TechnicalDrawingPainter({
    required this.model,
    required this.item,
    this.result,
    this.showDetails = true,
    this.compact = false,
    this.darkMode = false,
  });

  @override
  bool shouldRepaint(covariant TechnicalDrawingPainter old) => true;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = darkMode ? const Color(0xFF0F172A) : Colors.white;
    final gridCol = darkMode ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);
    final frameFill = darkMode ? const Color(0xFF334155) : const Color(0xFFDDE5EE);
    final sashFill = darkMode ? const Color(0xFF475569) : const Color(0xFFEAF0F6);
    final glassFill = darkMode ? const Color(0xFF0C2D48) : const Color(0xFFE0F2FE);
    final panelFill = darkMode ? const Color(0xFF283548) : const Color(0xFFCBD5E1);
    final lineCol = darkMode ? const Color(0xFFE2E8F0) : const Color(0xFF16324F);
    final dimCol = darkMode ? const Color(0xFF38BDF8) : const Color(0xFF1D4E89);
    final symCol = darkMode ? const Color(0xFFF59E0B) : const Color(0xFFB45309);
    final mutedCol = darkMode ? const Color(0xFF94A3B8) : const Color(0xFF475569);

    canvas.drawRect(Offset.zero & size, Paint()..color = bg);

    // Subtle engineering grid in full mode.
    if (!compact) {
      final gp = Paint()
        ..color = gridCol
        ..strokeWidth = 0.7;
      const step = 24.0;
      for (double x = step; x < size.width; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), gp);
      }
      for (double y = step; y < size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), gp);
      }
    }

    final wMm = math.max(100.0, item.width);
    final hMm = math.max(100.0, item.height);
    final dMm = math.max(100.0, item.depth > 0 ? item.depth : 350.0);

    final padL = compact ? 8.0 : 54.0;
    final padR = compact ? 8.0 : 48.0;
    final padT = compact ? 8.0 : 42.0;
    final padB = compact ? 8.0 : (showDetails ? 50.0 : 34.0);
    final availW = math.max(20.0, size.width - padL - padR);
    final availH = math.max(20.0, size.height - padT - padB);

    final isCab = model.drawingType == DrawingType.cabinet;
    final sideGap = (isCab && !compact) ? 36.0 : 0.0;
    final totalModelW = isCab && !compact ? wMm + dMm : wMm;
    final scale = math.min((availW - sideGap) / totalModelW, availH / hMm);

    final drawW = wMm * scale;
    final drawH = hMm * scale;
    final sideW = (isCab && !compact) ? dMm * scale : 0.0;
    final totalDrawW = drawW + sideGap + sideW;

    final ox = padL + (availW - totalDrawW) / 2;
    final oy = padT + (availH - drawH) / 2;
    final outer = Rect.fromLTWH(ox, oy, drawW, drawH);

    final stroke = Paint()
      ..color = lineCol
      ..style = PaintingStyle.stroke
      ..strokeWidth = compact ? 1.2 : 1.5;
    final thin = Paint()
      ..color = lineCol.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = compact ? 0.8 : 1.0;

    if (isCab) {
      _drawCabinet(
        canvas: canvas,
        front: outer,
        side: (!compact && sideW > 0) ? Rect.fromLTWH(outer.right + sideGap, oy, sideW, drawH) : null,
        frameFill: frameFill,
        sashFill: sashFill,
        glassFill: glassFill,
        panelFill: panelFill,
        stroke: stroke,
        thin: thin,
        symCol: symCol,
        dimCol: dimCol,
        mutedCol: mutedCol,
      );
    } else {
      _drawFenestration(
        canvas: canvas,
        outer: outer,
        wMm: wMm,
        hMm: hMm,
        scale: scale,
        frameFill: frameFill,
        sashFill: sashFill,
        glassFill: glassFill,
        panelFill: panelFill,
        stroke: stroke,
        thin: thin,
        symCol: symCol,
        dimCol: dimCol,
        mutedCol: mutedCol,
      );
    }

    // Overall dimension lines (non-compact).
    if (!compact) {
      _drawDimH(canvas, outer.left, outer.right, outer.top - 18, '${Units.fmtMm(wMm)} mm', dimCol,
          above: true);
      _drawDimV(canvas, outer.top, outer.bottom, outer.left - 18, '${Units.fmtMm(hMm)} mm', dimCol,
          left: true);

      if (isCab && sideW > 0) {
        final sRect = Rect.fromLTWH(outer.right + sideGap, oy, sideW, drawH);
        _drawDimH(canvas, sRect.left, sRect.right, sRect.top - 18, 'P ${Units.fmtMm(dMm)}', dimCol,
            above: true);
      }

      if (showDetails) {
        _drawFooterSpec(canvas, size, mutedCol, dimCol);
      }
    }
  }

  void _drawFenestration({
    required Canvas canvas,
    required Rect outer,
    required double wMm,
    required double hMm,
    required double scale,
    required Color frameFill,
    required Color sashFill,
    required Color glassFill,
    required Color panelFill,
    required Paint stroke,
    required Paint thin,
    required Color symCol,
    required Color dimCol,
    required Color mutedCol,
  }) {
    final ft = (outer.shortestSide * 0.065).clamp(compact ? 3.0 : 6.0, compact ? 7.0 : 14.0);
    final inner = outer.deflate(ft);

    // Outer frame fill & miter joints (45° corners).
    canvas.drawRect(outer, Paint()..color = frameFill);
    canvas.drawRect(outer, stroke);
    canvas.drawRect(inner, stroke);
    canvas.drawLine(outer.topLeft, inner.topLeft, thin);
    canvas.drawLine(outer.topRight, inner.topRight, thin);
    canvas.drawLine(outer.bottomLeft, inner.bottomLeft, thin);
    canvas.drawLine(outer.bottomRight, inner.bottomRight, thin);

    // Partition with door OR fixed grid OR transom / side panel.
    var activeRect = inner;
    final hasTransom = model.flag('transom');
    final hasSide = model.flag('sidePanel');
    final isPanelFill = model.flag('panelFill');

    if (hasTransom) {
      final thMm = (item.extra['TH'] ?? model.def('TH', 400)).clamp(50.0, hMm * 0.6);
      final thPx = (thMm * scale).clamp(ft * 2, inner.height * 0.65);
      final barH = (ft * 0.85).clamp(3.0, 10.0);
      final transomRect = Rect.fromLTWH(inner.left, inner.top, inner.width, thPx - barH / 2);
      final barRect = Rect.fromLTWH(inner.left, transomRect.bottom, inner.width, barH);
      activeRect = Rect.fromLTRB(inner.left, barRect.bottom, inner.right, inner.bottom);

      _drawGlassPane(canvas, transomRect, glassFill, stroke, thin, mutedCol,
          label: _glassLabel(1), fixedMark: true);
      canvas.drawRect(barRect, Paint()..color = frameFill);
      canvas.drawRect(barRect, stroke);
      if (!compact) {
        _drawDimV(canvas, outer.top, barRect.center.dy, outer.right + 16, Units.fmtMm(thMm),
            dimCol,
            left: false);
      }
    }

    if (hasSide) {
      final spwMm = (item.extra['SPW'] ?? model.def('SPW', 400)).clamp(50.0, wMm * 0.6);
      final spwPx = (spwMm * scale).clamp(ft * 2, activeRect.width * 0.65);
      final barW = (ft * 0.85).clamp(3.0, 10.0);
      final sideRect = Rect.fromLTWH(activeRect.right - spwPx + barW / 2, activeRect.top,
          spwPx - barW / 2, activeRect.height);
      final barRect = Rect.fromLTWH(sideRect.left - barW, activeRect.top, barW, activeRect.height);
      activeRect = Rect.fromLTRB(activeRect.left, activeRect.top, barRect.left, activeRect.bottom);

      _drawGlassPane(canvas, sideRect, glassFill, stroke, thin, mutedCol,
          label: _glassLabel(hasTransom ? 2 : 1), fixedMark: true);
      canvas.drawRect(barRect, Paint()..color = frameFill);
      canvas.drawRect(barRect, stroke);
      if (!compact) {
        _drawDimH(canvas, barRect.center.dx, outer.right, outer.bottom + 14, Units.fmtMm(spwMm),
            dimCol,
            above: false);
      }
    }

    final n = math.max(1, item.panels);
    switch (model.drawingType) {
      case DrawingType.fixed:
        final rows = math.max(1, (item.extra['R'] ?? 1).round());
        _drawGrid(canvas, activeRect, n, rows, ft * 0.75, frameFill, glassFill, stroke, thin,
            mutedCol);
        break;

      case DrawingType.partition:
        if (model.flag('door') && n >= 2) {
          final dwMm = (item.extra['DW'] ?? 1000).clamp(400.0, wMm * 0.75);
          final dwPx = (dwMm * scale).clamp(ft * 3, activeRect.width * 0.8);
          final mulW = (ft * 0.8).clamp(3.0, 10.0);
          final doorZone = Rect.fromLTWH(activeRect.left, activeRect.top, dwPx - mulW / 2, activeRect.height);
          final mulRect = Rect.fromLTWH(doorZone.right, activeRect.top, mulW, activeRect.height);
          final fixedZone = Rect.fromLTRB(mulRect.right, activeRect.top, activeRect.right, activeRect.bottom);
          _drawSash(
            canvas: canvas,
            rect: doorZone,
            sashFill: sashFill,
            fillCol: glassFill,
            stroke: stroke,
            thin: thin,
            symCol: symCol,
            mutedCol: mutedCol,
            hingeRight: item.openingDirection == 'right',
            isDoor: true,
            glassLabel: _glassLabel(0),
          );
          canvas.drawRect(mulRect, Paint()..color = frameFill);
          canvas.drawRect(mulRect, stroke);
          _drawGrid(canvas, fixedZone, n - 1, 1, mulW, frameFill, glassFill, stroke, thin, mutedCol,
              glassIdx: 1);
          if (!compact) {
            _drawDimH(canvas, outer.left, mulRect.center.dx, outer.bottom + 14, Units.fmtMm(dwMm),
                dimCol,
                above: false);
          }
        } else {
          _drawGrid(canvas, activeRect, n, 1, ft * 0.75, frameFill, glassFill, stroke, thin, mutedCol);
        }
        break;

      case DrawingType.sliding:
        final overlap = (ft * 0.9).clamp(3.0, 10.0);
        final pw = (activeRect.width + overlap * (n - 1)) / n;
        for (var i = 0; i < n; i++) {
          final left = activeRect.left + i * (pw - overlap);
          final r = Rect.fromLTWH(left, activeRect.top, pw, activeRect.height);
          final st = (ft * 0.85).clamp(compact ? 2.5 : 5.0, compact ? 6.0 : 12.0);
          final gRect = r.deflate(st);
          canvas.drawRect(r, Paint()..color = sashFill);
          canvas.drawRect(r, stroke);
          _drawGlassPane(canvas, gRect, glassFill, stroke, thin, mutedCol,
              label: i == 0 ? _glassLabel(0) : null);
          // Sliding direction arrow.
          final toRight = i < n / 2;
          _drawSlideArrow(canvas, gRect.center, math.min(gRect.width * 0.35, 28), toRight, symCol);
        }
        // Track count badge on bottom rail.
        if (!compact && item.tracks > 0) {
          _drawText(
            canvas,
            '${item.tracks} rails · $n vantaux',
            Offset(outer.center.dx, outer.bottom + 12),
            dimCol,
            fontSize: 10,
            alignCenter: true,
          );
        }
        break;

      case DrawingType.hinged:
      case DrawingType.tiltTurn:
      case DrawingType.topHung:
        final pw = activeRect.width / n;
        for (var i = 0; i < n; i++) {
          final r = Rect.fromLTWH(activeRect.left + i * pw, activeRect.top, pw, activeRect.height);
          final hingeRight = n == 1 ? (item.openingDirection == 'right') : (i >= n / 2);
          _drawSash(
            canvas: canvas,
            rect: r,
            sashFill: sashFill,
            fillCol: isPanelFill ? panelFill : glassFill,
            stroke: stroke,
            thin: thin,
            symCol: symCol,
            mutedCol: mutedCol,
            hingeRight: hingeRight,
            tiltTurn: model.drawingType == DrawingType.tiltTurn,
            topHung: model.drawingType == DrawingType.topHung,
            isDoor: model.flag('door'),
            panelFill: isPanelFill,
            glassLabel: i == 0 ? _glassLabel(0) : null,
          );
        }
        break;

      case DrawingType.cabinet:
        break;
    }

    // Profile reference annotations when detailed.
    if (!compact && showDetails && result != null && result!.pieces.isNotEmpty) {
      final frameRef = result!.pieces
          .where((p) => p.category == ProfileCategory.frame || p.category == ProfileCategory.slidingRail)
          .map((p) => p.reference)
          .firstOrNull;
      final sashRef = result!.pieces
          .where((p) => p.category == ProfileCategory.sash)
          .map((p) => p.reference)
          .firstOrNull;
      if (frameRef != null) {
        _drawText(canvas, frameRef, Offset(outer.left + 4, outer.top + 2), dimCol, fontSize: 9);
      }
      if (sashRef != null) {
        _drawText(canvas, sashRef, Offset(inner.left + 4, inner.top + 2), symCol, fontSize: 9);
      }
    }
  }

  void _drawSash({
    required Canvas canvas,
    required Rect rect,
    required Color sashFill,
    required Color fillCol,
    required Paint stroke,
    required Paint thin,
    required Color symCol,
    required Color mutedCol,
    required bool hingeRight,
    bool tiltTurn = false,
    bool topHung = false,
    bool isDoor = false,
    bool panelFill = false,
    String? glassLabel,
  }) {
    final st = (rect.shortestSide * 0.08).clamp(compact ? 2.5 : 5.0, compact ? 6.0 : 12.0);
    final inner = rect.deflate(st);
    canvas.drawRect(rect, Paint()..color = sashFill);
    canvas.drawRect(rect, stroke);
    canvas.drawLine(rect.topLeft, inner.topLeft, thin);
    canvas.drawLine(rect.topRight, inner.topRight, thin);
    canvas.drawLine(rect.bottomLeft, inner.bottomLeft, thin);
    canvas.drawLine(rect.bottomRight, inner.bottomRight, thin);

    if (panelFill) {
      canvas.drawRect(inner, Paint()..color = fillCol);
      canvas.drawRect(inner, stroke);
      // Horizontal aluminium slats illustration.
      final slats = compact ? 4 : 7;
      for (var i = 1; i < slats; i++) {
        final y = inner.top + inner.height * i / slats;
        canvas.drawLine(Offset(inner.left, y), Offset(inner.right, y), thin);
      }
    } else {
      _drawGlassPane(canvas, inner, fillCol, stroke, thin, mutedCol, label: glassLabel);
    }

    // Opening symbol (European engineering convention: apex at handle side).
    final sym = Paint()
      ..color = symCol
      ..style = PaintingStyle.stroke
      ..strokeWidth = compact ? 1.0 : 1.3;

    if (topHung) {
      _drawDashedLine(canvas, inner.topLeft, Offset(inner.center.dx, inner.bottom), sym);
      _drawDashedLine(canvas, inner.topRight, Offset(inner.center.dx, inner.bottom), sym);
    } else {
      final hx = hingeRight ? inner.right : inner.left;
      final ox = hingeRight ? inner.left : inner.right;
      _drawDashedLine(canvas, Offset(hx, inner.top), Offset(ox, inner.center.dy), sym);
      _drawDashedLine(canvas, Offset(hx, inner.bottom), Offset(ox, inner.center.dy), sym);
      if (tiltTurn) {
        _drawDashedLine(canvas, inner.bottomLeft, Offset(inner.center.dx, inner.top), sym);
        _drawDashedLine(canvas, inner.bottomRight, Offset(inner.center.dx, inner.top), sym);
      }
      // Handle glyph.
      final handleX = hingeRight ? rect.left + st * 0.5 : rect.right - st * 0.5;
      final handleY = isDoor ? rect.top + rect.height * 0.54 : rect.center.dy;
      canvas.drawLine(
        Offset(handleX, handleY - (compact ? 3 : 6)),
        Offset(handleX, handleY + (compact ? 3 : 6)),
        Paint()
          ..color = symCol
          ..strokeWidth = compact ? 1.8 : 2.6
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _drawGrid(
    Canvas canvas,
    Rect area,
    int cols,
    int rows,
    double barW,
    Color frameFill,
    Color glassFill,
    Paint stroke,
    Paint thin,
    Color mutedCol, {
    int glassIdx = 0,
  }) {
    final cw = (area.width - barW * (cols - 1)) / cols;
    final ch = (area.height - barW * (rows - 1)) / rows;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final cell = Rect.fromLTWH(
          area.left + c * (cw + barW),
          area.top + r * (ch + barW),
          cw,
          ch,
        );
        _drawGlassPane(canvas, cell, glassFill, stroke, thin, mutedCol,
            label: (r == 0 && c == 0) ? _glassLabel(glassIdx) : null, fixedMark: true);
      }
    }
    for (var c = 1; c < cols; c++) {
      final m = Rect.fromLTWH(area.left + c * cw + (c - 1) * barW, area.top, barW, area.height);
      canvas.drawRect(m, Paint()..color = frameFill);
      canvas.drawRect(m, stroke);
    }
    for (var r = 1; r < rows; r++) {
      final t = Rect.fromLTWH(area.left, area.top + r * ch + (r - 1) * barW, area.width, barW);
      canvas.drawRect(t, Paint()..color = frameFill);
      canvas.drawRect(t, stroke);
    }
  }

  void _drawCabinet({
    required Canvas canvas,
    required Rect front,
    required Rect? side,
    required Color frameFill,
    required Color sashFill,
    required Color glassFill,
    required Color panelFill,
    required Paint stroke,
    required Paint thin,
    required Color symCol,
    required Color dimCol,
    required Color mutedCol,
  }) {
    final ft = (front.shortestSide * 0.055).clamp(compact ? 2.5 : 5.0, compact ? 5.0 : 10.0);
    canvas.drawRect(front, Paint()..color = frameFill);
    canvas.drawRect(front, stroke);
    final inner = front.deflate(ft);
    canvas.drawRect(inner, Paint()..color = panelFill.withValues(alpha: 0.45));
    canvas.drawRect(inner, stroke);

    final comps = math.max(1, item.compartments);
    final shelves = math.max(0, item.shelves);
    final doors = math.max(0, item.doors);
    final sliding = model.flag('slidingDoors');
    final glassFront = model.flag('glassFront');

    // Internal compartment dividers & dashed shelf lines.
    final compW = inner.width / comps;
    final shelfPaint = Paint()
      ..color = mutedCol
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    for (var c = 1; c < comps; c++) {
      final x = inner.left + c * compW;
      _drawDashedLine(canvas, Offset(x, inner.top), Offset(x, inner.bottom), shelfPaint);
    }
    for (var s = 1; s <= shelves; s++) {
      final y = inner.top + inner.height * s / (shelves + 1);
      _drawDashedLine(canvas, Offset(inner.left, y), Offset(inner.right, y), shelfPaint);
    }

    // Doors overlay.
    if (doors > 0) {
      final dw = inner.width / doors;
      for (var i = 0; i < doors; i++) {
        final dr = Rect.fromLTWH(inner.left + i * dw + 1.5, inner.top + 1.5, dw - 3, inner.height - 3);
        final dt = (ft * 0.85).clamp(2.5, 8.0);
        final panel = dr.deflate(dt);
        canvas.drawRect(dr, Paint()..color = sashFill.withValues(alpha: 0.85));
        canvas.drawRect(dr, stroke);
        canvas.drawRect(
            panel, Paint()..color = (glassFront ? glassFill : panelFill).withValues(alpha: 0.75));
        canvas.drawRect(panel, thin);
        if (glassFront) {
          _drawGlassReflection(canvas, panel, mutedCol);
        }
        if (sliding) {
          _drawSlideArrow(canvas, panel.center, math.min(panel.width * 0.35, 20), i.isEven, symCol);
        } else {
          final handleLeft = i >= doors / 2 && doors > 1;
          final hx = handleLeft ? dr.left + dt * 0.6 : dr.right - dt * 0.6;
          canvas.drawLine(
            Offset(hx, dr.center.dy - (compact ? 4 : 9)),
            Offset(hx, dr.center.dy + (compact ? 4 : 9)),
            Paint()
              ..color = symCol
              ..strokeWidth = compact ? 1.8 : 2.5
              ..strokeCap = StrokeCap.round,
          );
        }
      }
    }

    // Base plinth for base cabinets.
    if (model.flag('base')) {
      final plinthH = (front.height * 0.08).clamp(3.0, 10.0);
      canvas.drawRect(
        Rect.fromLTWH(front.left + 4, front.bottom - plinthH, front.width - 8, plinthH),
        Paint()..color = frameFill.withValues(alpha: 0.9),
      );
    }

    // Side elevation (depth & shelves).
    if (side != null) {
      canvas.drawRect(side, Paint()..color = frameFill);
      canvas.drawRect(side, stroke);
      final sInner = side.deflate(ft);
      canvas.drawRect(sInner, Paint()..color = panelFill.withValues(alpha: 0.35));
      canvas.drawRect(sInner, thin);
      for (var s = 1; s <= shelves; s++) {
        final y = sInner.top + sInner.height * s / (shelves + 1);
        canvas.drawLine(Offset(sInner.left, y), Offset(sInner.right, y), stroke);
      }
      _drawText(canvas, 'Vue côté', Offset(side.center.dx, side.bottom + 10), mutedCol,
          fontSize: 9, alignCenter: true);
    }
  }

  void _drawGlassPane(
    Canvas canvas,
    Rect r,
    Color fill,
    Paint stroke,
    Paint thin,
    Color mutedCol, {
    String? label,
    bool fixedMark = false,
  }) {
    if (r.width <= 1 || r.height <= 1) return;
    canvas.drawRect(r, Paint()..color = fill);
    canvas.drawRect(r, stroke);
    _drawGlassReflection(canvas, r, mutedCol);
    if (fixedMark && !compact) {
      _drawText(canvas, 'FIXE', Offset(r.center.dx, r.top + 8), mutedCol,
          fontSize: 8.5, alignCenter: true);
    }
    if (!compact && showDetails && label != null && r.width > 42 && r.height > 26) {
      _drawText(canvas, label, r.center, mutedCol, fontSize: 9.5, alignCenter: true, bold: true);
    }
  }

  void _drawGlassReflection(Canvas canvas, Rect r, Color mutedCol) {
    final p = Paint()
      ..color = mutedCol.withValues(alpha: 0.35)
      ..strokeWidth = 0.9;
    final len = math.min(r.width, r.height) * 0.22;
    if (len < 4) return;
    final c = Offset(r.left + r.width * 0.25, r.top + r.height * 0.3);
    canvas.drawLine(c, c + Offset(len, -len * 0.7), p);
    canvas.drawLine(c + const Offset(5, 4), c + Offset(len * 0.75 + 5, -len * 0.5 + 4), p);
  }

  void _drawSlideArrow(Canvas canvas, Offset center, double halfLen, bool toRight, Color color) {
    final p = Paint()
      ..color = color
      ..strokeWidth = compact ? 1.3 : 1.8
      ..strokeCap = StrokeCap.round;
    final a = Offset(center.dx - halfLen, center.dy);
    final b = Offset(center.dx + halfLen, center.dy);
    canvas.drawLine(a, b, p);
    final tip = toRight ? b : a;
    final dir = toRight ? -1.0 : 1.0;
    final head = compact ? 3.5 : 5.5;
    canvas.drawLine(tip, tip + Offset(dir * head, -head * 0.7), p);
    canvas.drawLine(tip, tip + Offset(dir * head, head * 0.7), p);
  }

  void _drawDashedLine(Canvas canvas, Offset a, Offset b, Paint paint) {
    const dash = 5.0;
    const gap = 3.5;
    final total = (b - a).distance;
    if (total <= 0) return;
    final dir = (b - a) / total;
    var dist = 0.0;
    while (dist < total) {
      final end = math.min(dist + dash, total);
      canvas.drawLine(a + dir * dist, a + dir * end, paint);
      dist += dash + gap;
    }
  }

  void _drawDimH(Canvas canvas, double x1, double x2, double y, String text, Color col,
      {required bool above}) {
    final p = Paint()
      ..color = col
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(x1, y), Offset(x2, y), p);
    final ext = above ? 6.0 : -6.0;
    canvas.drawLine(Offset(x1, y - ext * 0.5), Offset(x1, y + ext), p);
    canvas.drawLine(Offset(x2, y - ext * 0.5), Offset(x2, y + ext), p);
    // Arrowheads
    canvas.drawLine(Offset(x1, y), Offset(x1 + 5, y - 3), p);
    canvas.drawLine(Offset(x1, y), Offset(x1 + 5, y + 3), p);
    canvas.drawLine(Offset(x2, y), Offset(x2 - 5, y - 3), p);
    canvas.drawLine(Offset(x2, y), Offset(x2 - 5, y + 3), p);
    _drawText(canvas, text, Offset((x1 + x2) / 2, above ? y - 8 : y + 10), col,
        fontSize: 10.5, alignCenter: true, bold: true);
  }

  void _drawDimV(Canvas canvas, double y1, double y2, double x, String text, Color col,
      {required bool left}) {
    final p = Paint()
      ..color = col
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(x, y1), Offset(x, y2), p);
    final ext = left ? 6.0 : -6.0;
    canvas.drawLine(Offset(x - ext * 0.5, y1), Offset(x + ext, y1), p);
    canvas.drawLine(Offset(x - ext * 0.5, y2), Offset(x + ext, y2), p);
    canvas.drawLine(Offset(x, y1), Offset(x - 3, y1 + 5), p);
    canvas.drawLine(Offset(x, y1), Offset(x + 3, y1 + 5), p);
    canvas.drawLine(Offset(x, y2), Offset(x - 3, y2 - 5), p);
    canvas.drawLine(Offset(x, y2), Offset(x + 3, y2 - 5), p);
    canvas.save();
    canvas.translate(left ? x - 11 : x + 11, (y1 + y2) / 2);
    canvas.rotate(-math.pi / 2);
    _drawText(canvas, text, Offset.zero, col, fontSize: 10.5, alignCenter: true, bold: true);
    canvas.restore();
  }

  void _drawFooterSpec(Canvas canvas, Size size, Color mutedCol, Color dimCol) {
    final parts = <String>[
      model.nameFr,
      '${Units.fmtMm(item.width)}×${Units.fmtMm(item.height)}${item.depth > 0 ? '×${Units.fmtMm(item.depth)}' : ''} mm',
      if (item.quantity > 1) '×${item.quantity}',
      if (result?.series != null) result!.series!.name,
      if (item.colour.isNotEmpty) item.colour,
    ];
    _drawText(
      canvas,
      parts.join('  ·  '),
      Offset(size.width / 2, size.height - 14),
      mutedCol,
      fontSize: 10,
      alignCenter: true,
    );
    if (result != null && result!.variables.containsKey('SW') && result!.variables.containsKey('SH')) {
      final sw = result!.variables['SW']!;
      final sh = result!.variables['SH']!;
      _drawText(
        canvas,
        'Ouvrant: ${Units.fmtMm(sw)}×${Units.fmtMm(sh)} mm',
        Offset(size.width / 2, size.height - 28),
        dimCol,
        fontSize: 9.5,
        alignCenter: true,
      );
    }
  }

  String? _glassLabel(int idx) {
    if (result == null || idx >= result!.glass.length) return null;
    final g = result!.glass[idx];
    return '${Units.fmtMm(g.width)}×${Units.fmtMm(g.height)}';
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset pos,
    Color color, {
    double fontSize = 10,
    bool alignCenter = false,
    bool bold = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final offset = alignCenter ? Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2) : pos;
    tp.paint(canvas, offset);
  }
}
