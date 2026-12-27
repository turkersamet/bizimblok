import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';
import '../models/finans_models.dart';

/// Sabit `maxHeight` olmadan esneyen `CuzdanKarti`.
class CuzdanKarti extends StatelessWidget {
  const CuzdanKarti({super.key, required this.cuzdan, this.onTap});

  final Cuzdan cuzdan;
  final VoidCallback? onTap;

  IconData get _icon => switch (cuzdan.tip) {
    'banka' => Icons.account_balance_outlined,
    'krediKarti' => Icons.credit_card_outlined,
    'kredi' => Icons.request_quote_outlined,
    _ => Icons.payments_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final isBorc = cuzdan.tur == 'borc';

    return Card(
      child: InkWell(
        borderRadius: AppRadius.cardBorder,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: AppSpacing.cardPadding,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _icon,
                      color: isBorc
                          ? c.dangerText
                          : Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            cuzdan.gorunenAd,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body(
                              c.brandText,
                              weight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          AppStatusChip(
                            label: cuzdan.fonTuru,
                            tone: isBorc
                                ? AppStatusTone.danger
                                : AppStatusTone.neutral,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Text(
                  formatKurusTL(cuzdan.guncelBakiyeKurus),
                  style: AppTypography.money(
                    isBorc ? c.dangerText : c.brandText,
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

/// Esnek `TahakkukKarti` (UI etiketi: "Borç / Alacak Kaydı").
class TahakkukKarti extends StatelessWidget {
  const TahakkukKarti({
    super.key,
    required this.tahakkuk,
    this.onTap,
    this.onTersKayit,
  });

  final Tahakkuk tahakkuk;
  final VoidCallback? onTap;
  final VoidCallback? onTersKayit;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final karsiTaraf = tahakkuk.gelirMi
        ? tahakkuk.hedefAdi
        : tahakkuk.kaynakAdi;
    final amountColor = tahakkuk.tersKayitMi || tahakkuk.tersKayitlaKapatildiMi
        ? c.secondaryText
        : (!tahakkuk.gelirMi
              ? c.dangerText
              : (!tahakkuk.aktifMi ? c.successText : c.brandText));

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
                crossAxisAlignment: WrapCrossAlignment.start,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          tahakkuk.aciklama,
                          style: AppTypography.body(
                            c.brandText,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${formatTarihTR(tahakkuk.zamani)} · ${tahakkuk.kategori} · $karsiTaraf',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${tahakkuk.gelirMi ? '+' : '-'}${formatKurusTL(tahakkuk.tutarKurus)}',
                        style: AppTypography.money(amountColor),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tahakkuk.aktifMi
                            ? 'Kalan: ${formatKurusTL(tahakkuk.guncelBakiyeKurus)}'
                            : (tahakkuk.tersKayitlaKapatildiMi
                                  ? 'İptal Edildi'
                                  : 'Ödendi'),
                        style: AppTypography.meta(c.secondaryText),
                      ),
                    ],
                  ),
                ],
              ),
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
                      if (!tahakkuk.aktifMi &&
                          !tahakkuk.tersKayitlaKapatildiMi &&
                          !tahakkuk.tersKayitMi)
                        const AppStatusChip(
                          label: 'Ödendi',
                          tone: AppStatusTone.success,
                        ),
                      if (tahakkuk.tersKayitMi)
                        const AppStatusChip(
                          label: 'Ters Kayıt',
                          tone: AppStatusTone.neutral,
                        ),
                      if (tahakkuk.tersKayitlaKapatildiMi)
                        const AppStatusChip(
                          label: 'Düzeltildi',
                          tone: AppStatusTone.caution,
                        ),
                      if (tahakkuk.acilisDevriMi)
                        const AppStatusChip(
                          label: 'Açılış Devri',
                          tone: AppStatusTone.info,
                        ),
                      if (tahakkuk.butceDisiMi)
                        const AppStatusChip(
                          label: 'Bütçe Dışı',
                          tone: AppStatusTone.warning,
                        ),
                    ],
                  ),
                  if (tahakkuk.aktifMi &&
                      !tahakkuk.tersKayitMi &&
                      onTersKayit != null)
                    TextButton(
                      onPressed: onTersKayit,
                      style: TextButton.styleFrom(
                        foregroundColor: c.dangerText,
                      ),
                      child: const Text('Düzelt / Geri Al'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Esnek `TahsilatKarti`.
class TahsilatKarti extends StatelessWidget {
  const TahsilatKarti({super.key, required this.tahsilat, this.onTap});

  final Tahsilat tahsilat;
  final VoidCallback? onTap;

  IconData get _icon => switch (tahsilat.yontem) {
    'nakit' => Icons.payments_outlined,
    'krediKarti' => Icons.credit_card_outlined,
    'mahsup' => Icons.swap_horiz_rounded,
    _ => Icons.account_balance_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Card(
      child: InkWell(
        borderRadius: AppRadius.cardBorder,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: AppSpacing.cardPadding,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_icon, color: c.successText),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            tahsilat.aciklama ?? 'Tahsilat',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body(
                              c.brandText,
                              weight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${formatTarihSaatTR(tahsilat.zamani)} · '
                            '${tahsilat.kaynakCuzdanAdi} → ${tahsilat.hedefCuzdanAdi}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.meta(c.secondaryText),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Text(
                  formatKurusTL(tahsilat.tutarKurus),
                  style: AppTypography.money(c.successText),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
