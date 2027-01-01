import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';

/// Operasyon talep kartı (`docs/10-ideal-ui-architecture.md` §6.9).
class TalepKarti extends StatelessWidget {
  const TalepKarti({
    super.key,
    required this.baslik,
    required this.kategori,
    required this.oncelik,
    required this.durum,
    this.konum,
    this.fotoSayisi = 0,
    this.atananAdi,
    this.onTap,
    this.aksiyon,
  });

  final String baslik;
  final String kategori;
  final String oncelik;
  final String durum;
  final String? konum;
  final int fotoSayisi;
  final String? atananAdi;
  final VoidCallback? onTap;
  final Widget? aksiyon;

  AppStatusTone get _oncelikTone => switch (oncelik) {
    'acil' => AppStatusTone.danger,
    'yuksek' => AppStatusTone.caution,
    'normal' => AppStatusTone.info,
    _ => AppStatusTone.neutral,
  };

  AppStatusTone get _durumTone => switch (durum) {
    'cozuldu' || 'kapatildi' => AppStatusTone.success,
    'islemde' || 'inceleniyor' => AppStatusTone.warning,
    _ => AppStatusTone.neutral,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final isAcil = oncelik == 'acil';

    return Card(
      child: InkWell(
        borderRadius: AppRadius.cardBorder,
        onTap: onTap,
        child: Container(
          decoration: isAcil
              ? BoxDecoration(
                  border: Border(left: BorderSide(color: c.danger, width: 4)),
                )
              : null,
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
                    baslik,
                    style: AppTypography.body(
                      c.brandText,
                      weight: FontWeight.w600,
                    ),
                  ),
                  Wrap(
                    spacing: AppSpacing.xxs,
                    children: [
                      AppStatusChip(label: oncelik, tone: _oncelikTone),
                      AppStatusChip(label: durum, tone: _durumTone),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxs),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xxs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(kategori, style: AppTypography.meta(c.secondaryText)),
                  if (konum != null && konum!.isNotEmpty)
                    Text(konum!, style: AppTypography.meta(c.secondaryText)),
                  if (fotoSayisi > 0)
                    AppStatBadge(
                      icon: Icons.photo_library_outlined,
                      count: fotoSayisi,
                      semanticsLabel: '$fotoSayisi fotoğraf',
                    ),
                  if (atananAdi != null && atananAdi!.isNotEmpty)
                    Text(
                      'Atanan: $atananAdi',
                      style: AppTypography.meta(c.secondaryText),
                    ),
                ],
              ),
              if (aksiyon != null) ...[
                const SizedBox(height: AppSpacing.xs),
                aksiyon!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Dava / icra takip kartı + aşama stepper'ı (`docs/10-ideal-ui-architecture.md` §6.9).
class DavaKarti extends StatelessWidget {
  const DavaKarti({
    super.key,
    required this.borcluEtiketi,
    required this.asama,
    required this.takipTutariKurus,
    this.avukatAdi,
    this.onPdfIndir,
    this.onTap,
  });

  final String borcluEtiketi;
  final String asama; // 'ihtar' | 'icra' | 'teblig' | 'itiraz' | 'kapali'
  final int takipTutariKurus;
  final String? avukatAdi;
  final VoidCallback? onPdfIndir;
  final VoidCallback? onTap;

  static const _asamalar = <String>[
    'ihtar',
    'icra',
    'teblig',
    'itiraz',
    'kapali',
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final aktifIdx = _asamalar.indexOf(asama.toLowerCase());
    final step = aktifIdx < 0 ? 0 : aktifIdx;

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
                  Text(
                    borcluEtiketi,
                    style: AppTypography.cardTitle(c.brandText),
                  ),
                  Text(
                    formatKurusTL(takipTutariKurus),
                    style: AppTypography.money(c.dangerText),
                  ),
                ],
              ),
              if (avukatAdi != null && avukatAdi!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  'Sorumlu Avukat: $avukatAdi',
                  style: AppTypography.meta(c.secondaryText),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xxs,
                children: [
                  for (var i = 0; i < _asamalar.length; i++)
                    AppStatusChip(
                      label: _asamalar[i].toUpperCase(),
                      tone: i < step
                          ? AppStatusTone.success
                          : (i == step
                                ? AppStatusTone.info
                                : AppStatusTone.neutral),
                    ),
                ],
              ),
              if (onPdfIndir != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: onPdfIndir,
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                    label: const Text('İcra Emri PDF'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Genel kurul kartı + hazirun yeter sayı barı (`docs/10-ideal-ui-architecture.md` §6.9).
class GenelKurulKarti extends StatelessWidget {
  const GenelKurulKarti({
    super.key,
    required this.baslik,
    required this.birinciTarih,
    this.ikinciTarih,
    required this.hazirunYuzdesi,
    required this.yeterSayiYuzdesi,
    this.vekaletSayisi = 0,
    this.kararSayisi = 0,
    this.onTap,
  });

  final String baslik;
  final DateTime birinciTarih;
  final DateTime? ikinciTarih;
  final int hazirunYuzdesi;
  final int yeterSayiYuzdesi;
  final int vekaletSayisi;
  final int kararSayisi;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final saglandi = hazirunYuzdesi >= yeterSayiYuzdesi;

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
                  Text(baslik, style: AppTypography.cardTitle(c.brandText)),
                  AppStatusChip(
                    label: saglandi ? 'Yeter Sayı Sağlandı' : 'Hazirun Eksik',
                    tone: saglandi
                        ? AppStatusTone.success
                        : AppStatusTone.warning,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '1. Toplantı: ${formatTarihSaatTR(birinciTarih)}'
                '${ikinciTarih != null ? ' · 2. Toplantı: ${formatTarihSaatTR(ikinciTarih!)}' : ''}',
                style: AppTypography.meta(c.secondaryText),
              ),
              const SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: AppRadius.pillBorder,
                child: LinearProgressIndicator(
                  value: (hazirunYuzdesi / 100.0).clamp(0.0, 1.0),
                  minHeight: 7,
                  color: saglandi ? c.success : c.warning,
                  backgroundColor: c.border,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xxs,
                children: [
                  Text(
                    'Hazirun: %$hazirunYuzdesi / %$yeterSayiYuzdesi',
                    style: AppTypography.meta(
                      c.brandText,
                    ).copyWith(fontFeatures: AppTypography.tabularFigures),
                  ),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      Text(
                        'Vekalet: $vekaletSayisi',
                        style: AppTypography.meta(c.secondaryText),
                      ),
                      Text(
                        'Karar: $kararSayisi',
                        style: AppTypography.meta(c.secondaryText),
                      ),
                    ],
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

/// Denetim izi fark kartı (`Eski Değer → Yeni Değer` + `Şerh Ekle` — §6.9).
class DenetimFarkKarti extends StatelessWidget {
  const DenetimFarkKarti({
    super.key,
    required this.tarih,
    required this.aktorEtiketi,
    required this.islemTipi,
    this.eskiDeger,
    this.yeniDeger,
    this.kendiIslemiMi = false,
    this.onSerhEkle,
  });

  final DateTime tarih;
  final String aktorEtiketi;
  final String islemTipi;
  final String? eskiDeger;
  final String? yeniDeger;
  final bool kendiIslemiMi;
  final VoidCallback? onSerhEkle;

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
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              children: [
                Text(
                  '$aktorEtiketi · ${formatTarihSaatTR(tarih)}',
                  style: AppTypography.meta(c.secondaryText),
                ),
                Wrap(
                  spacing: AppSpacing.xxs,
                  children: [
                    AppStatusChip(label: islemTipi, tone: AppStatusTone.info),
                    if (kendiIslemiMi)
                      const AppStatusChip(
                        label: 'Kendi İşlemi',
                        tone: AppStatusTone.caution,
                      ),
                  ],
                ),
              ],
            ),
            if (eskiDeger != null || yeniDeger != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${eskiDeger ?? "—"}  →  ${yeniDeger ?? "—"}',
                style: AppTypography.body(c.brandText, weight: FontWeight.w600),
              ),
            ],
            if (onSerhEkle != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onSerhEkle,
                  icon: const Icon(Icons.rate_review_outlined, size: 16),
                  label: const Text('Şerh Ekle'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
