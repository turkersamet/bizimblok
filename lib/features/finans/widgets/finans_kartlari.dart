import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';
import '../models/finans_models.dart';

/// Sabit `maxHeight` olmadan esneyen `CuzdanKarti` (`docs/10-ideal-ui-architecture.md` §6.8).
class CuzdanKarti extends StatelessWidget {
  const CuzdanKarti({
    super.key,
    required this.cuzdan,
    this.onTap,
    this.onTransfer,
    this.iban,
    this.sonHareketText,
  });

  final Cuzdan cuzdan;
  final VoidCallback? onTap;
  final VoidCallback? onTransfer;
  final String? iban;
  final String? sonHareketText;

  IconData get _icon => switch (cuzdan.tip) {
    'banka' => Icons.account_balance_outlined,
    'krediKarti' => Icons.credit_card_outlined,
    'kredi' => Icons.request_quote_outlined,
    _ => Icons.payments_outlined,
  };

  String _maskIban(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    if (cleaned.length < 8) return cleaned;
    return '${cleaned.substring(0, 4)} **** **** ${cleaned.substring(cleaned.length - 4)}';
  }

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
                              Wrap(
                                spacing: AppSpacing.xxs,
                                runSpacing: AppSpacing.xxs,
                                children: [
                                  AppStatusChip(
                                    label: cuzdan.fonTuru,
                                    tone: isBorc
                                        ? AppStatusTone.danger
                                        : AppStatusTone.neutral,
                                  ),
                                  if (iban != null && iban!.trim().isNotEmpty)
                                    Text(
                                      _maskIban(iban!),
                                      style: AppTypography.meta(c.secondaryText)
                                          .copyWith(
                                            fontFeatures:
                                                AppTypography.tabularFigures,
                                          ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          formatKurusTL(cuzdan.guncelBakiyeKurus),
                          style: AppTypography.money(
                            isBorc ? c.dangerText : c.brandText,
                          ),
                        ),
                        if (sonHareketText != null)
                          Text(
                            sonHareketText!,
                            style: AppTypography.meta(c.secondaryText),
                          ),
                      ],
                    ),
                  ],
                ),
                if ((iban != null && iban!.trim().isNotEmpty) ||
                    onTransfer != null ||
                    onTap != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xxs,
                    children: [
                      if (iban != null && iban!.trim().isNotEmpty)
                        TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: iban!.trim()),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('IBAN kopyalandı.')),
                            );
                          },
                          icon: const Icon(Icons.copy, size: 16),
                          label: const Text('IBAN Kopyala'),
                        ),
                      if (onTransfer != null)
                        TextButton.icon(
                          onPressed: onTransfer,
                          icon: const Icon(Icons.swap_horiz, size: 16),
                          label: const Text('Aktarım Yap'),
                        ),
                      if (onTap != null)
                        TextButton(
                          onPressed: onTap,
                          child: const Text('Hareketler ›'),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Esnek `TahakkukKarti` (`Açık / Kısmi / Kapalı` görsel dili, ilerleme çubuğu &
/// `Detayı Göster` alt paneli — `docs/10-ideal-ui-architecture.md` §2.1 & §6.2).
class TahakkukKarti extends StatefulWidget {
  const TahakkukKarti({
    super.key,
    required this.tahakkuk,
    this.onTap,
    this.onTersKayit,
    this.onTahsilEt,
    this.onWhatsApp,
  });

  final Tahakkuk tahakkuk;
  final VoidCallback? onTap;
  final VoidCallback? onTersKayit;
  final VoidCallback? onTahsilEt;
  final VoidCallback? onWhatsApp;

  @override
  State<TahakkukKarti> createState() => _TahakkukKartiState();
}

class _TahakkukKartiState extends State<TahakkukKarti> {
  bool _detayAcik = false;

  @override
  Widget build(BuildContext context) {
    final tahakkuk = widget.tahakkuk;
    final c = context.appColors;
    final karsiTaraf = tahakkuk.gelirMi
        ? tahakkuk.hedefAdi
        : tahakkuk.kaynakAdi;

    final odenenKurus = (tahakkuk.tutarKurus - tahakkuk.guncelBakiyeKurus)
        .clamp(0, tahakkuk.tutarKurus);
    final kismiMi =
        tahakkuk.aktifMi &&
        !tahakkuk.tersKayitMi &&
        !tahakkuk.tersKayitlaKapatildiMi &&
        odenenKurus > 0 &&
        tahakkuk.guncelBakiyeKurus > 0;
    final oran = tahakkuk.tutarKurus > 0
        ? (odenenKurus / tahakkuk.tutarKurus).clamp(0.0, 1.0)
        : 0.0;

    final (String durumEtiketi, AppStatusTone durumTone) = tahakkuk.tersKayitMi
        ? ('Ters Kayıt', AppStatusTone.neutral)
        : tahakkuk.tersKayitlaKapatildiMi
        ? ('Düzeltildi', AppStatusTone.caution)
        : !tahakkuk.aktifMi
        ? ('Kapalı', AppStatusTone.success)
        : kismiMi
        ? ('Kısmi', AppStatusTone.caution)
        : ('Açık', AppStatusTone.warning);

    final amountColor = tahakkuk.tersKayitMi || tahakkuk.tersKayitlaKapatildiMi
        ? c.secondaryText
        : (!tahakkuk.gelirMi
              ? c.dangerText
              : (!tahakkuk.aktifMi ? c.successText : c.brandText));

    // Max 2 ana durum rozeti
    final rozetler = <Widget>[
      AppStatusChip(label: durumEtiketi, tone: durumTone),
      if (tahakkuk.acilisDevriMi)
        const AppStatusChip(label: 'Açılış Devri', tone: AppStatusTone.info)
      else if (tahakkuk.butceDisiMi)
        const AppStatusChip(label: 'Bütçe Dışı', tone: AppStatusTone.warning),
    ];

    return Card(
      child: InkWell(
        borderRadius: AppRadius.cardBorder,
        onTap: widget.onTap,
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
                                  : 'Tamamlandı'),
                        style: AppTypography.meta(c.secondaryText),
                      ),
                    ],
                  ),
                ],
              ),
              if (kismiMi) ...[
                const SizedBox(height: AppSpacing.xs),
                ClipRRect(
                  borderRadius: AppRadius.pillBorder,
                  child: LinearProgressIndicator(
                    value: oran,
                    minHeight: 6,
                    backgroundColor: c.border,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${formatKurusTL(odenenKurus)} / ${formatKurusTL(tahakkuk.tutarKurus)} ödendi',
                  style: AppTypography.meta(
                    c.secondaryText,
                  ).copyWith(fontFeatures: AppTypography.tabularFigures),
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
                    children: rozetler.take(2).toList(),
                  ),
                  Wrap(
                    spacing: AppSpacing.xxs,
                    runSpacing: AppSpacing.xxs,
                    children: [
                      TextButton.icon(
                        onPressed: () =>
                            setState(() => _detayAcik = !_detayAcik),
                        icon: Icon(
                          _detayAcik ? Icons.expand_less : Icons.expand_more,
                          size: 16,
                        ),
                        label: Text(
                          _detayAcik ? 'Detayı Gizle' : 'Detayı Göster',
                        ),
                      ),
                      if (tahakkuk.aktifMi &&
                          !tahakkuk.tersKayitMi &&
                          widget.onWhatsApp != null)
                        TextButton(
                          onPressed: widget.onWhatsApp,
                          child: const Text('WhatsApp'),
                        ),
                      if (tahakkuk.aktifMi &&
                          !tahakkuk.tersKayitMi &&
                          widget.onTahsilEt != null)
                        FilledButton(
                          onPressed: widget.onTahsilEt,
                          child: const Text('Tahsil Et'),
                        ),
                      if (tahakkuk.aktifMi &&
                          !tahakkuk.tersKayitMi &&
                          widget.onTersKayit != null)
                        TextButton(
                          onPressed: widget.onTersKayit,
                          style: TextButton.styleFrom(
                            foregroundColor: c.dangerText,
                          ),
                          child: const Text('Düzelt / Geri Al'),
                        ),
                    ],
                  ),
                ],
              ),
              if (_detayAcik) ...[
                const Divider(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: c.secondaryText.withValues(alpha: 0.05),
                    borderRadius: AppRadius.controlBorder,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Anapara: ${formatKurusTL(tahakkuk.tutarKurus)} · Ödenen: ${formatKurusTL(odenenKurus)} · Kalan: ${formatKurusTL(tahakkuk.guncelBakiyeKurus)}',
                        style: AppTypography.meta(
                          c.brandText,
                        ).copyWith(fontFeatures: AppTypography.tabularFigures),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Kaynak: ${tahakkuk.kaynakAdi} → Hedef: ${tahakkuk.hedefAdi}',
                        style: AppTypography.meta(c.secondaryText),
                      ),
                    ],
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

