import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import '../theme/app_typography.dart';
import 'app_badges.dart';

/// Yumuşak `kararId` bağlama alanı (`docs/10-ideal-ui-architecture.md` §7 & §11):
/// Hiçbir form `kararId` girilmedi diye kilitlenmez; kullanıcı `Kararsız` kaydedebilir
/// veya ikincil aksiyonla bir karar bağlayabilir.
class YumusakKararAlani extends StatelessWidget {
  const YumusakKararAlani({
    super.key,
    required this.seciliKararId,
    required this.onKararBagla,
    this.seciliKararBasligi,
    this.onTemizle,
  });

  final String? seciliKararId;
  final String? seciliKararBasligi;
  final VoidCallback onKararBagla;
  final VoidCallback? onTemizle;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final bagli = seciliKararId != null && seciliKararId!.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: c.secondaryText.withValues(alpha: 0.05),
        borderRadius: AppRadius.controlBorder,
        border: Border.all(color: c.border),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Dayanak Karar (Opsiyonel)',
                    style: AppTypography.body(
                      c.brandText,
                      weight: FontWeight.w600,
                    ),
                  ),
                  AppStatusChip(
                    label: bagli ? 'Bağlı' : 'Kararsız Kaydedilecek',
                    tone: bagli ? AppStatusTone.success : AppStatusTone.neutral,
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                bagli
                    ? (seciliKararBasligi ?? seciliKararId!)
                    : 'Karar seçmeden de kaydedebilirsiniz; sonradan bağlanabilir.',
                style: AppTypography.meta(c.secondaryText),
              ),
            ],
          ),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              OutlinedButton.icon(
                onPressed: onKararBagla,
                icon: const Icon(Icons.gavel_outlined, size: 16),
                label: Text(bagli ? 'Değiştir' : 'Karar Bağla'),
              ),
              if (bagli && onTemizle != null)
                TextButton(onPressed: onTemizle, child: const Text('Kaldır')),
            ],
          ),
        ],
      ),
    );
  }
}
