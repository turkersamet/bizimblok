import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';
import '../models/yapi_models.dart';

/// Sabit `maxHeight` olmadan `minHeight` + `Wrap` + `Semantics` ile esneyen
/// `BolumKarti` (`docs/06-ui-screens-ux.md` §3).
class BolumKarti extends StatelessWidget {
  const BolumKarti({super.key, required this.bolum, this.onTap, this.nowUtc});

  final Bolum bolum;
  final VoidCallback? onTap;
  final DateTime? nowUtc;

  String get _tipEtiketi => switch (bolum.tip) {
    BolumTipi.daire => 'Daire',
    BolumTipi.isYeri => 'İş Yeri',
    BolumTipi.ticariOrtakAlan => 'Ortak Alan',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final gecikmeGun = bolum.enEskiGecikmisSonOdeme != null
        ? gecikmeGunuHesapla(bolum.enEskiGecikmisSonOdeme!, nowUtc: nowUtc)
        : 0;

    return Card(
      child: InkWell(
        borderRadius: AppRadius.cardBorder,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 76),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 40),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${bolum.bolumNumarasi}',
                        style: AppTypography.screenTitle(
                          c.brandText,
                        ).copyWith(fontFeatures: AppTypography.tabularFigures),
                      ),
                      if (bolum.kapiNumarasi?.isNotEmpty == true)
                        Text(
                          bolum.kapiNumarasi!,
                          style: AppTypography.meta(c.secondaryText),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xxs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Text(
                            bolum.iletisimKisiAdi?.isNotEmpty == true
                                ? bolum.iletisimKisiAdi!
                                : 'İletişim Kişisi Yok',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body(
                              c.brandText,
                              weight: FontWeight.w600,
                            ),
                          ),
                          Wrap(
                            spacing: AppSpacing.xxs,
                            runSpacing: AppSpacing.xxs,
                            children: [
                              if (bolum.dolulukDurumu != DolulukDurumu.dolu)
                                AppStatusChip(
                                  label:
                                      bolum.dolulukDurumu == DolulukDurumu.bos
                                      ? 'Boş Bölüm'
                                      : 'Tadilatta',
                                  tone: AppStatusTone.neutral,
                                ),
                              AppStatusChip(
                                label: _tipEtiketi,
                                tone: AppStatusTone.info,
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xxs + 2),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xxs,
                        children: [
                          if (bolum.gecikmisBakiyeKurus > 0)
                            Text(
                              gecikmeGun > 0
                                  ? '${formatKurusTL(bolum.gecikmisBakiyeKurus)} | $gecikmeGun Gün'
                                  : formatKurusTL(bolum.gecikmisBakiyeKurus),
                              style: AppTypography.money(
                                c.dangerText,
                                size: 13.5,
                              ),
                            ),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xxs,
                            children: [
                              AppStatBadge(
                                icon: Icons.construction,
                                count: bolum.acikTalepSayisi,
                                semanticsLabel:
                                    '${bolum.acikTalepSayisi} açık talep',
                              ),
                              AppStatBadge(
                                icon: Icons.balance,
                                count: bolum.aktifDavaSayisi,
                                semanticsLabel:
                                    '${bolum.aktifDavaSayisi} aktif dava',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
