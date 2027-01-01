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

final guvenlikKayitlariProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'guvenlikKayitlariListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

final anketlerProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'anketlerListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/yapi/:yapiId/guvenlik` — Ziyaretçi girişi ve tek dokunuş "Çıkış Yap".
class GuvenlikPage extends ConsumerWidget {
  const GuvenlikPage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _yeniGiris(BuildContext context, WidgetRef ref) async {
    final adCtrl = TextEditingController();
    final plakaCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ziyaretçi Girişi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: adCtrl,
              decoration: const InputDecoration(labelText: 'Ziyaretçi Adı'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: plakaCtrl,
              decoration: const InputDecoration(
                labelText: 'Plaka (Opsiyonel)',
                hintText: '34 ABC 123',
              ),
            ),
          ],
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
    final ad = adCtrl.text.trim();
    final plaka = plakaCtrl.text.trim();
    adCtrl.dispose();
    plakaCtrl.dispose();
    if (ok != true || ad.isEmpty) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'guvenlikKaydiOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'ziyaretciAdi': ad,
              if (plaka.isNotEmpty) 'plaka': plaka,
            },
          );
      ref.invalidate(guvenlikKayitlariProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _plakaSorgula(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Plaka Sorgula'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: ctrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Plaka',
                hintText: '34ABC123',
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'KVKK: Her sorgu denetim izinde kayıt altındadır.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sorgula'),
          ),
        ],
      ),
    );
    final plaka = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || plaka.isEmpty) return;

    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'plakaSorgula',
            body: <String, dynamic>{'yapiId': yapiId, 'plaka': plaka},
          );
      final items = (res['items'] as List?) ?? const [];
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${items.length} eşleşen kayıt bulundu.')),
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

  Future<void> _openPersonelArac(
    BuildContext context,
    WidgetRef ref,
    String tip,
  ) async {
    final c1 = TextEditingController();
    final c2 = TextEditingController();
    final c3 = TextEditingController();
    final (title, l1, l2, l3) = switch (tip) {
      'vardiya' => (
        'Vardiya Devir Tutanağı',
        'Devreden Adı',
        'Devralan Adı',
        'Açık Olaylar / Emanet Notu',
      ),
      'kargo' => (
        'Kargo / Emanet Kaydı',
        'Hedef Daire',
        'Açıklama',
        'Tür (kargo/emanet/kayipEsya)',
      ),
      'teknik' => (
        'Teknik Ölçüm Kaydı',
        'Alan (Kazan/Havuz/Trafo)',
        'Ölçüm Tipi (Basınç/pH/Sıcaklık)',
        'Değer',
      ),
      _ => ('Temizlik Stok Bildirimi', 'Malzeme Adı', 'Miktar Notu', ''),
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: c1,
              decoration: InputDecoration(labelText: l1),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: c2,
              decoration: InputDecoration(labelText: l2),
            ),
            if (l3.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: c3,
                decoration: InputDecoration(labelText: l3),
              ),
            ],
          ],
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
    final v1 = c1.text.trim();
    final v2 = c2.text.trim();
    final v3 = c3.text.trim();
    c1.dispose();
    c2.dispose();
    c3.dispose();
    if (ok != true || v1.isEmpty) return;
    try {
      final (rpc, body) = switch (tip) {
        'onayli_misafir' => (
          'guvenlikOnayliMisafirKaydet',
          <String, dynamic>{
            'yapiId': yapiId,
            'daire': v1,
            'misafirAdi': v2.isEmpty ? 'Misafir' : v2,
            'plaka': v3.isEmpty ? null : v3,
          },
        ),
        'vardiya' => (
          'personelVardiyaDevirKaydet',
          <String, dynamic>{
            'yapiId': yapiId,
            'devredenAdi': v1,
            'devralanAdi': v2.isEmpty ? null : v2,
            'acikOlaylar': v3.isEmpty ? null : v3,
          },
        ),
        'kargo' => (
          'kargoEmanetKaydet',
          <String, dynamic>{
            'yapiId': yapiId,
            'hedefDaire': v1,
            'aciklama': v2.isEmpty ? 'Kargo teslim' : v2,
            'tur': v3 == 'emanet' || v3 == 'kayipEsya' ? v3 : 'kargo',
          },
        ),
        'teknik' => (
          'teknikOlcumKaydet',
          <String, dynamic>{
            'yapiId': yapiId,
            'alan': v1,
            'olcumTipi': v2.isEmpty ? 'Kontrol' : v2,
            'deger': v3.isEmpty ? 'Normal' : v3,
          },
        ),
        _ => (
          'temizlikStokBildir',
          <String, dynamic>{
            'yapiId': yapiId,
            'malzemeAdi': v1,
            'miktarNotu': v2.isEmpty ? null : v2,
          },
        ),
      };
      await ref.read(apiClientProvider).callRpc(rpc, body: body);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Kayıt oluşturuldu.')));
      }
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
    final asyncList = ref.watch(guvenlikKayitlariProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Güvenlik & Ziyaretçi'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Personel & Güvenlik Araçları',
            onSelected: (v) => _openPersonelArac(context, ref, v),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'onayli_misafir',
                child: Text('Önceden Onaylı Misafir'),
              ),
              PopupMenuItem(
                value: 'vardiya',
                child: Text('Vardiya Devir Tutanağı'),
              ),
              PopupMenuItem(
                value: 'kargo',
                child: Text('Kargo / Emanet Kaydı'),
              ),
              PopupMenuItem(value: 'teknik', child: Text('Teknik Ölçüm Kaydı')),
              PopupMenuItem(
                value: 'stok',
                child: Text('Temizlik Stok Bildirimi'),
              ),
            ],
          ),
          IconButton(
            tooltip: 'Plaka Sorgula',
            icon: const Icon(Icons.search),
            onPressed: () => _plakaSorgula(context, ref),
          ),
        ],
      ),
      body: SafeArea(
        child: asyncList.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(guvenlikKayitlariProvider(yapiId)),
          ),
          data: (list) {
            if (list.isEmpty) {
              return AppEmptyState(
                title: 'Kayıtlı ziyaretçi yok.',
                description:
                    'Ziyaretçi ve araç giriş-çıkışları buradan izlenir.',
                icon: Icons.security_outlined,
                actionLabel: 'Ziyaretçi Girişi',
                onAction: () => _yeniGiris(context, ref),
              );
            }
            return ListView.separated(
              padding: EdgeInsets.all(pad),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (_, i) {
                final item = list[i];
                final iceride = item['cikis_zamani'] == null;
                final dt = DateTime.tryParse(
                  (item['giris_zamani'] as String?) ?? '',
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              (item['ziyaretci_adi'] as String?) ?? 'Ziyaretçi',
                              style: AppTypography.body(
                                c.brandText,
                                weight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${item['plaka'] ?? 'Yaya'}${dt != null ? ' · ${formatTarihSaatTR(dt)}' : ''}',
                              style: AppTypography.meta(c.secondaryText),
                            ),
                          ],
                        ),
                        if (iceride)
                          OutlinedButton(
                            onPressed: () async {
                              await ref
                                  .read(apiClientProvider)
                                  .callRpc(
                                    'guvenlikCikisYap',
                                    body: <String, dynamic>{
                                      'yapiId': yapiId,
                                      'kayitId': item['id'],
                                    },
                                  );
                              ref.invalidate(guvenlikKayitlariProvider(yapiId));
                            },
                            child: const Text('Çıkış Yap'),
                          )
                        else
                          const AppStatusChip(
                            label: 'Çıkış Yaptı',
                            tone: AppStatusTone.neutral,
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
        onPressed: () => _yeniGiris(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Giriş Kaydet'),
      ),
    );
  }
}

