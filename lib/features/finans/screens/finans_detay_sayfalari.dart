import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';
import '../../../core/widgets/app_state_views.dart';
import 'finans_ozet_page.dart';

final _cuzdanOzetRpcProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, yapiId) async {
      return ref
          .read(apiClientProvider)
          .callRpc(
            'cuzdanOzetGetir',
            body: <String, dynamic>{'yapiId': yapiId},
          );
    });

/// `/yapi/:yapiId/cuzdanlar` — Teknik `genel` hariç cüzdan listesi ve düzenleme.
class CuzdanlarListePage extends ConsumerWidget {
  const CuzdanlarListePage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _duzenle(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> cuzdan,
  ) async {
    final adCtrl = TextEditingController(
      text: (cuzdan['gorunenAd'] as String?) ?? '',
    );
    bool aktif = cuzdan['aktifMi'] != false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Cüzdan Düzenle'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: adCtrl,
                decoration: const InputDecoration(labelText: 'Görünen Ad'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Aktif'),
                value: aktif,
                onChanged: (v) => setState(() => aktif = v),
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
      ),
    );
    final ad = adCtrl.text.trim();
    adCtrl.dispose();
    if (ok != true || ad.isEmpty) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'cuzdanGuncelle',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'cuzdanId': cuzdan['id'],
              'gorunenAd': ad,
              'aktifMi': aktif,
            },
          );
      ref.invalidate(_cuzdanOzetRpcProvider(yapiId));
      ref.invalidate(finansOzetProvider(yapiId));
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
    final asyncData = ref.watch(_cuzdanOzetRpcProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Cüzdanlar')),
      body: SafeArea(
        child: asyncData.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(_cuzdanOzetRpcProvider(yapiId)),
          ),
          data: (data) {
            final toplam = (data['toplamKurus'] as num?)?.toInt() ?? 0;
            final raw = data['items'];
            final items = raw is List
                ? raw.whereType<Map<String, dynamic>>().toList()
                : const <Map<String, dynamic>>[];
            return ListView(
              padding: EdgeInsets.all(pad),
              children: [
                Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kasa + Banka Toplamı',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          formatKurusTL(toplam),
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (items.isEmpty)
                  const AppEmptyState(
                    title: 'Aktif cüzdan yok.',
                    description:
                        'Finans özetinden yeni cüzdan ekleyebilirsiniz.',
                    icon: Icons.account_balance_wallet_outlined,
                  )
                else
                  for (final item in items) ...[
                    Card(
                      child: ListTile(
                        onTap: () => context.push(
                          '/yapi/$yapiId/cuzdanlar/${item['id']}',
                        ),
                        title: Text((item['gorunenAd'] as String?) ?? '-'),
                        subtitle: Text('${item['tip']} · ${item['fonTuru']}'),
                        trailing: Wrap(
                          spacing: AppSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              formatKurusTL(
                                (item['guncelBakiyeKurus'] as num?)?.toInt() ??
                                    0,
                              ),
                              style: AppTypography.money(c.brandText),
                            ),
                            IconButton(
                              tooltip: 'Düzenle',
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              onPressed: () => _duzenle(context, ref, item),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// `/yapi/:yapiId/cuzdanlar/:cuzdanId` — Tekil cüzdan detay ekranı.
class CuzdanDetayPage extends ConsumerWidget {
  const CuzdanDetayPage({
    super.key,
    required this.yapiId,
    required this.cuzdanId,
  });

  final String yapiId;
  final String cuzdanId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.appColors;
    final asyncData = ref.watch(_cuzdanOzetRpcProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Cüzdan Detayı')),
      body: SafeArea(
        child: asyncData.when(
          loading: () => const AppLoadingSkeleton(itemCount: 2),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(_cuzdanOzetRpcProvider(yapiId)),
          ),
          data: (data) {
            final raw = data['items'];
            final items = raw is List
                ? raw.whereType<Map<String, dynamic>>().toList()
                : const <Map<String, dynamic>>[];
            final item = items.cast<Map<String, dynamic>?>().firstWhere(
              (e) => e?['id'] == cuzdanId,
              orElse: () => null,
            );
            if (item == null) {
              return const AppEmptyState(
                title: 'Cüzdan bulunamadı.',
                description:
                    'Teknik genel cüzdanları güvenlik gereği bu ekranda gösterilmez.',
                icon: Icons.account_balance_wallet_outlined,
              );
            }
            return ListView(
              padding: EdgeInsets.all(pad),
              children: [
                Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          (item['gorunenAd'] as String?) ?? '-',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          'Tip: ${item['tip']} · Fon: ${item['fonTuru']}',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          formatKurusTL(
                            (item['guncelBakiyeKurus'] as num?)?.toInt() ?? 0,
                          ),
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// `/yapi/:yapiId/tahakkuklar/:tahakkukId` — Tahakkuk detay + dayanak karar talebi.
class TahakkukDetayPage extends ConsumerWidget {
  const TahakkukDetayPage({
    super.key,
    required this.yapiId,
    required this.tahakkukId,
  });

  final String yapiId;
  final String tahakkukId;

  Future<void> _dayanakTalepEt(BuildContext context, WidgetRef ref) async {
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'dayanakKararTalepEt',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tahakkukId': tahakkukId,
              'aciklama': 'Tahakkuk detay ekranından dayanak karar talebi.',
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dayanak karar talebi iletildi.')),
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.appColors;
    final asyncOzet = ref.watch(finansOzetProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Borç / Alacak Detayı')),
      body: SafeArea(
        child: asyncOzet.when(
          loading: () => const AppLoadingSkeleton(itemCount: 2),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(finansOzetProvider(yapiId)),
          ),
          data: (ozet) {
            final item = ozet.tahakkuklar.where((t) => t.id == tahakkukId);
            final t = item.isEmpty ? null : item.first;
            if (t == null) {
              return const AppEmptyState(
                title: 'Kayıt bulunamadı.',
                description: 'İlgili borç/alacak kaydı bu yapıda bulunamadı.',
                icon: Icons.receipt_long_outlined,
              );
            }
            return ListView(
              padding: EdgeInsets.all(pad),
              children: [
                Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          t.aciklama,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          '${t.kaynakAdi} → ${t.hedefAdi}',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            Text(
                              'Tutar: ${formatKurusTL(t.tutarKurus)}',
                              style: AppTypography.money(c.brandText),
                            ),
                            Text(
                              'Kalan: ${formatKurusTL(t.guncelBakiyeKurus)}',
                              style: AppTypography.money(c.dangerText),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            onPressed: () => _dayanakTalepEt(context, ref),
                            icon: const Icon(Icons.gavel_outlined, size: 18),
                            label: const Text('Dayanak Karar Talep Et'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// `/yapi/:yapiId/tahsilatlar` ve `/yapi/:yapiId/tahsilatlar/:tahsilatId`
class TahsilatlarListePage extends ConsumerWidget {
  const TahsilatlarListePage({
    super.key,
    required this.yapiId,
    this.tahsilatId,
  });

  final String yapiId;
  final String? tahsilatId;

  Future<void> _mutabakatOnayla(
    BuildContext context,
    WidgetRef ref,
    String id,
  ) async {
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'tahsilatManuelMutabakatOnayla',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tahsilatId': id,
              'aciklama': 'Manuel mutabakat onayı',
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Manuel mutabakat onaylandı.')),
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.appColors;
    final asyncOzet = ref.watch(finansOzetProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: Text(tahsilatId == null ? 'Tahsilatlar' : 'Tahsilat Detayı'),
      ),
      body: SafeArea(
        child: asyncOzet.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(finansOzetProvider(yapiId)),
          ),
          data: (ozet) {
            final list = tahsilatId == null
                ? ozet.tahsilatlar
                : ozet.tahsilatlar.where((t) => t.id == tahsilatId).toList();
            if (list.isEmpty) {
              return const AppEmptyState(
                title: 'Tahsilat kaydı yok.',
                description: 'Yapılan ödemeler ve makbuzlar burada listelenir.',
                icon: Icons.payments_outlined,
              );
            }
            return ListView.separated(
              padding: EdgeInsets.all(pad),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (_, i) {
                final t = list[i];
                return Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xxs,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            Text(
                              t.hedefCuzdanAdi,
                              style: AppTypography.body(
                                c.brandText,
                                weight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              formatKurusTL(t.tutarKurus),
                              style: AppTypography.money(c.successText),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          '${t.yontem} · ${formatTarihSaatTR(t.zamani)}',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton(
                            onPressed: () =>
                                _mutabakatOnayla(context, ref, t.id),
                            child: const Text('Mutabakat Onayla'),
                          ),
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

/// `/yapi/:yapiId/butce` & `/yapi/:yapiId/isletme-projeleri` — Bütçe, Açılış Devri & Toplu Borçlandırma
class ButceYonetimPage extends ConsumerWidget {
  const ButceYonetimPage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _topluBorclandir(BuildContext context, WidgetRef ref) async {
    final tutarCtrl = TextEditingController();
    final aciklamaCtrl = TextEditingController(
      text: 'Aylık Ortak Gider / Aidat',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Toplu Borçlandırma (Eşit Dağıtım)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: tutarCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Toplam Tutar (TL)'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: aciklamaCtrl,
              decoration: const InputDecoration(labelText: 'Açıklama'),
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
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
    final kurus = parseTLToKurus(tutarCtrl.text.trim());
    final aciklama = aciklamaCtrl.text.trim();
    tutarCtrl.dispose();
    aciklamaCtrl.dispose();
    if (ok != true || kurus == null || kurus <= 0) return;

    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'topluBorclandirmaOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'toplamTutarKurus': kurus,
              'aciklama': aciklama,
            },
          );
      ref.invalidate(finansOzetProvider(yapiId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${res['uretilenAdet']} bölüme dağıtıldı (İşlem: ${res['topluIslemId']}).',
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

  Future<void> _acilisDevri(BuildContext context, WidgetRef ref) async {
    final tutarCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Açılış Devri Ekle'),
        content: TextField(
          controller: tutarCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Devir Tutarı (TL)'),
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
    final kurus = parseTLToKurus(tutarCtrl.text.trim());
    tutarCtrl.dispose();
    if (ok != true || kurus == null || kurus <= 0) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'acilisDevriOlustur',
            body: <String, dynamic>{'yapiId': yapiId, 'tutarKurus': kurus},
          );
      ref.invalidate(finansOzetProvider(yapiId));
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Açılış devri eklendi.')));
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _butceGuncelle(BuildContext context, WidgetRef ref) async {
    final projeIdCtrl = TextEditingController();
    final faizCtrl = TextEditingController(text: '5');
    final aidatGunCtrl = TextEditingController(text: '1');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bütçe Ayarlarını Güncelle'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: projeIdCtrl,
              decoration: const InputDecoration(
                labelText: 'İşletme Projesi ID',
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: faizCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Faiz Oranı (%)'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: aidatGunCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Aidat Günü (1-31)'),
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
            child: const Text('Güncelle'),
          ),
        ],
      ),
    );
    final pid = projeIdCtrl.text.trim();
    final faiz = double.tryParse(faizCtrl.text.trim().replaceAll(',', '.'));
    final gun = int.tryParse(aidatGunCtrl.text.trim());
    projeIdCtrl.dispose();
    faizCtrl.dispose();
    aidatGunCtrl.dispose();
    if (ok != true || pid.isEmpty) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'butceGuncelle',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'projeId': pid,
              'faizOrani': ?faiz,
              'aidatGunu': ?gun,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bütçe ayarları güncellendi.')),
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

  Future<void> _yeniProje(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    final bas = '${now.year}-01-01';
    final bit = '${now.year}-12-31';
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'isletmeProjesiKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'donemBaslangici': bas,
              'donemBitisi': bit,
              'faizOrani': 5.0,
              'aidatGunu': 1,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Taslak proje kaydedildi (ID: ${res['projeId']}).'),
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

  Future<void> _topluTersKayit(BuildContext context, WidgetRef ref) async {
    final idCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Toplu Ters Kayıt'),
        content: TextField(
          controller: idCtrl,
          decoration: const InputDecoration(
            labelText: 'Toplu İşlem ID (tpl_...)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('İptal Et'),
          ),
        ],
      ),
    );
    final tplId = idCtrl.text.trim();
    idCtrl.dispose();
    if (ok != true || tplId.isEmpty) return;

    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'topluTersKayitOlustur',
            body: <String, dynamic>{'yapiId': yapiId, 'topluIslemId': tplId},
          );
      ref.invalidate(finansOzetProvider(yapiId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${res['iptalEdilenAdet']} kayıt ters kayıtla kapatıldı.',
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);
    return Scaffold(
      appBar: AppBar(title: const Text('Bütçe & İşletme Projesi')),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(pad),
          children: [
            Card(
              child: Padding(
                padding: AppSpacing.cardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Hızlı Finans İşlemleri',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        FilledButton.icon(
                          onPressed: () => _topluBorclandir(context, ref),
                          icon: const Icon(Icons.groups_outlined),
                          label: const Text('Toplu Borçlandırma'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _topluTersKayit(context, ref),
                          icon: const Icon(Icons.undo_outlined),
                          label: const Text('Toplu Ters Kayıt'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _acilisDevri(context, ref),
                          icon: const Icon(Icons.history_edu_outlined),
                          label: const Text('Açılış Devri Ekle'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _yeniProje(context, ref),
                          icon: const Icon(Icons.note_add_outlined),
                          label: const Text('Taslak Proje'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _butceGuncelle(context, ref),
                          icon: const Icon(Icons.tune_outlined),
                          label: const Text('Bütçe Güncelle'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              context.push('/yapi/$yapiId/cuzdanlar'),
                          icon: const Icon(
                            Icons.account_balance_wallet_outlined,
                          ),
                          label: const Text('Cüzdanları Yönet'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `/yapi/:yapiId/gecikmis-gelirler`, `gecikmis-giderler`, `beklenen`, `ic-tahakkuklar`
class FiltreliTahakkukListPage extends ConsumerWidget {
  const FiltreliTahakkukListPage({
    super.key,
    required this.yapiId,
    required this.baslik,
    required this.filtreTipi,
  });

  final String yapiId;
  final String baslik;
  final String filtreTipi;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncOzet = ref.watch(finansOzetProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);
    final bugun = DateTime.now();

    return Scaffold(
      appBar: AppBar(title: Text(baslik)),
      body: SafeArea(
        child: asyncOzet.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(finansOzetProvider(yapiId)),
          ),
          data: (ozet) {
            final filtered = ozet.tahakkuklar.where((t) {
              final gecikti =
                  t.aktifMi &&
                  t.sonOdeme != null &&
                  t.sonOdeme!.isBefore(bugun);
              return switch (filtreTipi) {
                'gecikmisGelir' => gecikti,
                'gecikmisGider' => gecikti && t.kategoriKodu != 'aidat',
                'beklenen' => t.aktifMi && !gecikti,
                'icTahakkuk' =>
                  t.kaynakAdi.toLowerCase().contains('blok') ||
                      t.hedefAdi.toLowerCase().contains('blok'),
                _ => true,
              };
            }).toList();

            if (filtered.isEmpty) {
              return AppEmptyState(
                title: 'Kayıt yok.',
                description:
                    '$baslik listesinde gösterilecek kayıt bulunmuyor.',
                icon: Icons.filter_list_off_outlined,
              );
            }

            return ListView.separated(
              padding: EdgeInsets.all(pad),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
              itemBuilder: (_, i) {
                final t = filtered[i];
                return Card(
                  child: ListTile(
                    onTap: () =>
                        context.push('/yapi/$yapiId/tahakkuklar/${t.id}'),
                    title: Text(t.aciklama),
                    subtitle: Text('${t.kaynakAdi} → ${t.hedefAdi}'),
                    trailing: AppStatusChip(
                      label: formatKurusTL(t.guncelBakiyeKurus),
                      tone: t.aktifMi
                          ? AppStatusTone.warning
                          : AppStatusTone.success,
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
