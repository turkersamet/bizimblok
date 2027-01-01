import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';

/// Bu ay tahsilat oranı kartı (`docs/10-ideal-ui-architecture.md` §5.2 & §8).
class TahsilatOraniKarti extends StatelessWidget {
  const TahsilatOraniKarti({
    super.key,
    required this.yuzde,
    required this.borcsuzBolumSayisi,
    required this.toplamBolumSayisi,
    this.tahsilEdilenKurus,
    this.toplamTahakkukKurus,
  });

  final int yuzde;
  final int borcsuzBolumSayisi;
  final int toplamBolumSayisi;
  final int? tahsilEdilenKurus;
  final int? toplamTahakkukKurus;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final clamped = yuzde.clamp(0, 100);
    final toneColor = clamped >= 85
        ? c.success
        : (clamped >= 60 ? c.warning : c.danger);

    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Bu Ay Tahsilat',
              style: AppTypography.meta(
                c.secondaryText,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                Text(
                  '%$clamped',
                  style: AppTypography.money(
                    c.brandText,
                    size: 24,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
                Text(
                  '($borcsuzBolumSayisi/$toplamBolumSayisi bölüm)',
                  style: AppTypography.meta(
                    c.secondaryText,
                  ).copyWith(fontFeatures: AppTypography.tabularFigures),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            ClipRRect(
              borderRadius: AppRadius.pillBorder,
              child: LinearProgressIndicator(
                value: clamped / 100.0,
                minHeight: 8,
                color: toneColor,
                backgroundColor: c.border,
              ),
            ),
            if (tahsilEdilenKurus != null && toplamTahakkukKurus != null) ...[
              const SizedBox(height: 6),
              Text(
                '${formatKurusTL(tahsilEdilenKurus!)} / ${formatKurusTL(toplamTahakkukKurus!)}',
                style: AppTypography.meta(
                  c.secondaryText,
                ).copyWith(fontFeatures: AppTypography.tabularFigures),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Bütçe vs gerçekleşen yatay bar kartı (`%80` sarı, `%100+` turuncu/kırmızı).
class ButceGerceklesenKarti extends StatelessWidget {
  const ButceGerceklesenKarti({super.key, required this.kalemler});

  final List<Map<String, dynamic>> kalemler;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Bütçe vs Gerçekleşen',
              style: AppTypography.cardTitle(c.brandText),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (kalemler.isEmpty)
              Text(
                'Aktif gider bütçe kalemi bulunmuyor.',
                style: AppTypography.body(c.secondaryText),
              )
            else
              for (var i = 0; i < kalemler.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.sm),
                _ButceBarSatiri(item: kalemler[i]),
              ],
          ],
        ),
      ),
    );
  }
}

class _ButceBarSatiri extends StatelessWidget {
  const _ButceBarSatiri({required this.item});

  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final kategori = '${item['kategori'] ?? ''}';
    final planlanan = (item['planlananKurus'] as num?)?.toInt() ?? 0;
    final gerceklesen = (item['gerceklesenKurus'] as num?)?.toInt() ?? 0;
    final yuzde = (item['yuzde'] as num?)?.toInt() ?? 0;
    final barColor = yuzde >= 100
        ? c.danger
        : (yuzde >= 80 ? c.warning : Theme.of(context).colorScheme.primary);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xxs,
          children: [
            Text(
              kategori,
              style: AppTypography.body(c.brandText, weight: FontWeight.w600),
            ),
            Text(
              '%$yuzde · ${formatKurusTL(gerceklesen)} / ${formatKurusTL(planlanan)}',
              style: AppTypography.meta(
                yuzde >= 100 ? c.dangerText : c.secondaryText,
              ).copyWith(fontFeatures: AppTypography.tabularFigures),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: AppRadius.pillBorder,
          child: LinearProgressIndicator(
            value: (yuzde / 100.0).clamp(0.0, 1.0),
            minHeight: 7,
            color: barColor,
            backgroundColor: c.border,
          ),
        ),
      ],
    );
  }
}

/// 3 Aylık nakit akışı tahmini kartı.
class NakitAkisTahminKarti extends StatelessWidget {
  const NakitAkisTahminKarti({super.key, required this.aylar});

  final List<Map<String, dynamic>> aylar;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '3 Aylık Nakit Akışı Tahmini',
              style: AppTypography.cardTitle(c.brandText),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (aylar.isEmpty)
              Text(
                'Tahmin üretmek için periyodik şablon tanımlayın.',
                style: AppTypography.body(c.secondaryText),
              )
            else
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [for (final ay in aylar) _NakitAyKutusu(ay: ay)],
              ),
          ],
        ),
      ),
    );
  }
}

class _NakitAyKutusu extends StatelessWidget {
  const _NakitAyKutusu({required this.ay});

  final Map<String, dynamic> ay;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final etiket = '${ay['ayEtiketi'] ?? ''}';
    final gelir = (ay['beklenenGelirKurus'] as num?)?.toInt() ?? 0;
    final gider = (ay['beklenenGiderKurus'] as num?)?.toInt() ?? 0;
    final net = gelir - gider;

