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

final denetciOzetProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, yapiId) async {
      return ref
          .read(apiClientProvider)
          .callRpc(
            'denetciOzetGetir',
            body: <String, dynamic>{'yapiId': yapiId},
          );
    });

final denetimSerhleriProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'denetimSerhleriListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

final tedarikciIsleriProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'tedarikciIsleriListele',
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/yapi/:yapiId/ozet-rapor` — Bağımsız Denetçi / Blok Temsilcisi maskeli özet
/// ve şerh ekranı (`KMK m. 41 & KVKK`).
class OzetRaporPage extends ConsumerWidget {
  const OzetRaporPage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _serhEkle(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Denetim Şerhi Ekle'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Şerh / Not Metni'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    final not = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || not.length < 3) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'denetimSerhiEkle',
            body: <String, dynamic>{'yapiId': yapiId, 'notMetni': not},
          );
      ref.invalidate(denetimSerhleriProvider(yapiId));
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
    final ozetAsync = ref.watch(denetciOzetProvider(yapiId));
    final serhlerAsync = ref.watch(denetimSerhleriProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Özet Rapor & Şerhler'),
        actions: [
          IconButton(
            tooltip: 'Maskeli Hareketler',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () async {
              try {
                final res = await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'denetciHareketGetir',
                      body: <String, dynamic>{'yapiId': yapiId},
                    );
                final raw = res['items'];
                final count = raw is List ? raw.length : 0;
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '$count adet maskeli finans hareketi yüklendi.',
                      ),
                    ),
                  );
                }
              } on ApiException catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(e.userMessage)));
                }
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: ozetAsync.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(denetciOzetProvider(yapiId)),
          ),
          data: (ozet) {
            final cuzdanlar = (ozet['cuzdanOzetleri'] as List?) ?? const [];
            return ListView(
              padding: EdgeInsets.all(pad),
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: c.cardSurface,
                    border: Border.all(color: c.border),
                    borderRadius: AppRadius.controlBorder,
                  ),
                  child: Text(
                    'KMK m. 41 & KVKK gereği bireysel daire borçları ve kişisel '
                    'veriler gizlenerek yalnızca yapısal toplamlar gösterilir.',
                    style: TextStyle(color: c.secondaryText),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Kasadaki Gerçek Para',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                        Text(
                          formatKurusTL(
                            (ozet['kasaBankaToplamKurus'] as num?)?.toInt() ??
                                0,
                          ),
                          style: AppTypography.kpi(c.brandText),
                        ),
                        const Divider(),
                        for (final w
                            in cuzdanlar.whereType<Map<String, dynamic>>())
                          Text(
                            '${w['gorunenAd']}: ${formatKurusTL((w['bakiyeKurus'] as num?)?.toInt() ?? 0)}',
                            style: AppTypography.body(c.secondaryText),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Denetim Şerhleri',
                  style: AppTypography.cardTitle(c.brandText),
                ),
                const SizedBox(height: AppSpacing.xs),
                serhlerAsync.maybeWhen(
                  data: (list) => list.isEmpty
                      ? const AppEmptyState(
                          title: 'Henüz denetim şerhi yok.',
                          description:
                              'Denetçi notları ve tespitleri burada listelenir.',
                          icon: Icons.fact_check_outlined,
                        )
                      : Column(
                          children: [
                            for (final s in list) ...[
                              Card(
                                child: Padding(
                                  padding: AppSpacing.cardPadding,
                                  child: Text(
                                    (s['not_metni'] as String?) ?? '',
                                    style: AppTypography.body(c.brandText),
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                            ],
                          ],
                        ),
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _serhEkle(context, ref),
        icon: const Icon(Icons.note_add_outlined),
        label: const Text('Şerh Ekle'),
      ),
    );
  }
}

/// `/tedarikci` — Tedarikçiye atanan işler portalı.
class TedarikciPortalPage extends ConsumerWidget {
  const TedarikciPortalPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.appColors;
    final asyncList = ref.watch(tedarikciIsleriProvider);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Tedarikçi Portalı')),
      body: SafeArea(
        child: asyncList.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(tedarikciIsleriProvider),
          ),
          data: (list) {
            if (list.isEmpty) {
              return const AppEmptyState(
                title: 'Size atanmış iş bulunmuyor.',
                description:
                    'Yönetici tarafından atanan bakım ve arıza talepleri burada görünür.',
                icon: Icons.build_outlined,
              );
            }
            return ListView.separated(
              padding: EdgeInsets.all(pad),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (_, i) {
                final item = list[i];
                return Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xxs,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          (item['baslik'] as String?) ?? 'İş',
                          style: AppTypography.body(
                            c.brandText,
                            weight: FontWeight.w600,
                          ),
                        ),
                        AppStatusChip(
                          label: (item['durum'] as String?) ?? 'acik',
                          tone: AppStatusTone.info,
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
