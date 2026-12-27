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

final devirTeslimProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'devirTeslimListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/yapi/:yapiId/devir-teslim` — Faz 3.3 Devir-Teslim Tutanakları ekranı.
class DevirTeslimPage extends ConsumerWidget {
  const DevirTeslimPage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _olustur(BuildContext context, WidgetRef ref) async {
    final notCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Devir-Teslim Tutanağı Oluştur'),
        content: TextField(
          controller: notCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Not (Opsiyonel)',
            hintText: 'Kasa/banka bakiyesi anlık snapshot olarak alınır.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
    final not = notCtrl.text.trim();
    notCtrl.dispose();
    if (ok != true) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'devirTeslimOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              if (not.isNotEmpty) 'notMetni': not,
            },
          );
      ref.invalidate(devirTeslimProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _karar(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> tutanak,
    bool onayla,
  ) async {
    String? neden;
    if (!onayla) {
      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('İtiraz Et'),
          content: TextField(
            controller: ctrl,
            decoration: const InputDecoration(
              labelText: 'İtiraz Nedeni (Zorunlu)',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Gönder'),
            ),
          ],
        ),
      );
      neden = ctrl.text.trim();
      ctrl.dispose();
      if (ok != true || neden.isEmpty) return;
    }

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            onayla ? 'devirTeslimOnayla' : 'devirTeslimItirazEt',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tutanakId': tutanak['id'],
              'itirazNedeni': ?neden,
            },
          );
      ref.invalidate(devirTeslimProvider(yapiId));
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
    final asyncList = ref.watch(devirTeslimProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Devir-Teslim Tutanakları')),
      body: SafeArea(
        child: asyncList.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(devirTeslimProvider(yapiId)),
          ),
          data: (list) {
            if (list.isEmpty) {
              return AppEmptyState(
                title: 'Henüz devir-teslim tutanağı yok.',
                description:
                    'Yönetici değişiminde kasa/banka snapshot tutanağı buradan oluşturulur.',
                icon: Icons.assignment_turned_in_outlined,
                actionLabel: 'Tutanak Oluştur',
                onAction: () => _olustur(context, ref),
              );
            }
            return ListView.separated(
              padding: EdgeInsets.all(pad),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (_, i) {
                final t = list[i];
                final durum = (t['durum'] as String?) ?? 'onayBekliyor';
                final ozet =
                    (t['cuzdan_bakiyeleri_ozet_kurus'] as List?) ?? const [];
                final dt = DateTime.tryParse(
                  (t['olusturulma_tarihi'] as String?) ?? '',
                );
                return Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xxs,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              dt != null ? formatTarihSaatTR(dt) : 'Tutanak',
                              style: AppTypography.body(
                                c.brandText,
                                weight: FontWeight.w600,
                              ),
                            ),
                            AppStatusChip(
                              label: durum,
                              tone: durum == 'tamamlandi'
                                  ? AppStatusTone.success
                                  : (durum == 'itirazli'
                                        ? AppStatusTone.danger
                                        : AppStatusTone.warning),
                            ),
                          ],
                        ),
                        if (ozet.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xs),
                          for (final w
                              in ozet.whereType<Map<String, dynamic>>())
                            Text(
                              '${w['gorunenAd']}: ${formatKurusTL((w['bakiyeKurus'] as num?)?.toInt() ?? 0)}',
                              style: AppTypography.meta(c.secondaryText),
                            ),
                        ],
                        if ((t['itiraz_nedeni'] as String?)?.isNotEmpty ==
                            true) ...[
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            'İtiraz: ${t['itiraz_nedeni']}',
                            style: AppTypography.meta(c.dangerText),
                          ),
                        ],
                        if (durum == 'onayBekliyor') ...[
                          const SizedBox(height: AppSpacing.xs),
                          Wrap(
                            spacing: AppSpacing.xs,
                            alignment: WrapAlignment.end,
                            children: [
                              TextButton(
                                onPressed: () => _karar(context, ref, t, false),
                                child: const Text('İtiraz Et'),
                              ),
                              FilledButton(
                                onPressed: () => _karar(context, ref, t, true),
                                child: const Text('Onayla'),
                              ),
                            ],
                          ),
                        ],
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
        onPressed: () => _olustur(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Tutanak Oluştur'),
      ),
    );
  }
}
