import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import '../theme/app_typography.dart';

enum AppStatusTone { neutral, info, success, warning, caution, danger }

/// Pill (`999 px`) durum rozeti — min `11 px`, WCAG AA uyumlu.
class AppStatusChip extends StatelessWidget {
  const AppStatusChip({
    super.key,
    required this.label,
    this.tone = AppStatusTone.neutral,
    this.icon,
  });

  final String label;
  final AppStatusTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final scheme = Theme.of(context).colorScheme;

    final (Color bg, Color fg) = switch (tone) {
      AppStatusTone.success => (c.successContainer, c.successText),
      AppStatusTone.warning => (c.warningContainer, c.warningText),
      AppStatusTone.caution => (c.cautionContainer, c.cautionText),
      AppStatusTone.danger => (c.dangerContainer, c.dangerText),
      AppStatusTone.info => (
        scheme.primary.withValues(alpha: 0.12),
        scheme.primary,
      ),
      AppStatusTone.neutral => (
        c.secondaryText.withValues(alpha: 0.12),
        c.secondaryText,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: AppRadius.pillBorder),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.badge(fg),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartlarda kullanılan ikon + sayısal sayaç rozeti (`_StatBadge`).
class AppStatBadge extends StatelessWidget {
  const AppStatBadge({
    super.key,
    required this.icon,
    required this.count,
    this.semanticsLabel,
  });

  final IconData icon;
  final int count;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Semantics(
      label: semanticsLabel ?? '$count',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: c.secondaryText),
          const SizedBox(width: 4),
          Text(
            '$count',
            style: AppTypography.meta(c.secondaryText).copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}
