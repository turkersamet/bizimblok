import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import '../theme/app_typography.dart';

/// Rol bazlı sakin açıklama ve izolasyon bantları (`docs/10-ideal-ui-architecture.md` §2.2 & §5.3).
class RolBilgiBandi extends StatelessWidget {
  const RolBilgiBandi({
    super.key,
    required this.metin,
    this.icon = Icons.info_outline,
    this.onAksiyon,
    this.aksiyonEtiketi,
    this.uyariMi = false,
  });

  final String metin;
  final IconData icon;
  final VoidCallback? onAksiyon;
  final String? aksiyonEtiketi;
  final bool uyariMi;

  factory RolBilgiBandi.hariciBlok({Key? key}) => RolBilgiBandi(
    key: key,
    icon: Icons.shield_outlined,
    metin:
        'Bu blok üst site yönetiminden izoledir. Site ile yalnızca ortak gider carisi paylaşılır.',
  );

  factory RolBilgiBandi.eskiYonetici({
    Key? key,
    required String donemMetni,
  }) => RolBilgiBandi(
    key: key,
    icon: Icons.history_edu_outlined,
    metin:
        'Salt-okunur görev dönemi arşivi ($donemMetni). Canlı kasa bakiyesi gösterilmez.',
  );

  factory RolBilgiBandi.denetci({
    Key? key,
    bool coolingOff = false,
    VoidCallback? onSerhEkle,
  }) => RolBilgiBandi(
    key: key,
    icon: Icons.fact_check_outlined,
    uyariMi: coolingOff,
    metin: coolingOff
        ? 'KMK m. 41 denetim görünümü. Dikkat: yeni dönem bekleme (cooling-off) uyarısı aktif.'
        : 'KMK m. 41 / KVKK uyumlu bağımsız denetçi görünümü. Şüpheli işlemlere şerh ekleyebilirsiniz.',
    onAksiyon: onSerhEkle,
    aksiyonEtiketi: onSerhEkle != null ? '+ Denetim Şerhi Ekle' : null,
  );

  factory RolBilgiBandi.breakGlass({
    Key? key,
    required String kalanSure,
    required VoidCallback onSonlandir,
  }) => RolBilgiBandi(
    key: key,
    icon: Icons.warning_amber_rounded,
    uyariMi: true,
    metin: 'Aktif Break-Glass oturumu — kalan süre: $kalanSure',
    onAksiyon: onSonlandir,
    aksiyonEtiketi: 'Sonlandır',
  );

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final bg = uyariMi
        ? c.warningContainer
        : Theme.of(context).colorScheme.primary.withValues(alpha: 0.08);
    final fg = uyariMi ? c.warningText : c.brandText;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.controlBorder,
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  metin,
                  style: AppTypography.meta(
                    fg,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          if (onAksiyon != null && aksiyonEtiketi != null)
            TextButton(
              onPressed: onAksiyon,
              style: TextButton.styleFrom(foregroundColor: fg),
              child: Text(aksiyonEtiketi!),
            ),
        ],
      ),
    );
  }
}
