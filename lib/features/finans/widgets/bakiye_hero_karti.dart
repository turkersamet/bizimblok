import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../models/finans_models.dart';

/// `Kasadaki Gerçek Para` hero kartı (`docs/10-ideal-ui-architecture.md` §6.1).
/// Teknik `genel_*` cüzdanlarını **kesinlikle** toplamdan ve listeden hariç tutar.
class BakiyeHeroKarti extends StatelessWidget {
  const BakiyeHeroKarti({
    super.key,
    required this.cuzdanlar,
    this.onTap,
    this.baslik = 'Kasadaki Gerçek Para',
    this.altNot = 'Banka + Nakit (teknik genel cüzdanlar hariç)',
  });

  final List<Cuzdan> cuzdanlar;
  final VoidCallback? onTap;
  final String baslik;
  final String altNot;

  bool _isTeknikGenel(Cuzdan c) {
    final adLower = c.gorunenAd.toLowerCase();
    final idLower = c.id.toLowerCase();
    return idLower.contains('genel') && c.tip == 'genel' ||
        c.tip == 'genel' ||
        adLower == 'genel';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final gorunurCuzdanlar = cuzdanlar
        .where((cz) => !_isTeknikGenel(cz) && cz.tur != 'borc')
        .toList();
    final toplamKurus = gorunurCuzdanlar.fold<int>(
      0,
      (sum, cz) => sum + cz.guncelBakiyeKurus,
    );

    return Card(
      child: InkWell(
        borderRadius: AppRadius.cardBorder,
        onTap: onTap,
        child: Padding(
          padding: AppSpacing.cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xxs,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 20,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Flexible(
                        child: Text(
                          baslik,
                          style: AppTypography.body(
                            c.secondaryText,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (onTap != null)
                    Text(
                      'Cüzdanlar ›',
                      style: AppTypography.meta(
                        Theme.of(context).colorScheme.primary,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                formatKurusTL(toplamKurus),
                style: AppTypography.money(
                  c.brandText,
                  size: 28,
                ).copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text(altNot, style: AppTypography.meta(c.secondaryText)),
              if (gorunurCuzdanlar.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final cz in gorunurCuzdanlar.take(6))
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: c.secondaryText.withValues(alpha: 0.08),
                          borderRadius: AppRadius.pillBorder,
                          border: Border.all(color: c.border),
                        ),
                        child: Text(
                          '${cz.gorunenAd}: ${formatKurusTL(cz.guncelBakiyeKurus)}',
                          style: AppTypography.meta(c.brandText).copyWith(
                            fontWeight: FontWeight.w600,
                            fontFeatures: AppTypography.tabularFigures,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
