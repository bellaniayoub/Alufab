/// Shared workshop UI widgets (status pills, validation banners, numeric fields).
library;

import 'package:flutter/material.dart';

import '../engine/calc_models.dart';
import '../l10n/app_localizations.dart';
import '../models/enums.dart';
import '../theme/app_theme.dart';

class StatusPill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;

  const StatusPill(this.text, this.color, {super.key, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

Color projectStatusColor(ProjectStatus s) => switch (s) {
      ProjectStatus.draft => Colors.blueGrey,
      ProjectStatus.quotation => AluColors.blueprintBlue,
      ProjectStatus.confirmed => AluColors.safetyAmber,
      ProjectStatus.inProduction => Colors.deepPurple,
      ProjectStatus.completed => AluColors.okGreen,
    };

class CalcMessagesBanner extends StatelessWidget {
  final List<CalcMessage> messages;
  const CalcMessagesBanner({super.key, required this.messages});

  @override
  Widget build(BuildContext context) {
    if (messages.isEmpty) return const SizedBox.shrink();
    final l10n = AppL10n.of(context);
    final errors = messages.where((m) => m.severity == Severity.error).toList();
    final warnings = messages.where((m) => m.severity == Severity.warning).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (errors.isNotEmpty)
          _box(
            color: AluColors.errorRed,
            icon: Icons.error_outline,
            title: '${l10n.t('errors_blocking')} (${errors.length})',
            lines: errors.map(l10n.message).toList(),
          ),
        if (warnings.isNotEmpty)
          _box(
            color: AluColors.warnAmber,
            icon: Icons.warning_amber_rounded,
            title: '${l10n.t('warnings')} (${warnings.length})',
            lines: warnings.map(l10n.message).toSet().toList(),
          ),
      ],
    );
  }

  Widget _box({
    required Color color,
    required IconData icon,
    required String title,
    required List<String> lines,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(title,
                    style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final l in lines.take(8))
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('• $l', style: TextStyle(color: color, fontSize: 12)),
            ),
          if (lines.length > 8)
            Text('… +${lines.length - 8}', style: TextStyle(color: color, fontSize: 11)),
        ],
      ),
    );
  }
}

class KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final Color? accent;

  const KpiTile(this.label, this.value, {super.key, this.accent});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: accent ?? cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

void showSnack(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(text),
      backgroundColor: error ? AluColors.errorRed : null,
      behavior: SnackBarBehavior.floating,
    ),
  );
}
