/// Visual 1D cutting bar diagram widget showing each cut piece, order,
/// reference/label, kerf loss, trim loss, remaining length and reusable badge.
library;

import 'package:flutter/material.dart';

import '../engine/cutting_optimizer.dart';
import '../engine/units.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

class BarDiagramCard extends StatelessWidget {
  final int index;
  final BarPlan bar;
  final String reference;

  const BarDiagramCard({
    super.key,
    required this.index,
    required this.bar,
    required this.reference,
  });

  static const _palette = [
    Color(0xFF1D4E89),
    Color(0xFF0F766E),
    Color(0xFF3B82F6),
    Color(0xFF0284C7),
    Color(0xFF4338CA),
    Color(0xFF0369A1),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final sourceLabel = switch (bar.source) {
      BarSource.newBar => '#${index + 1}',
      BarSource.stockBar => '#${index + 1} (Stock)',
      BarSource.offcut => '#${index + 1} (Chute)',
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Barre $sourceLabel — ${Units.fmtMm(bar.stockLength)} mm',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const Spacer(),
              Text(
                '${(bar.efficiency * 100).toStringAsFixed(1)}%',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: bar.efficiency >= 0.85 ? AluColors.okGreen : AluColors.warnAmber,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Proportional bar strip.
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 38,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final totalW = constraints.maxWidth;
                  final scale = bar.stockLength <= 0 ? 0.0 : totalW / bar.stockLength;
                  final segments = <Widget>[];
                  if (bar.trimStart > 0) {
                    segments.add(_seg(bar.trimStart * scale, Colors.grey.shade600, ''));
                  }
                  for (var i = 0; i < bar.cuts.length; i++) {
                    final c = bar.cuts[i];
                    final w = (c.length + bar.tolerance) * scale;
                    final col = _palette[i % _palette.length];
                    segments.add(_seg(w, col, Units.fmtMm(c.length), showText: w > 34));
                    if (bar.kerf > 0 && i < bar.cuts.length - 1) {
                      segments.add(_seg((bar.kerf * scale).clamp(1.0, 4.0), Colors.black87, ''));
                    }
                  }
                  if (bar.remaining > 0) {
                    final remCol = bar.remainingReusable
                        ? AluColors.okGreen.withValues(alpha: 0.25)
                        : AluColors.errorRed.withValues(alpha: 0.22);
                    final txtCol = bar.remainingReusable ? AluColors.okGreen : AluColors.errorRed;
                    final w = bar.remaining * scale;
                    segments.add(Expanded(
                      child: Container(
                        color: remCol,
                        alignment: Alignment.center,
                        child: w > 38
                            ? Text(
                                Units.fmtMm(bar.remaining),
                                overflow: TextOverflow.clip,
                                style: TextStyle(
                                    fontSize: 11, fontWeight: FontWeight.w700, color: txtCol),
                              )
                            : null,
                      ),
                    ));
                  }
                  return Row(children: segments);
                },
              ),
            ),
          ),
          const SizedBox(height: 8),
          // Ordered cut chips.
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final c in bar.cuts)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${c.order}. ${Units.fmtMm(c.length)} mm${c.label.isNotEmpty ? ' (${c.label})' : ''}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          // Loss & offcut metadata.
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                'Lame: ${Units.fmtMm(bar.kerfLoss)} mm · Affr.: ${Units.fmtMm(bar.trimLoss)} mm',
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
              ),
              Text(
                'Reste: ${Units.fmtMm(bar.remaining)} mm',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: bar.remainingReusable ? AluColors.okGreen : cs.onSurfaceVariant,
                ),
              ),
              if (bar.remainingReusable)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: AluColors.okGreen.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    l10n.t('reusable_offcut'),
                    style: const TextStyle(
                        fontSize: 10, fontWeight: FontWeight.w700, color: AluColors.okGreen),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _seg(double width, Color color, String text, {bool showText = false}) {
    return Container(
      width: width.clamp(1.0, double.infinity),
      decoration: BoxDecoration(
        color: color,
        border: const Border(right: BorderSide(color: Colors.white24, width: 0.5)),
      ),
      alignment: Alignment.center,
      child: showText
          ? Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
            )
          : null,
    );
  }
}
