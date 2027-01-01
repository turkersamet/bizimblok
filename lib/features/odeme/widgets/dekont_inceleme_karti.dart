import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';

/// Hızlı ve güvenli dekont inceleme kartı (`docs/10-ideal-ui-architecture.md` §6.6).
/// Masaüstünde sol/sağ bölünmüş önizleme, mobilde üst/alt akışkan düzen + hazır ret çipleri.
class DekontIncelemeKarti extends StatefulWidget {
  const DekontIncelemeKarti({
    super.key,
    required this.gonderenAdi,
    required this.bolumEtiketi,
    required this.tutarKurus,
    required this.hedefCuzdanAdi,
    required this.onOnayla,
    required this.onReddet,
    this.acikBorcKurus,
    this.mukerrerUyarisi = false,
    this.onizleme,
    this.islemYapiliyor = false,
  });

  final String gonderenAdi;
  final String bolumEtiketi;
  final int tutarKurus;
  final String hedefCuzdanAdi;
  final int? acikBorcKurus;
  final bool mukerrerUyarisi;
  final Widget? onizleme;
  final bool islemYapiliyor;
  final VoidCallback onOnayla;
  final ValueChanged<String> onReddet;

  @override
  State<DekontIncelemeKarti> createState() => _DekontIncelemeKartiState();
}

class _DekontIncelemeKartiState extends State<DekontIncelemeKarti> {
  static const _hazirGerekceler = <String>[
    'Okunaksız',
    'Eksik tutar',
    'Yanlış hesap',
    'Mükerrer',
  ];

  String _seciliGerekce = '';

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final width = MediaQuery.sizeOf(context).width;
    final genisEkran = width >= AppBreakpoints.tabletMax;

    final bilgiBlok = Column(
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
              widget.bolumEtiketi,
              style: AppTypography.cardTitle(c.brandText),
            ),
            Text(
              formatKurusTL(widget.tutarKurus),
              style: AppTypography.money(c.brandText, size: 20),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Gönderen: ${widget.gonderenAdi}',
          style: AppTypography.body(c.brandText),
        ),
        Text(
          'Hedef Cüzdan: ${widget.hedefCuzdanAdi}',
          style: AppTypography.meta(c.secondaryText),
        ),
        if (widget.acikBorcKurus != null)
          Text(
            'Açık Borç: ${formatKurusTL(widget.acikBorcKurus!)}',
            style: AppTypography.meta(
              c.secondaryText,
            ).copyWith(fontFeatures: AppTypography.tabularFigures),
          ),
        if (widget.mukerrerUyarisi) ...[
          const SizedBox(height: AppSpacing.xs),
          const AppStatusChip(
            label: 'Mükerrer uyarısı',
            tone: AppStatusTone.danger,
            icon: Icons.warning_amber_rounded,
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Hazır ret gerekçeleri:',
          style: AppTypography.meta(c.secondaryText),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xxs,
          children: [
            for (final g in _hazirGerekceler)
              ChoiceChip(
                label: Text(g),
                selected: _seciliGerekce == g,
                onSelected: (selected) {
                  setState(() => _seciliGerekce = selected ? g : '');
                },
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            FilledButton.icon(
              onPressed: widget.islemYapiliyor ? null : widget.onOnayla,
              icon: widget.islemYapiliyor
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_circle_outline, size: 18),
              label: const Text('Onayla'),
            ),
            OutlinedButton.icon(
              onPressed: widget.islemYapiliyor || _seciliGerekce.isEmpty
                  ? null
                  : () => widget.onReddet(_seciliGerekce),
              icon: const Icon(Icons.cancel_outlined, size: 18),
              label: const Text('Gerekçeyle Reddet'),
            ),
          ],
        ),
      ],
    );

    final previewBox = Container(
      constraints: const BoxConstraints(minHeight: 160),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: c.secondaryText.withValues(alpha: 0.06),
        borderRadius: AppRadius.controlBorder,
        border: Border.all(color: c.border),
      ),
      child:
          widget.onizleme ??
          Text(
            'Dekont önizlemesi (15 dk imzalı bağlantı)',
            style: AppTypography.meta(c.secondaryText),
            textAlign: TextAlign.center,
          ),
    );

    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: genisEkran
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: previewBox),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: bilgiBlok),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  previewBox,
                  const SizedBox(height: AppSpacing.md),
                  bilgiBlok,
                ],
              ),
      ),
    );
  }
}
