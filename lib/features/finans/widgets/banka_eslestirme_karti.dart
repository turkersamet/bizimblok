import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';

/// Akıllı banka ekstresi eşleştirme kartı (`docs/10-ideal-ui-architecture.md` §6.7).
/// `< 600 px` ekranlarda yatay kaydırmalı tablo yerine kart/accordion olarak akar.
class BankaEslestirmeKarti extends StatelessWidget {
  const BankaEslestirmeKarti({
    super.key,
    required this.aciklama,
    required this.tarih,
    required this.tutarKurus,
    this.oneriEtiketi,
    this.guvenYuzdesi,
    this.onOnayla,
    this.onFarkliSec,
    this.onYokSay,
    this.islemYapiliyor = false,
  });

  final String aciklama;
  final DateTime tarih;
  final int tutarKurus;
  final String? oneriEtiketi;
  final int? guvenYuzdesi;
  final VoidCallback? onOnayla;
  final VoidCallback? onFarkliSec;
  final VoidCallback? onYokSay;
  final bool islemYapiliyor;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final hasOneri = oneriEtiketi != null && oneriEtiketi!.isNotEmpty;
    final tone = (guvenYuzdesi ?? 0) >= 85
        ? AppStatusTone.success
        : AppStatusTone.warning;

    return Card(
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
                        aciklama,
                        style: AppTypography.body(
                          c.brandText,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatTarihTR(tarih),
                        style: AppTypography.meta(c.secondaryText),
                      ),
                    ],
                  ),
                ),
                Text(
                  formatKurusTL(tutarKurus),
                  style: AppTypography.money(
                    tutarKurus >= 0 ? c.successText : c.dangerText,
                  ),
                ),
              ],
            ),
            if (hasOneri) ...[
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xxs,
                children: [
                  AppStatusChip(
                    label: guvenYuzdesi != null
                        ? 'Önerilen: $oneriEtiketi (%$guvenYuzdesi güven)'
                        : 'Önerilen: $oneriEtiketi',
                    tone: tone,
                    icon: Icons.auto_awesome,
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              children: [
                if (onOnayla != null && hasOneri)
                  FilledButton(
                    onPressed: islemYapiliyor ? null : onOnayla,
                    child: const Text('Onayla'),
                  ),
                if (onFarkliSec != null)
                  OutlinedButton(
                    onPressed: islemYapiliyor ? null : onFarkliSec,
                    child: const Text('Farklı Daire/Gider Seç'),
                  ),
                if (onYokSay != null)
                  TextButton(
                    onPressed: islemYapiliyor ? null : onYokSay,
                    child: const Text('Yok Say (Virman/Masraf)'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
