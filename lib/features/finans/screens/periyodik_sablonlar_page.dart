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

final periyodikSablonlarProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'periyodikSablonlarListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/yapi/:yapiId/periyodik-sablonlar` — Faz 2.1 periyodik tahakkuk şablonları.
class PeriyodikSablonlarPage extends ConsumerWidget {
  const PeriyodikSablonlarPage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _donemUret(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> sablon,
  ) async {
    final now = DateTime.now();
    final donem = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'periyodikEkUret',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'sablonId': sablon['id'],
              'donemAnahtari': donem,
            },
          );
      ref.invalidate(periyodikSablonlarProvider(yapiId));
      if (context.mounted) {
        final msg = res['zatenUretildi'] == true
            ? '$donem dönemi zaten üretilmiş.'
            : '$donem için ${res['uretilenAdet'] ?? 0} adet tahakkuk üretildi.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _yeniSablon(BuildContext context, WidgetRef ref) async {
    final aciklamaCtrl = TextEditingController(text: 'Aylık Aidat');
    final tutarCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Periyodik Şablon'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: aciklamaCtrl,
                decoration: const InputDecoration(labelText: 'Açıklama'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: tutarCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Toplam Tutar (₺)',
                  hintText: '12.000,00',
                ),
              ),
            ],
          ),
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
    final aciklama = aciklamaCtrl.text.trim();
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    aciklamaCtrl.dispose();
    tutarCtrl.dispose();
    if (ok != true || aciklama.isEmpty || kurus <= 0) return;

    final now = DateTime.now();
    final donem = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'periyodikSablonKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tip': 'gelir',
              'kategori': 'Aidat',
              'kategoriKodu': 'aidat',
              'aciklamaSablonu': aciklama,
              'periyot': 'aylik',
              'baslangicDonemi': donem,
              'tetiklemeGunu': 1,
              'sabitToplamTutarKurus': kurus,
            },
          );
      ref.invalidate(periyodikSablonlarProvider(yapiId));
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
    final asyncList = ref.watch(periyodikSablonlarProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Periyodik Şablonlar')),
      body: SafeArea(
        child: asyncList.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(periyodikSablonlarProvider(yapiId)),
          ),
          data: (list) {
            if (list.isEmpty) {
              return AppEmptyState(
                title: 'Henüz periyodik şablon yok.',
                description:
                    'Aylık/dönemlik otomatik aidat ve gider şablonları burada yönetilir.',
                icon: Icons.autorenew_outlined,
                actionLabel: 'Şablon Ekle',
                onAction: () => _yeniSablon(context, ref),
              );
            }
            return ListView.separated(
              padding: EdgeInsets.all(pad),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (_, i) {
                final item = list[i];
                final tutar =
                    (item['sabit_toplam_tutar_kurus'] as num?)?.toInt() ?? 0;
                final aktif = item['aktif_mi'] == true;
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              (item['aciklama_sablonu'] as String?) ?? 'Şablon',
                              style: AppTypography.body(
                                c.brandText,
                                weight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${item['periyot']} · Başlangıç: ${item['baslangic_donemi']}',
                              style: AppTypography.meta(c.secondaryText),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: AppSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (tutar > 0)
                              Text(
                                formatKurusTL(tutar),
                                style: AppTypography.money(c.brandText),
                              ),
                            AppStatusChip(
                              label: aktif ? 'Aktif' : 'Pasif',
                              tone: aktif
                                  ? AppStatusTone.success
                                  : AppStatusTone.neutral,
                            ),
                            if (aktif)
                              OutlinedButton(
                                onPressed: () => _donemUret(context, ref, item),
                                child: const Text('Bu Ayı Üret'),
                              ),
                          ],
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _yeniSablon(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Şablon Ekle'),
      ),
    );
  }
}