/// `/yapi/:yapiId/anketler` — Anket oluşturma ve oy verme ekranı.
class AnketlerPage extends ConsumerWidget {
  const AnketlerPage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _yeniAnket(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Anket'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Anket Sorusu',
            hintText: 'Dış cephe mantolama yapılsın mı?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yayınla'),
          ),
        ],
      ),
    );
    final baslik = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || baslik.isEmpty) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'anketOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'baslik': baslik,
              'secenekler': const ['Evet', 'Hayır'],
            },
          );
      ref.invalidate(anketlerProvider(yapiId));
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
    final asyncList = ref.watch(anketlerProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Anketler')),
      body: SafeArea(
        child: asyncList.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(anketlerProvider(yapiId)),
          ),
          data: (list) {
            if (list.isEmpty) {
              return AppEmptyState(
                title: 'Aktif anket bulunmuyor.',
                description:
                    'Yönetim kararları öncesi sakin görüşü almak için anket yayınlayın.',
                icon: Icons.poll_outlined,
                actionLabel: 'Anket Oluştur',
                onAction: () => _yeniAnket(context, ref),
              );
            }
            return ListView.separated(
              padding: EdgeInsets.all(pad),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (_, i) {
                final a = list[i];
                final secenekler = (a['secenekler'] as List?) ?? const [];
                return Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          (a['baslik'] as String?) ?? 'Anket',
                          style: AppTypography.body(
                            c.brandText,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            for (int idx = 0; idx < secenekler.length; idx++)
                              OutlinedButton(
                                onPressed: () async {
                                  await ref
                                      .read(apiClientProvider)
                                      .callRpc(
                                        'anketOyVer',
                                        body: <String, dynamic>{
                                          'anketId': a['id'],
                                          'secenekIndex': idx,
                                        },
                                      );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Oyunuz kaydedildi: ${secenekler[idx]}',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                child: Text(secenekler[idx].toString()),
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
        onPressed: () => _yeniAnket(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Anket Oluştur'),
      ),
    );
  }
}
