import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';
import '../../yapi/models/yapi_models.dart';

/// Sabit `maxHeight` olmadan `minHeight: 68` ile esneyen `KisiKarti`.
class KisiKarti extends StatelessWidget {
  const KisiKarti({super.key, required this.kisi, this.onTap});

  final KisiOzet kisi;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: InkWell(
        borderRadius: AppRadius.cardBorder,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 68),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: scheme.primary.withValues(alpha: 0.14),
                  child: Text(
                    kisi.basHarfler,
                    style: AppTypography.meta(
                      scheme.primary,
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        kisi.adi,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.body(
                          c.brandText,
                          weight: FontWeight.w600,
                        ),
                      ),
                      if (kisi.birincilIletisim?.isNotEmpty == true) ...[
                        const SizedBox(height: 2),
                        Text(
                          formatTelefonTR(kisi.birincilIletisim!),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.meta(c.secondaryText).copyWith(
                            fontFeatures: AppTypography.tabularFigures,
                          ),
                        ),
                      ],
                      if (kisi.roller.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xxs),
                        Wrap(
                          spacing: AppSpacing.xxs,
                          runSpacing: AppSpacing.xxs,
                          children: [
                            for (final rol in kisi.roller.take(2))
                              AppStatusChip(
                                label: rol,
                                tone: AppStatusTone.info,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (kisi.maskeliMi)
                  const Padding(
                    padding: EdgeInsets.only(left: AppSpacing.xs),
                    child: Icon(Icons.visibility_off_outlined, size: 18),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