    return Container(
      constraints: const BoxConstraints(minWidth: 160),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: c.secondaryText.withValues(alpha: 0.05),
        borderRadius: AppRadius.controlBorder,
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            etiket,
            style: AppTypography.body(c.brandText, weight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Gelir: ${formatKurusTL(gelir)}',
            style: AppTypography.meta(
              c.successText,
            ).copyWith(fontFeatures: AppTypography.tabularFigures),
          ),
          Text(
            'Gider: ${formatKurusTL(gider)}',
            style: AppTypography.meta(
              c.dangerText,
            ).copyWith(fontFeatures: AppTypography.tabularFigures),
          ),
          const Divider(height: AppSpacing.xs),
          Text(
            'Net: ${formatKurusTL(net)}',
            style: AppTypography.meta(net >= 0 ? c.brandText : c.dangerText)
                .copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: AppTypography.tabularFigures,
                ),
          ),
        ],
      ),
    );
  }
}

/// Tıklanabilir alacak yaşlandırma şeridi (`1–30 / 31–60 / 61–90 / 90+ gün`).
class AlacakYaslandirmaSeridi extends StatelessWidget {
  const AlacakYaslandirmaSeridi({
    super.key,
    required this.gun1_30Kurus,
    required this.gun31_60Kurus,
    required this.gun61_90Kurus,
    required this.gun90PlusKurus,
    this.seciliDilim,
    this.onDilimSec,
  });

  final int gun1_30Kurus;
  final int gun31_60Kurus;
  final int gun61_90Kurus;
  final int gun90PlusKurus;
  final String? seciliDilim;
  final ValueChanged<String?>? onDilimSec;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final dilimler = <(String, String, int, AppStatusTone)>[
      ('1-30', '1–30 gün', gun1_30Kurus, AppStatusTone.warning),
      ('31-60', '31–60 gün', gun31_60Kurus, AppStatusTone.caution),
      ('61-90', '61–90 gün', gun61_90Kurus, AppStatusTone.danger),
      ('90+', '90+ gün', gun90PlusKurus, AppStatusTone.danger),
    ];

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
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              children: [
                Text(
                  'Alacak Yaşlandırma',
                  style: AppTypography.cardTitle(c.brandText),
                ),
                if (seciliDilim != null && onDilimSec != null)
                  TextButton(
                    onPressed: () => onDilimSec!(null),
                    child: const Text('Filtreyi Temizle'),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final (key, label, tutar, tone) in dilimler)
                  InkWell(
                    borderRadius: AppRadius.pillBorder,
                    onTap: onDilimSec == null
                        ? null
                        : () => onDilimSec!(seciliDilim == key ? null : key),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: AppRadius.pillBorder,
                        border: Border.all(
                          color: seciliDilim == key
                              ? Theme.of(context).colorScheme.primary
                              : c.border,
                          width: seciliDilim == key ? 2 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppStatusChip(label: label, tone: tone),
                          const SizedBox(width: 6),
                          Text(
                            formatKurusTL(tutar),
                            style: AppTypography.meta(c.brandText).copyWith(
                              fontWeight: FontWeight.w700,
                              fontFeatures: AppTypography.tabularFigures,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Yönetici Komuta Merkezi `+ Hızlı İşlem` menüsü (max 5 madde — §5.2).
class HizliIslemMenuButton extends StatelessWidget {
  const HizliIslemMenuButton({
    super.key,
    required this.onGiderOde,
    required this.onGelirTahsilEt,
    required this.onTahsilatEkle,
    required this.onTopluAidat,
    required this.onKisiEkle,
  });

  final VoidCallback onGiderOde;
  final VoidCallback onGelirTahsilEt;
  final VoidCallback onTahsilatEkle;
  final VoidCallback onTopluAidat;
  final VoidCallback onKisiEkle;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Hızlı İşlem',
      onSelected: (v) {
        switch (v) {
          case 'gider':
            onGiderOde();
          case 'gelir':
            onGelirTahsilEt();
          case 'tahsilat':
            onTahsilatEkle();
          case 'toplu_aidat':
            onTopluAidat();
          case 'kisi':
            onKisiEkle();
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: 'gider',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.money_off_outlined),
            title: Text('Gider Kaydet ve Öde'),
          ),
        ),
        PopupMenuItem(
          value: 'gelir',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.attach_money),
            title: Text('Gelir Kaydet ve Tahsil Et'),
          ),
        ),
        PopupMenuItem(
          value: 'tahsilat',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.payments_outlined),
            title: Text('Tahsilat Ekle'),
          ),
        ),
        PopupMenuItem(
          value: 'toplu_aidat',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.groups_outlined),
            title: Text('Toplu Aidat Oluştur'),
          ),
        ),
        PopupMenuItem(
          value: 'kisi',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.person_add_outlined),
            title: Text('Kişi / Sakin Ekle'),
          ),
        ),
      ],
      child: AbsorbPointer(
        child: FilledButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Hızlı İşlem'),
        ),
      ),
    );
  }
}