/// Esnek `TahsilatKarti` (`docs/10-ideal-ui-architecture.md` §6.3).
class TahsilatKarti extends StatelessWidget {
  const TahsilatKarti({
    super.key,
    required this.tahsilat,
    this.onTap,
    this.onDekontGor,
    this.onMakbuzPdf,
    this.onDuzelt,
    this.kendiIslemiMi = false,
  });

  final Tahsilat tahsilat;
  final VoidCallback? onTap;
  final VoidCallback? onDekontGor;
  final VoidCallback? onMakbuzPdf;
  final VoidCallback? onDuzelt;
  final bool kendiIslemiMi;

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
                              Wrap(
                                spacing: AppSpacing.xs,
                                runSpacing: AppSpacing.xxs,
                                crossAxisAlignment: WrapCrossAlignment.center,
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
                                  if (kendiIslemiMi)
                                    const AppStatusChip(
                                      label: 'Kendi İşlemi',
                                      tone: AppStatusTone.info,
                                    ),
                                ],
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
                if (onDekontGor != null ||
                    onMakbuzPdf != null ||
                    onDuzelt != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xxs,
                    children: [
                      if (onDekontGor != null)
                        TextButton.icon(
                          onPressed: onDekontGor,
                          icon: const Icon(Icons.receipt_outlined, size: 16),
                          label: const Text('Dekontu Gör'),
                        ),
                      if (onMakbuzPdf != null)
                        TextButton.icon(
                          onPressed: onMakbuzPdf,
                          icon: const Icon(
                            Icons.picture_as_pdf_outlined,
                            size: 16,
                          ),
                          label: const Text('Makbuz PDF'),
                        ),
                      if (onDuzelt != null)
                        TextButton(
                          onPressed: onDuzelt,
                          style: TextButton.styleFrom(
                            foregroundColor: c.dangerText,
                          ),
                          child: const Text('Düzelt / Geri Al'),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
