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

final organizasyonlarProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'organizasyonlarListele',
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/sistem/organizasyonlar` ve `/org/:orgId/panel` — Çoklu Firma SaaS paneli.
class OrganizasyonPanelPage extends ConsumerWidget {
  const OrganizasyonPanelPage({super.key, this.orgId});

  final String? orgId;

  Future<void> _smsKontorYukle(
    BuildContext context,
    WidgetRef ref,
    String organizasyonId,
    String orgAdi,
  ) async {
    final adetCtrl = TextEditingController(text: '100');
    final aciklamaCtrl = TextEditingController(
      text: 'Simülasyon / test SMS kontör yüklemesi',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('SMS Kontör Yükle (Simülasyon) — $orgAdi'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Gerçek SMS sağlayıcısı bağlı değildir. Kontör yalnızca test '
                'bakiyesi olarak kaydedilir.',
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: adetCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Kontör Adedi'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: aciklamaCtrl,
                decoration: const InputDecoration(labelText: 'Açıklama'),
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
            child: const Text('Yükle (Simülasyon)'),
          ),
        ],
      ),
    );
    final adet = int.tryParse(adetCtrl.text.trim()) ?? 0;
    final aciklama = aciklamaCtrl.text.trim();
    adetCtrl.dispose();
    aciklamaCtrl.dispose();
    if (ok != true || adet <= 0) return;

    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'smsKontorYukle',
            body: <String, dynamic>{
              'organizasyonId': organizasyonId,
              'adet': adet,
              'aciklama': aciklama,
            },
          );
      if (context.mounted) {
        final kalan = res['kalanKontor'] ?? adet;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Simülasyon kontör yüklendi. Güncel bakiye: $kalan SMS.',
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
  }

  Future<void> _yeniOrg(BuildContext context, WidgetRef ref) async {
    final adCtrl = TextEditingController();
    final vdCtrl = TextEditingController();
    final vknCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Organizasyon / Firma'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: adCtrl,
                decoration: const InputDecoration(labelText: 'Firma Adı'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: vdCtrl,
                decoration: const InputDecoration(labelText: 'Vergi Dairesi'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: vknCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Vergi Numarası (10 hane)',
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
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
    final ad = adCtrl.text.trim();
    final vd = vdCtrl.text.trim();
    final vkn = vknCtrl.text.trim();
    adCtrl.dispose();
    vdCtrl.dispose();
    vknCtrl.dispose();
    if (ok != true || ad.isEmpty || vd.isEmpty || vkn.isEmpty) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'organizasyonOlustur',
            body: <String, dynamic>{
              'ad': ad,
              'vergiDairesi': vd,
              'vergiNumarasi': vkn,
            },
          );
      ref.invalidate(organizasyonlarProvider);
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
    final asyncList = ref.watch(organizasyonlarProvider);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Organizasyonlar (SaaS)')),
      body: SafeArea(
        child: asyncList.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(organizasyonlarProvider),
          ),
          data: (list) {
            final filtered = orgId == null
                ? list
                : list.where((o) => o['id'] == orgId).toList();
            if (filtered.isEmpty) {
              return AppEmptyState(
                title: 'Kayıtlı organizasyon yok.',
                description:
                    'Çoklu apartman/site yönetim firmaları ve abonelikler burada yönetilir.',
                icon: Icons.business_outlined,
                actionLabel: 'Firma Oluştur',
                onAction: () => _yeniOrg(context, ref),
              );
            }
            return ListView.separated(
              padding: EdgeInsets.all(pad),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (_, i) {
                final o = filtered[i];
                final bitis = DateTime.tryParse(
                  (o['abonelik_bitis_tarihi'] as String?) ?? '',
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
                              (o['ad'] as String?) ?? 'Firma',
                              style: AppTypography.body(
                                c.brandText,
                                weight: FontWeight.w600,
                              ),
                            ),
                            AppStatusChip(
                              label: (o['paket_kodu'] as String?) ?? 'standart',
                              tone: AppStatusTone.success,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          'VKN: ${o['vergi_numarasi']} · Limit: ${o['max_yapi_sayisi']} yapı / ${o['max_bolum_sayisi']} bölüm',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                        if (bitis != null)
                          Text(
                            'Abonelik Bitiş: ${formatTarihTR(bitis)}',
                            style: AppTypography.meta(c.secondaryText),
                          ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          alignment: WrapAlignment.end,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _smsKontorYukle(
                                context,
                                ref,
                                (o['id'] as String?) ?? '',
                                (o['ad'] as String?) ?? 'Firma',
                              ),
                              icon: const Icon(Icons.sms_outlined, size: 18),
                              label: const Text('SMS Kontör (Simülasyon)'),
                            ),
                            OutlinedButton(
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(apiClientProvider)
                                      .callRpc(
                                        'abonelikYenilemeTalepEt',
                                        body: <String, dynamic>{
                                          'organizasyonId': o['id'],
                                          'aciklama':
                                              'Organizasyon panelinden yenileme talebi',
                                        },
                                      );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Abonelik yenileme talebi iletildi.',
                                        ),
                                      ),
                                    );
                                  }
                                } on ApiException catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(e.userMessage)),
                                    );
                                  }
                                }
                              },
                              child: const Text('Yenileme Talep Et'),
                            ),
                            OutlinedButton(
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(apiClientProvider)
                                      .callRpc(
                                        'abonelikUzat',
                                        body: <String, dynamic>{
                                          'organizasyonId': o['id'],
                                          'gunSayisi': 365,
                                        },
                                      );
                                  ref.invalidate(organizasyonlarProvider);
                                } on ApiException catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(e.userMessage)),
                                    );
                                  }
                                }
                              },
                              child: const Text('+1 Yıl Uzat'),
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
        onPressed: () => _yeniOrg(context, ref),
        icon: const Icon(Icons.add_business_outlined),
        label: const Text('Firma Ekle'),
      ),
    );
  }
}
