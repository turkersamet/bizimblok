import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';
import '../models/yapi_models.dart';

enum BolumKartAksiyon {
  aidatAkisi,
  duzenle,
  borclandir,
  tahsilat,
  talepler,
  davalar,
}

/// Sabit `maxHeight` olmadan `minHeight` + `Wrap` + `Semantics` ile esneyen
/// `BolumKarti` (`docs/06-ui-screens-ux.md` §3).
class BolumKarti extends StatelessWidget {
  const BolumKarti({
    super.key,
    required this.bolum,
    this.onTap,
    this.onAidatAkisi,
    this.onTahsilEt,
    this.onDuzenle,
    this.onBorclandir,
    this.onTalepler,
    this.onDavalar,
    this.nowUtc,
  });

  final Bolum bolum;
  final VoidCallback? onTap;
  final VoidCallback? onAidatAkisi;
  final VoidCallback? onTahsilEt;
  final VoidCallback? onDuzenle;
  final VoidCallback? onBorclandir;
  final VoidCallback? onTalepler;
  final VoidCallback? onDavalar;
  final DateTime? nowUtc;

  String get _tipEtiketi => switch (bolum.tip) {
    BolumTipi.daire => 'Daire',
    BolumTipi.isYeri => 'İş Yeri',
    BolumTipi.ticariOrtakAlan => 'Ortak Alan',
  };

  String? get _iletisimMetni {
    final raw = bolum.iletisimBilgisi?.trim();
    if (raw == null || raw.isEmpty) return null;
    if (raw.contains('@')) return raw;
    return formatTelefonTR(raw);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final gecikmeGun = bolum.enEskiGecikmisSonOdeme != null
        ? gecikmeGunuHesapla(bolum.enEskiGecikmisSonOdeme!, nowUtc: nowUtc)
        : 0;
    final iletisim = _iletisimMetni;

    final hasMenu =
        onAidatAkisi != null ||
        onDuzenle != null ||
        onBorclandir != null ||
        onTahsilEt != null ||
        onTalepler != null ||
        onDavalar != null;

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
                // En solda yalnızca bağımsız bölüm numarası
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 36),
                  child: Text(
                    '${bolum.bolumNumarasi}',
                    textAlign: TextAlign.center,
                    style: AppTypography.screenTitle(
                      c.brandText,
                    ).copyWith(fontFeatures: AppTypography.tabularFigures),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Üst satır: Kişi adı + sağında iletişim bilgisi + durum rozetleri
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xxs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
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
                              if (iletisim != null)
                                Text(
                                  iletisim,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.meta(c.secondaryText),
                                ),
                            ],
                          ),
                          Wrap(
                            spacing: AppSpacing.xxs,
                            runSpacing: AppSpacing.xxs,
                            crossAxisAlignment: WrapCrossAlignment.center,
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
                      // Alt satır: Solda rozetler sabit, sağda gecikmiş alacak tutarı
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xxs,
                        children: [
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xxs,
                            crossAxisAlignment: WrapCrossAlignment.center,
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
                        ],
                      ),
                    ],
                  ),
                ),
                if (hasMenu)
                  PopupMenuButton<BolumKartAksiyon>(
                    tooltip: 'Bölüm İşlemleri',
                    icon: const Icon(Icons.more_vert, size: 20),
                    onSelected: (aksiyon) {
                      switch (aksiyon) {
                        case BolumKartAksiyon.aidatAkisi:
                          onAidatAkisi?.call();
                        case BolumKartAksiyon.duzenle:
                          onDuzenle?.call();
                        case BolumKartAksiyon.borclandir:
                          onBorclandir?.call();
                        case BolumKartAksiyon.tahsilat:
                          onTahsilEt?.call();
                        case BolumKartAksiyon.talepler:
                          onTalepler?.call();
                        case BolumKartAksiyon.davalar:
                          onDavalar?.call();
                      }
                    },
                    itemBuilder: (_) => [
                      if (onAidatAkisi != null)
                        const PopupMenuItem(
                          value: BolumKartAksiyon.aidatAkisi,
                          child: ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.receipt_long_outlined),
                            title: Text('Aidat Akışı'),
                          ),
                        ),
                      if (onDuzenle != null)
                        const PopupMenuItem(
                          value: BolumKartAksiyon.duzenle,
                          child: ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.edit_outlined),
                            title: Text('Bölüm Bilgilerini Düzenle'),
                          ),
                        ),
                      if (onBorclandir != null)
                        const PopupMenuItem(
                          value: BolumKartAksiyon.borclandir,
                          child: ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.note_add_outlined),
                            title: Text('Tekil Borçlandırma'),
                          ),
                        ),
                      if (onTahsilEt != null)
                        const PopupMenuItem(
                          value: BolumKartAksiyon.tahsilat,
                          child: ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.payments_outlined),
                            title: Text('Ödeme / Tahsilat Ekle'),
                          ),
                        ),
                      if (onTalepler != null)
                        PopupMenuItem(
                          enabled: bolum.toplamTalepSayisi > 0,
                          value: BolumKartAksiyon.talepler,
                          child: ListTile(
                            enabled: bolum.toplamTalepSayisi > 0,
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.construction_outlined),
                            title: Text(
                              bolum.toplamTalepSayisi > 0
                                  ? 'Talep / Arıza (${bolum.toplamTalepSayisi})'
                                  : 'Talep / Arıza (0)',
                            ),
                          ),
                        ),
                      if (onDavalar != null)
                        PopupMenuItem(
                          enabled: bolum.toplamDavaSayisi > 0,
                          value: BolumKartAksiyon.davalar,
                          child: ListTile(
                            enabled: bolum.toplamDavaSayisi > 0,
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.gavel_outlined),
                            title: Text(
                              bolum.toplamDavaSayisi > 0
                                  ? 'Dava / İcra (${bolum.toplamDavaSayisi})'
                                  : 'Dava / İcra (0)',
                            ),
                          ),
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
