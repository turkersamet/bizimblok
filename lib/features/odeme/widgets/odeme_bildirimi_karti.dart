import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';
import '../models/odeme_bildirimi.dart';

/// Esnek `OdemeBildirimiKarti` (`minHeight`, `Wrap`, zero overflow at `2.0x`).
class OdemeBildirimiKarti extends StatelessWidget {
  const OdemeBildirimiKarti({
    super.key,
    required this.bildirim,
    this.onApprove,
    this.onReject,
    this.onViewDekont,
  });

  final OdemeBildirimi bildirim;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final VoidCallback? onViewDekont;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final (String label, AppStatusTone tone) = switch (bildirim.durum) {
      'onaylandi' => ('Onaylandı', AppStatusTone.success),
      'reddedildi' => ('Reddedildi', AppStatusTone.danger),
      _ => ('Beklemede', AppStatusTone.warning),
    };

    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      bildirim.gonderenAdi,
                      style: AppTypography.body(
                        c.brandText,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatTarihTR(bildirim.islemTarihi),
                      style: AppTypography.meta(c.secondaryText),
                    ),
                  ],
                ),
                Text(
                  formatKurusTL(bildirim.tutarKurus),
                  style: AppTypography.money(c.brandText),
                ),
              ],
            ),
            if (bildirim.bolumEtiketi?.isNotEmpty == true ||
                bildirim.hedefCuzdanAdi?.isNotEmpty == true) ...[
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xxs,
                children: [
                  Text(
                    'Bölüm: ${bildirim.bolumEtiketi ?? 'Genel (Bölümsüz)'}',
                    style: AppTypography.meta(c.secondaryText),
                  ),
                  if (bildirim.hedefCuzdanAdi?.isNotEmpty == true)
                    Text(
                      'Cüzdan: ${bildirim.hedefCuzdanAdi!}',
                      style: AppTypography.meta(c.secondaryText),
                    ),
                ],
              ),
            ],
            if (bildirim.aciklama?.isNotEmpty == true) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                bildirim.aciklama!,
                style: AppTypography.meta(c.secondaryText),
              ),
            ],
            if (bildirim.retNedeni?.isNotEmpty == true) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Ret Nedeni: ${bildirim.retNedeni!}',
                style: AppTypography.meta(c.dangerText),
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Wrap(
                  spacing: AppSpacing.xxs,
                  runSpacing: AppSpacing.xxs,
                  children: [
                    AppStatusChip(label: label, tone: tone),
                    if (bildirim.dekontPath?.isNotEmpty == true)
                      onViewDekont != null
                          ? ActionChip(
                              avatar: const Icon(Icons.attach_file, size: 16),
                              label: const Text('Dekontu Gör'),
                              onPressed: onViewDekont,
                            )
                          : const AppStatusChip(
                              label: 'Dekontlu',
                              tone: AppStatusTone.info,
                              icon: Icons.attach_file,
                            ),
                  ],
                ),
                if (bildirim.durum == 'beklemede' &&
                    (onApprove != null || onReject != null))
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xxs,
                    children: [
                      if (onReject != null)
                        TextButton(
                          onPressed: onReject,
                          style: TextButton.styleFrom(
                            foregroundColor: c.dangerText,
                          ),
                          child: const Text('Reddet'),
                        ),
                      if (onApprove != null)
                        FilledButton(
                          onPressed: onApprove,
                          child: const Text('Onayla'),
                        ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
