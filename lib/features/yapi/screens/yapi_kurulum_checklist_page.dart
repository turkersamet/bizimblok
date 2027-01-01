import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_badges.dart';
import '../../../core/widgets/app_state_views.dart';

final proaktifRehberProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, yapiId) async {
      return ref
          .read(apiClientProvider)
          .callRpc(
            'proaktifRehberGetir',
            body: <String, dynamic>{'yapiId': yapiId},
          );
    });

/// `/yapi/:yapiId/kurulum` — Canlı kurulum & proaktif eksik tamamlama rehberi.
class YapiKurulumChecklistPage extends ConsumerWidget {
  const YapiKurulumChecklistPage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _setDurum(
    BuildContext context,
    WidgetRef ref,
    String kod,
    String durum,
  ) async {
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'proaktifRehberIsaretle',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'maddeKodu': kod,
              'durum': durum,
            },
          );
      ref.invalidate(proaktifRehberProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.appColors;
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);
    final asyncRehber = ref.watch(proaktifRehberProvider(yapiId));

    return Scaffold(
      appBar: AppBar(title: const Text('Kurulum & Proaktif Rehber')),
      body: SafeArea(
        child: asyncRehber.when(
          loading: () => const AppLoadingSkeleton(itemCount: 4),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(proaktifRehberProvider(yapiId)),
          ),
          data: (data) {
            final yuzde = (data['yuzde'] as num?)?.toInt() ?? 0;
            final tamamlanan = (data['tamamlanan'] as num?)?.toInt() ?? 0;
            final toplam = (data['toplam'] as num?)?.toInt() ?? 0;
            final items = ((data['items'] as List?) ?? const <dynamic>[])
                .cast<Map<String, dynamic>>();

            return SingleChildScrollView(
              padding: EdgeInsets.all(pad),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        child: Padding(
                          padding: AppSpacing.cardPadding,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.xs,
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Kurulum & Rutin Takibi ($tamamlanan/$toplam)',
                                    style: AppTypography.cardTitle(c.brandText),
                                  ),
                                  AppStatusChip(
                                    label: '%$yuzde Tamam',
                                    tone: yuzde >= 100
                                        ? AppStatusTone.success
                                        : yuzde >= 60
                                        ? AppStatusTone.warning
                                        : AppStatusTone.neutral,
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              LinearProgressIndicator(
                                value: (yuzde.clamp(0, 100)) / 100.0,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Yapınız, varsayılan cüzdanlarınız (teknik genel + '
                                'kasa/banka), 1 yıllık İşletme Projesi iskeleti ve '
                                'otomatik periyodik aidat şablonu hazırdır.',
                                style: AppTypography.meta(c.secondaryText),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (yuzde >= 100)
                        Card(
                          child: Padding(
                            padding: AppSpacing.cardPadding,
                            child: Row(
                              children: [
                                Icon(Icons.check_circle, color: c.success),
                                const SizedBox(width: AppSpacing.sm),
                                const Expanded(
                                  child: Text('Her şey güncel! Harika iş.'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      for (final item in items) ...[
                        _RehberSatiri(
                          item: item,
                          onOpen: () {
                            final rota = item['rota'] as String?;
                            if (rota != null && rota.isNotEmpty) {
                              context.push(rota);
                            }
                          },
                          onErtele: () => _setDurum(
                            context,
                            ref,
                            '${item['kod'] ?? ''}',
                            'ertelendi',
                          ),
                          onGecerliDegil: () => _setDurum(
                            context,
                            ref,
                            '${item['kod'] ?? ''}',
                            'gecerliDegil',
                          ),
                          onAktifEt: () => _setDurum(
                            context,
                            ref,
                            '${item['kod'] ?? ''}',
                            'aktif',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: [
                          FilledButton.icon(
                            onPressed: () => context.go('/yapi/$yapiId'),
                            icon: const Icon(Icons.apartment_outlined),
                            label: const Text('Yapı Özetine Git'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.go('/yapilar'),
                            icon: const Icon(Icons.list_outlined),
                            label: const Text('Yapılarım'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RehberSatiri extends StatelessWidget {
  const _RehberSatiri({
    required this.item,
    required this.onOpen,
    required this.onErtele,
    required this.onGecerliDegil,
    required this.onAktifEt,
  });

  final Map<String, dynamic> item;
  final VoidCallback onOpen;
  final VoidCallback onErtele;
  final VoidCallback onGecerliDegil;
  final VoidCallback onAktifEt;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final tamamMi = item['tamamMi'] == true;
    final durum = '${item['durum'] ?? 'aktif'}';
    final oncelik = '${item['oncelik'] ?? 'Operasyon'}';
    final gecerliDegil = durum == 'gecerliDegil';
    final ertelendi = durum == 'ertelendi';

    final tone = oncelik == 'Yasal Risk'
        ? AppStatusTone.danger
        : oncelik == 'Finans'
        ? AppStatusTone.warning
        : AppStatusTone.neutral;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  tamamMi
                      ? Icons.check_circle
                      : gecerliDegil
                      ? Icons.remove_circle_outline
                      : ertelendi
                      ? Icons.schedule_outlined
                      : Icons.radio_button_unchecked,
                  color: tamamMi
                      ? c.success
                      : gecerliDegil
                      ? c.secondaryText
                      : oncelik == 'Yasal Risk'
                      ? c.danger
                      : c.warning,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${item['baslik'] ?? ''}',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          decoration: gecerliDegil
                              ? TextDecoration.lineThrough
                              : null,
                          color: gecerliDegil ? c.secondaryText : c.brandText,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Wrap(
                        spacing: AppSpacing.xxs,
                        runSpacing: AppSpacing.xxs,
                        children: [
                          AppStatusChip(label: oncelik, tone: tone),
                          if (ertelendi)
                            const AppStatusChip(
                              label: 'Ertelendi',
                              tone: AppStatusTone.neutral,
                            ),
                          if (gecerliDegil)
                            const AppStatusChip(
                              label: 'Geçerli Değil',
                              tone: AppStatusTone.neutral,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (!tamamMi) ...[
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xxs,
                alignment: WrapAlignment.end,
                children: [
                  if (gecerliDegil || ertelendi)
                    TextButton(
                      onPressed: onAktifEt,
                      child: const Text('Tekrar Göster'),
                    )
                  else ...[
                    TextButton(
                      onPressed: onErtele,
                      child: const Text('Ertele'),
                    ),
                    TextButton(
                      onPressed: onGecerliDegil,
                      child: const Text('Geçerli Değil'),
                    ),
                    FilledButton.tonal(
                      onPressed: onOpen,
                      child: const Text('Tamamla →'),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
