import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';
import '../../../core/widgets/app_state_views.dart';

final mutabakatUyarilariProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'mutabakatUyarilariListele',
            itemParser: (j) => j,
          );
      return page.items;
    });

final cronLogProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((
  ref,
) async {
  final page = await ref
      .read(apiClientProvider)
      .callListRpc<Map<String, dynamic>>(
        'cronLogListele',
        itemParser: (j) => j,
      );
  return page.items;
});

/// `/sistem/mutabakat-uyarilari` & `/sistem/cron-log` — Faz 2.2 izleme ekranı.
class SistemIzlemePage extends ConsumerWidget {
  const SistemIzlemePage({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.appColors;
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mutabakat & Cron'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Mutabakat Uyarıları'),
              Tab(text: 'Cron Logları'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              ref
                  .watch(mutabakatUyarilariProvider)
                  .when(
                    loading: () => const AppLoadingSkeleton(itemCount: 3),
                    error: (err, _) => AppErrorState(
                      error: err,
                      onRetry: () => ref.invalidate(mutabakatUyarilariProvider),
                    ),
                    data: (list) {
                      if (list.isEmpty) {
                        return const AppEmptyState(
                          title: 'Açık mutabakat uyarısı yok.',
                          description:
                              'Tüm finansal değişmez kontrolleri temiz görünüyor.',
                          icon: Icons.verified_outlined,
                        );
                      }
                      return ListView.separated(
                        padding: EdgeInsets.all(pad),
                        itemCount: list.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (_, i) {
                          final item = list[i];
                          final fark =
                              (item['fark_kurus'] as num?)?.toInt() ?? 0;
                          return Card(
                            child: Padding(
                              padding: AppSpacing.cardPadding,
                              child: Wrap(
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.xs,
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    (item['kontrol_tipi'] as String?) ??
                                        'Kontrol',
                                    style: AppTypography.body(
                                      c.brandText,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  AppStatusChip(
                                    label: formatKurusTL(fark),
                                    tone: item['durum'] == 'cozuldu'
                                        ? AppStatusTone.success
                                        : AppStatusTone.danger,
                                  ),
                                  if (item['durum'] != 'cozuldu')
                                    OutlinedButton(
                                      onPressed: () async {
                                        try {
                                          await ref
                                              .read(apiClientProvider)
                                              .callRpc(
                                                'mutabakatCozulduIsaretle',
                                                body: <String, dynamic>{
                                                  'uyariId': item['id'],
                                                  'cozumNotu':
                                                      'Yönetici incelemesi ile kapatıldı',
                                                },
                                              );
                                          ref.invalidate(
                                            mutabakatUyarilariProvider,
                                          );
                                        } on ApiException catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(e.userMessage),
                                              ),
                                            );
                                          }
                                        }
                                      },
                                      child: const Text('Çözüldü İşaretle'),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
              ref
                  .watch(cronLogProvider)
                  .when(
                    loading: () => const AppLoadingSkeleton(itemCount: 3),
                    error: (err, _) => AppErrorState(
                      error: err,
                      onRetry: () => ref.invalidate(cronLogProvider),
                    ),
                    data: (list) {
                      if (list.isEmpty) {
                        return const AppEmptyState(
                          title: 'Henüz cron çalışma kaydı yok.',
                          description:
                              'Zamanlanmış bakım ve faiz görevlerinin sonuçları burada görünür.',
                          icon: Icons.schedule_outlined,
                        );
                      }
                      return ListView.separated(
                        padding: EdgeInsets.all(pad),
                        itemCount: list.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (_, i) {
                          final item = list[i];
                          final dt = DateTime.tryParse(
                            (item['baslangic_zamani'] as String?) ?? '',
                          );
                          return Card(
                            child: Padding(
                              padding: AppSpacing.cardPadding,
                              child: Wrap(
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.xs,
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        (item['gorev_adi'] as String?) ??
                                            'Görev',
                                        style: AppTypography.body(
                                          c.brandText,
                                          weight: FontWeight.w600,
                                        ),
                                      ),
                                      if (dt != null)
                                        Text(
                                          formatTarihSaatTR(dt),
                                          style: AppTypography.meta(
                                            c.secondaryText,
                                          ),
                                        ),
                                    ],
                                  ),
                                  AppStatusChip(
                                    label:
                                        '${item['durum']} (${item['islenen_adet'] ?? 0})',
                                    tone: item['durum'] == 'tamamlandi'
                                        ? AppStatusTone.success
                                        : AppStatusTone.warning,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
