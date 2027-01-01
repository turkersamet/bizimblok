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
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xxs,
                          children: [
                            ActionChip(
                              avatar: const Icon(
                                Icons.account_balance_wallet_outlined,
                                size: 16,
                              ),
                              label: const Text('Finans Özeti'),
                              onPressed: () =>
                                  context.push('/yapi/$yapiId/finans'),
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.swap_horiz, size: 16),
                              label: const Text('Hesaplar Arası Aktarım'),
                              onPressed: () =>
                                  context.push('/yapi/$yapiId/avans-havuzu'),
                            ),
                            ActionChip(
                              avatar: const Icon(
                                Icons.account_balance_outlined,
                                size: 16,
                              ),
                              label: const Text('Banka Eşleştirme'),
                              onPressed: () => context.push(
                                '/yapi/$yapiId/banka-eslestirme',
                              ),
                            ),
                          ],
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
            final odenenKurus = (t.tutarKurus - t.guncelBakiyeKurus).clamp(
              0,
              t.tutarKurus,
            );
            final kismiMi =
                t.aktifMi &&
                !t.tersKayitMi &&
                !t.tersKayitlaKapatildiMi &&
                odenenKurus > 0 &&
                t.guncelBakiyeKurus > 0;
            final (String durumEtiketi, AppStatusTone durumTone) = t.tersKayitMi
                ? ('Ters Kayıt', AppStatusTone.neutral)
                : t.tersKayitlaKapatildiMi
                ? ('Düzeltildi', AppStatusTone.caution)
                : !t.aktifMi
                ? ('Kapalı', AppStatusTone.success)
                : kismiMi
                ? ('Kısmi', AppStatusTone.caution)
                : ('Açık', AppStatusTone.warning);

            return ListView(
              padding: EdgeInsets.all(pad),
              children: [
                Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xxs,
                          children: [
                            Text(
                              t.aciklama,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            AppStatusChip(label: durumEtiketi, tone: durumTone),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          '${t.kaynakAdi} → ${t.hedefAdi} · ${t.kategori} · ${t.fonTuru}',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: AppSpacing.xs,
                          children: [
                            Text(
                              'Anapara: ${formatKurusTL(t.guncelAnaparaKurus)}',
                              style: AppTypography.money(c.brandText),
                            ),
                            Text(
                              'Gecikme Faizi: ${formatKurusTL(t.faizGuncelBakiyeKurus)}',
                              style: AppTypography.money(c.warningText),
                            ),
                            Text(
                              'Temerrüt: ${formatKurusTL(t.faizTemerrutGuncelKurus)}',
                              style: AppTypography.money(c.cautionText),
                            ),
                            Text(
                              'Kalan Toplam: ${formatKurusTL(t.guncelBakiyeKurus)}',
                              style: AppTypography.money(
                                t.aktifMi ? c.dangerText : c.successText,
                              ),
                            ),
                          ],
                        ),
                        if (kismiMi) ...[
                          const SizedBox(height: AppSpacing.xs),
                          ClipRRect(
                            borderRadius: AppRadius.pillBorder,
                            child: LinearProgressIndicator(
                              value: t.tutarKurus > 0
                                  ? (odenenKurus / t.tutarKurus).clamp(0.0, 1.0)
                                  : 0.0,
                              minHeight: 7,
                              backgroundColor: c.border,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${formatKurusTL(odenenKurus)} / ${formatKurusTL(t.tutarKurus)} ödendi',
                            style: AppTypography.meta(c.secondaryText).copyWith(
                              fontFeatures: AppTypography.tabularFigures,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            if (t.aktifMi)
                              FilledButton.icon(
                                onPressed: () =>
                                    context.push('/yapi/$yapiId/finans'),
                                icon: const Icon(
                                  Icons.payments_outlined,
                                  size: 18,
                                ),
                                label: const Text('Tahsil Et / Öde'),
                              ),
                            OutlinedButton.icon(
                              onPressed: () => _dayanakTalepEt(context, ref),
                              icon: const Icon(Icons.gavel_outlined, size: 18),
                              label: const Text('Dayanak Karar Talep Et'),
                            ),
                            TextButton(
                              onPressed: () =>
                                  context.push('/yapi/$yapiId/tahsilatlar'),
                              child: const Text('Bağlı Tahsilatlar ›'),
                            ),
                          ],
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

  Future<void> _hariciBlokYeniIslem(
    BuildContext context,
    WidgetRef ref,
    String tip,
  ) async {
    try {
      if (tip == 'gider_ozet') {
        final res = await ref
            .read(apiClientProvider)
            .callRpc(
              'hariciBlokGiderOzeti',
              body: <String, dynamic>{'yapiId': yapiId, 'blokId': yapiId},
            );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Yansıtılan: ${formatKurusTL((res['toplamYansitilanKurus'] as num?)?.toInt() ?? 0)} · '
                'Kalan: ${formatKurusTL((res['kalanKurus'] as num?)?.toInt() ?? 0)}',
              ),
            ),
          );
        }
        return;
      }
      if (tip == 'coklu_ozet') {
        final res = await ref
            .read(apiClientProvider)
            .callRpc(
              'hariciBlokCokluOzet',
              body: <String, dynamic>{'yapiId': yapiId},
            );
        final adet = ((res['items'] as List?) ?? const []).length;
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('İzole blok fon sayısı: $adet')),
          );
        }
        return;
      }
      final c1 = TextEditingController();
      final c2 = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            tip == 'mutabakat'
                ? 'Site Ödeme Mutabakatı'
                : 'İzole Yenileme Fonu Aç',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: c1,
                decoration: InputDecoration(
                  labelText: tip == 'mutabakat'
                      ? 'Referans / Dekont No'
                      : 'Fon Adı',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: c2,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: tip == 'mutabakat'
                      ? 'Ödeme Tutarı (₺)'
                      : 'Açılış Bakiyesi (₺)',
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
      final v1 = c1.text.trim();
      final kurus = parseTLToKurus(c2.text.trim()) ?? 0;
      c1.dispose();
      c2.dispose();
      if (ok != true || v1.isEmpty) return;
      if (tip == 'mutabakat') {
        await ref
            .read(apiClientProvider)
            .callRpc(
              'hariciBlokOdemeMutabakat',
              body: <String, dynamic>{
                'yapiId': yapiId,
                'blokId': yapiId,
                'tutarKurus': kurus,
                'referansNo': v1,
              },
            );
      } else {
        await ref
            .read(apiClientProvider)
            .callRpc(
              'hariciBlokOzelFonAc',
              body: <String, dynamic>{
                'yapiId': yapiId,
                'blokId': yapiId,
                'fonAdi': v1,
                'acilisKurus': kurus,
              },
            );
      }
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('İşlem kaydedildi.')));
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _hariciBlokIslem(
    BuildContext context,
    WidgetRef ref,
    String tip,
  ) async {
    final c1 = TextEditingController();
    final c2 = TextEditingController();
    final c3 = TextEditingController();
    try {
      if (tip == 'delil') {
        final res = await ref
            .read(apiClientProvider)
            .callRpc(
              'hariciBlokDelilPaketi',
              body: <String, dynamic>{'blokId': yapiId},
            );
        if (!context.mounted) return;
        final tCount = ((res['tahakkuklar'] as List?) ?? const []).length;
        final yCount =
            ((res['yazismaVeItirazlar'] as List?) ?? const []).length;
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Zaman Damgalı Delil Paketi'),
            content: Text(
              'Blok: ${res['blokAdi'] ?? yapiId}\n'
              'Üretim: ${res['uretildi'] ?? ''}\n'
              'İç Tahakkuk Sayısı: $tCount\n'
              'Yazışma / İtiraz Sayısı: $yCount',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Tamam'),
              ),
            ],
          ),
        );
        return;
      }

      var oy = 'kabul';
      var statu = 'siteYonetimli';
      final (title, l1, l2, l3) = switch (tip) {
        'temsilci' => (
          'Temsilciyi Üst Kurula Bildir',
          'Temsilci Adı Soyadı',
          'Karar No (Opsiyonel)',
          'Not (Opsiyonel)',
        ),
        'oy' => (
          'Blok Adına Oy Kullan',
          'Gündem Maddesi',
          'Arsa Payı Ağırlığı',
          '',
        ),
        'statu' => (
          'Blok Statü Geçiş Planı',
          'Geçiş Tarihi (GG.AA.YYYY)',
          'Karar No (Opsiyonel)',
          '',
        ),
        _ => (
          'Ortak Tesis Erişim Kuralı',
          'Erişim / Kullanım Kuralı',
          'Aylık Katkı Payı (TL)',
          '',
        ),
      };

      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setD) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (tip == 'oy')
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'kabul', label: Text('Kabul')),
                        ButtonSegment(value: 'ret', label: Text('Ret')),
                        ButtonSegment(
                          value: 'cekimser',
                          label: Text('Çekimser'),
                        ),
                      ],
                      selected: <String>{oy},
                      onSelectionChanged: (s) => setD(() => oy = s.first),
                    ),
                  if (tip == 'statu')
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'siteYonetimli',
                          label: Text('Site Yönetimli'),
                        ),
                        ButtonSegment(value: 'harici', label: Text('Harici')),
                      ],
                      selected: <String>{statu},
                      onSelectionChanged: (s) => setD(() => statu = s.first),
                    ),
                  if (tip == 'oy' || tip == 'statu')
                    const SizedBox(height: AppSpacing.xs),
                  TextField(
                    controller: c1,
                    decoration: InputDecoration(labelText: l1),
                  ),
                  if (l2.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    TextField(
                      controller: c2,
                      decoration: InputDecoration(labelText: l2),
                    ),
                  ],
                  if (l3.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    TextField(
                      controller: c3,
                      decoration: InputDecoration(labelText: l3),
                    ),
                  ],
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
        ),
      );
      if (ok != true || !context.mounted) return;

      final (rpc, body) = switch (tip) {
        'temsilci' => (
          'hariciBlokTemsilciBildir',
          <String, dynamic>{
            'blokId': yapiId,
            'temsilciAdi': c1.text.trim(),
            if (c2.text.trim().isNotEmpty) 'kararNo': c2.text.trim(),
            if (c3.text.trim().isNotEmpty) 'not': c3.text.trim(),
          },
        ),
        'oy' => (
          'hariciBlokOyKullan',
          <String, dynamic>{
            'blokId': yapiId,
            'gundemMaddesi': c1.text.trim(),
            'oy': oy,
            'arsaPayiAgirligi': int.tryParse(c2.text.trim()) ?? 1,
          },
        ),
        'statu' => (
          'hariciBlokStatuGecis',
          <String, dynamic>{
            'blokId': yapiId,
            'yeniStatu': statu,
            'gecisTarihi': c1.text.trim(),
            if (c2.text.trim().isNotEmpty) 'kararNo': c2.text.trim(),
          },
        ),
        _ => (
          'hariciBlokTesisKuraliKaydet',
          <String, dynamic>{
            'blokId': yapiId,
            'kuralMetni': c1.text.trim(),
            'aylikKatkiKurus': parseTLToKurus(c2.text.trim()) ?? 0,
          },
        ),
      };

      await ref.read(apiClientProvider).callRpc(rpc, body: body);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('İşlem kaydedildi.')));
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    } finally {
      c1.dispose();
      c2.dispose();
      c3.dispose();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncOzet = ref.watch(finansOzetProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);
    final bugun = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: Text(baslik),
        actions: [
          if (filtreTipi == 'icTahakkuk')
            IconButton(
              tooltip: 'Site Yönetimine Ortak Altyapı Talebi İlet',
              icon: const Icon(Icons.forward_to_inbox_outlined),
              onPressed: () async {
                final baslikCtrl = TextEditingController();
                final aciklamaCtrl = TextEditingController();
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Site Yönetimine Talep İlet'),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: baslikCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Konu',
                            hintText: 'Örn. Ana su deposu arızası',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        TextField(
                          controller: aciklamaCtrl,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Açıklama',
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
                        child: const Text('İlet'),
                      ),
                    ],
                  ),
                );
                final b = baslikCtrl.text.trim();
                final a = aciklamaCtrl.text.trim();
                baslikCtrl.dispose();
                aciklamaCtrl.dispose();
                if (ok != true || b.length < 3 || a.length < 5) return;
                try {
                  await ref
                      .read(apiClientProvider)
                      .callRpc(
                        'hariciBlokSiteyeTalepIlet',
                        body: <String, dynamic>{
                          'blokId': yapiId,
                          'baslik': b,
                          'aciklama': a,
                        },
                      );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Talep üst site yönetimine iletildi.'),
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
          if (filtreTipi == 'icTahakkuk')
            PopupMenuButton<String>(
              tooltip: 'Harici blok işlemleri',
              onSelected: (v) {
                if (v == 'mutabakat') {
                  _hariciBlokYeniIslem(context, ref, 'mutabakat');
                } else if (v == 'gider_ozet') {
                  _hariciBlokYeniIslem(context, ref, 'gider_ozet');
                } else if (v == 'ozel_fon') {
                  _hariciBlokYeniIslem(context, ref, 'ozel_fon');
                } else if (v == 'coklu_ozet') {
                  _hariciBlokYeniIslem(context, ref, 'coklu_ozet');
                } else {
                  _hariciBlokIslem(context, ref, v);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'mutabakat',
                  child: Text('Site Ödeme Mutabakatı'),
                ),
                PopupMenuItem(
                  value: 'gider_ozet',
                  child: Text('Ortak Gider Pay Özeti'),
                ),
                PopupMenuItem(
                  value: 'ozel_fon',
                  child: Text('İzole Yenileme Fonu Aç'),
                ),
                PopupMenuItem(
                  value: 'coklu_ozet',
                  child: Text('Çoklu Blok Fon Özeti'),
                ),
                PopupMenuItem(
                  value: 'temsilci',
                  child: Text('Temsilciyi Kurula Bildir'),
                ),
                PopupMenuItem(value: 'oy', child: Text('Blok Adına Oy Kullan')),
                PopupMenuItem(
                  value: 'delil',
                  child: Text('Zaman Damgalı Delil Paketi'),
                ),
                PopupMenuItem(value: 'statu', child: Text('Statü Geçiş Planı')),
                PopupMenuItem(
                  value: 'tesis',
                  child: Text('Ortak Tesis Erişim Kuralı'),
                ),
              ],
            ),
        ],
      ),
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
                    trailing: Wrap(
                      spacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (filtreTipi == 'icTahakkuk')
                          IconButton(
                            tooltip: 'İtiraz / Şerh Düş',
                            icon: const Icon(Icons.report_outlined, size: 20),
                            onPressed: () async {
                              final ctrl = TextEditingController();
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text(
                                    'Ortak Gider İtirazı / Şerh',
                                  ),
                                  content: TextField(
                                    controller: ctrl,
                                    maxLines: 3,
                                    decoration: const InputDecoration(
                                      labelText: 'Gerekçe',
                                      hintText:
                                          'Örn. Arsa payı oranı uyuşmuyor',
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(ctx, false),
                                      child: const Text('Vazgeç'),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: const Text('Şerh Düş'),
                                    ),
                                  ],
                                ),
                              );
                              final gerekce = ctrl.text.trim();
                              ctrl.dispose();
                              if (ok != true || gerekce.length < 5) return;
                              try {
                                await ref
                                    .read(apiClientProvider)
                                    .callRpc(
                                      'hariciBlokItirazEt',
                                      body: <String, dynamic>{
                                        'blokId': yapiId,
                                        'tahakkukId': t.id,
                                        'gerekce': gerekce,
                                      },
                                    );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'İtiraz / şerh denetim kaydına işlendi.',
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
                          ),
                        AppStatusChip(
                          label: formatKurusTL(t.guncelBakiyeKurus),
                          tone: t.aktifMi
                              ? AppStatusTone.warning
                              : AppStatusTone.success,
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
