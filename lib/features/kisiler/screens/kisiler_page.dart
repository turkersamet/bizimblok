import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_state_views.dart';
import '../../../core/widgets/global_top_bar_actions.dart';
import '../../yapi/models/yapi_models.dart';
import '../widgets/kisi_karti.dart';

/// `yapiId` null veya boş ise kullanıcının yönettiği TÜM yapıların kişilerini döner.
final kisilerOzetProvider = FutureProvider.autoDispose
    .family<List<KisiOzet>, String>((ref, yapiId) async {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'kisiOzetGetir',
            body: <String, dynamic>{if (yapiId.isNotEmpty) 'yapiId': yapiId},
          );
      final raw = res['items'];
      if (raw is! List) return const <KisiOzet>[];
      return raw
          .whereType<Map<String, dynamic>>()
          .map((j) {
            return KisiOzet(
              id: (j['id'] as String?) ?? '',
              adi: (j['adi'] as String?) ?? '',
              tipi: (j['tipi'] as String?) ?? 'gercek',
              birincilIletisim: j['birincilIletisim'] as String?,
              maskeliMi: j['maskeliMi'] == true,
            );
          })
          .toList(growable: false);
    });

/// `/kisiler` — Canlı Supabase PostgreSQL kişi listesi (`kisiOzetGetir`).
class KisilerPage extends ConsumerWidget {
  const KisilerPage({super.key, this.yapiId});

  final String? yapiId;

  Future<void> _kisiEkle(
    BuildContext context,
    WidgetRef ref,
    String targetKey,
  ) async {
    final adiCtrl = TextEditingController();
    final telCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Kişi Ekle'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: adiCtrl,
                decoration: const InputDecoration(labelText: 'Ad Soyad'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: telCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Telefon (Opsiyonel)',
                  prefixText: '+90 ',
                  hintText: '505 555 44 55',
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
            child: const Text('Ekle'),
          ),
        ],
      ),
    );
    final adi = adiCtrl.text.trim();
    final rawTel = telCtrl.text.trim();
    adiCtrl.dispose();
    telCtrl.dispose();
    if (ok != true || adi.length < 2) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'kisiOlustur',
            body: <String, dynamic>{
              if (targetKey.isNotEmpty) 'yapiId': targetKey,
              'adi': adi,
              'tipi': 'gercek',
              if (rawTel.isNotEmpty)
                'birincilIletisim': normalizeTelefonE164('+90$rawTel'),
            },
          );
      ref.invalidate(kisilerOzetProvider(targetKey));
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
    final targetKey = (yapiId ?? '').trim();
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);
    final asyncKisiler = ref.watch(kisilerOzetProvider(targetKey));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kişiler'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(kisilerOzetProvider(targetKey)),
          ),
          GlobalTopBarActions(
            activeYapiId: targetKey.isEmpty ? null : targetKey,
          ),
          GlobalTopBarActions(activeYapiId: targetKey.isEmpty ? null : targetKey),
        ],
      ),
      body: SafeArea(
        child: asyncKisiler.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(kisilerOzetProvider(targetKey)),
          ),
          data: (kisiler) {
            if (kisiler.isEmpty) {
              return const AppEmptyState(
                title: 'Kayıtlı kişi yok.',
                description:
                    'Malik, kiracı, tedarikçi ve görevlileriniz burada listelenecektir.',
                icon: Icons.people_outline,
              );
            }
            return ListView.separated(
              padding: EdgeInsets.all(pad),
              itemCount: kisiler.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) => KisiKarti(
                kisi: kisiler[i],
                onTap: () => context.push(
                  targetKey.isNotEmpty
                      ? '/kisi/${kisiler[i].id}?yapiId=$targetKey'
                      : '/kisi/${kisiler[i].id}',
                ),
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _kisiEkle(context, ref, targetKey),
        icon: const Icon(Icons.person_add_outlined),
        label: const Text('Kişi Ekle'),
      ),
    );
  }
}
