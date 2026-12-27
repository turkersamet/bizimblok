import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';
import '../models/yapi_models.dart';

/// Sabit `maxHeight` olmadan `minHeight` + `Wrap` + `Semantics` ile esneyen
/// `YapiKarti` (`docs/06-ui-screens-ux.md` §3).
class YapiKarti extends StatelessWidget {
  const YapiKarti({super.key, required this.yapi, this.onTap, this.nowUtc});

  final Yapi yapi;
  final VoidCallback? onTap;
  final DateTime? nowUtc;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final isToplu = yapi.tip == YapiTipi.toplu;
    final icon = switch (yapi.tur) {
      YapiTuru.site => Icons.location_city_rounded,
      YapiTuru.blok => Icons.domain_rounded,
      YapiTuru.tesis => Icons.business_rounded,
      YapiTuru.apartman => Icons.apartment_rounded,
    };

    final kalanGun = yapi.aktifProjeBitisTarihi != null
        ? gunFarkiIstanbul(
            yapi.aktifProjeBitisTarihi!,
            istanbulBugun(nowUtc: nowUtc),
          )
        : null;

    return Card(
      child: InkWell(
        borderRadius: AppRadius.cardBorder,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 112),
          child: Padding(
            padding: AppSpacing.cardPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1. Satır: Simge + Ad + 1 kritik durum rozeti
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      icon,
                      color: Theme.of(context).colorScheme.primary,
                      size: 26,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        yapi.ad,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.cardTitle(c.brandText),
                      ),
                    ),
                    if (yapi.hariciYonetimMi) ...[
                      const SizedBox(width: AppSpacing.xs),
                      const AppStatusChip(
                        label: 'Harici Yönetim',
                        tone: AppStatusTone.info,
                      ),
                    ] else if (yapi.aktifProjeGeciciMi) ...[
                      const SizedBox(width: AppSpacing.xs),
                      const AppStatusChip(
                        label: 'Geçici Bütçe',
                        tone: AppStatusTone.caution,
                      ),
                    ] else if (kalanGun == null || kalanGun <= 30) ...[
                      const SizedBox(width: AppSpacing.xs),
                      AppStatusChip(
                        label: kalanGun == null
                            ? 'Proje Eksik'
                            : (kalanGun < 0
                                  ? 'Süresi Doldu'
                                  : (kalanGun == 0
                                        ? 'Bugün Doluyor'
                                        : '$kalanGun Gün')),
                        tone: kalanGun == null || kalanGun < 0
                            ? AppStatusTone.danger
                            : AppStatusTone.warning,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                // 2. Satır: Blok / Bölüm sayısı & iletişim kişisi
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xxs,
                  children: [
                    Text(
                      isToplu
                          ? '${yapi.blokSayisi} Blok | ${yapi.toplamBolumSayisi} Bölüm'
                          : '${yapi.toplamBolumSayisi} Bölüm',
                      style: AppTypography.meta(c.secondaryText),
                    ),
                    if (yapi.iletisimKisiAdi?.isNotEmpty == true)
                      Text(
                        yapi.iletisimKisiAdi!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.meta(c.secondaryText),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                // 3. Satır: Gecikmiş bakiye & sayaçlar
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xxs,
                  children: [
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xxs,
                      children: [
                        if (yapi.gecikmisAlacakKurus > 0)
                          Text(
                            'Alacak: ${formatKurusTL(yapi.gecikmisAlacakKurus)}',
                            style: AppTypography.money(
                              c.dangerText,
                              size: 13.5,
                            ),
                          ),
                        if (yapi.gecikmisBorcKurus > 0)
                          Text(
                            'Borç: ${formatKurusTL(yapi.gecikmisBorcKurus)}',
                            style: AppTypography.money(
                              c.cautionText,
                              size: 13.5,
                            ),
                          ),
                      ],
                    ),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xxs,
                      children: [
                        AppStatBadge(
                          icon: Icons.construction,
                          count: yapi.acikTalepSayisi,
                          semanticsLabel: '${yapi.acikTalepSayisi} açık talep',
                        ),
                        AppStatBadge(
                          icon: Icons.engineering,
                          count: yapi.gorevliSayisi,
                          semanticsLabel: '${yapi.gorevliSayisi} görevli',
                        ),
                        AppStatBadge(
                          icon: Icons.balance,
                          count: yapi.aktifDavaSayisi,
                          semanticsLabel: '${yapi.aktifDavaSayisi} aktif dava',
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
