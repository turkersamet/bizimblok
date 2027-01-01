import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import '../theme/app_typography.dart';
import 'app_badges.dart';

/// Kronolojik mini zaman çizelgesi öğesi (`docs/10-ideal-ui-architecture.md` §6.5).
class OtomatikSurecOgesi {
  const OtomatikSurecOgesi({
    required this.baslik,
    required this.kalanGun,
    required this.tur,
    this.altNot,
    this.degiskenTutarliMi = false,
    this.onTap,
  });

  final String baslik;
  final int kalanGun;
  final String tur; // 'aidat' | 'gider' | 'sozlesme' | 'gorev'
  final String? altNot;
  final bool degiskenTutarliMi;
  final VoidCallback? onTap;
}

/// Bugün → 7 → 15 → 30 → 60 gün kronolojik yaklaşan süreç kartı.
class OtomatikSurecTakvimKarti extends StatelessWidget {
  const OtomatikSurecTakvimKarti({
    super.key,
    required this.ogeler,
    this.baslik = 'Yaklaşan Otomatik Süreçler',
  });

  final List<OtomatikSurecOgesi> ogeler;
  final String baslik;

  AppStatusTone _toneFor(int gun) {
    if (gun <= 0) return AppStatusTone.danger;
    if (gun <= 7) return AppStatusTone.caution;
    if (gun <= 30) return AppStatusTone.warning;
    return AppStatusTone.neutral;
  }

  IconData _iconFor(String tur) => switch (tur) {
    'aidat' => Icons.autorenew,
    'gider' => Icons.receipt_long_outlined,
    'sozlesme' => Icons.description_outlined,
    'gorev' => Icons.event_available_outlined,
    _ => Icons.schedule,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final sirali = [...ogeler]
      ..sort((a, b) => a.kalanGun.compareTo(b.kalanGun));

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
                Text(baslik, style: AppTypography.cardTitle(c.brandText)),
                if (sirali.isNotEmpty)
                  AppStatusChip(
                    label: '${sirali.length} yaklaşan',
                    tone: AppStatusTone.info,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (sirali.isEmpty)
              Text(
                'Önümüzdeki 60 gün içinde kritik otomatik süreç veya süre bitişi bulunmuyor.',
                style: AppTypography.body(c.secondaryText),
              )
            else
              for (var i = 0; i < sirali.length; i++) ...[
                if (i > 0) const Divider(height: AppSpacing.sm),
                InkWell(
                  borderRadius: AppRadius.controlBorder,
                  onTap: sirali[i].onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          _iconFor(sirali[i].tur),
                          size: 18,
                          color: c.secondaryText,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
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
                                    sirali[i].baslik,
                                    style: AppTypography.body(
                                      c.brandText,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  if (sirali[i].degiskenTutarliMi)
                                    const AppStatusChip(
                                      label: 'Gerçek tutarı gir',
                                      tone: AppStatusTone.caution,
                                    ),
                                ],
                              ),
                              if (sirali[i].altNot != null &&
                                  sirali[i].altNot!.isNotEmpty)
                                Text(
                                  sirali[i].altNot!,
                                  style: AppTypography.meta(c.secondaryText),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        AppStatusChip(
                          label: sirali[i].kalanGun <= 0
                              ? 'Bugün'
                              : '${sirali[i].kalanGun} gün',
                          tone: _toneFor(sirali[i].kalanGun),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
          ],
        ),
      ),
    );
  }
}
