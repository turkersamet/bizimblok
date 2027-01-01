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
    final gunCtrl = TextEditingController(text: '1');
    var tip = 'gelir';
    var periyot = 'aylik';
    var kategori = 'Aidat';

    final gelirKategorileri = const <String>[
      'Aidat',
      'Yakıt Avansı',
      'Otopark',
      'Dükkan Kirası',
      'Demirbaş Taksiti',
    ];
    final giderKategorileri = const <String>[
      'Elektrik',
      'Su',
      'Doğalgaz',
      'Asansör Bakım',
      'Temizlik & Bahçe',
      'Personel Maaş / SGK',
      'Sigorta',
      'Yönetim Ücreti',
    ];

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final kategoriler = tip == 'gelir'
              ? gelirKategorileri
              : giderKategorileri;
          if (!kategoriler.contains(kategori)) {
            kategori = kategoriler.first;
          }
          return AlertDialog(
            title: const Text('Yeni Periyodik Şablon'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment<String>(
                        value: 'gelir',
                        label: Text('Gelir'),
                      ),
                      ButtonSegment<String>(
                        value: 'gider',
                        label: Text('Gider'),
                      ),
                    ],
                    selected: <String>{tip},
                    onSelectionChanged: (sel) => setDialogState(() {
                      tip = sel.first;
                      kategori = tip == 'gelir'
                          ? gelirKategorileri.first
                          : giderKategorileri.first;
                      aciklamaCtrl.text = 'Aylık $kategori';
                    }),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    initialValue: kategori,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    items: kategoriler
                        .map((k) => DropdownMenuItem(value: k, child: Text(k)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setDialogState(() {
                          kategori = v;
                          aciklamaCtrl.text = 'Aylık $v';
                        });
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  TextField(
                    controller: aciklamaCtrl,
                    decoration: const InputDecoration(labelText: 'Açıklama'),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  DropdownButtonFormField<String>(
                    initialValue: periyot,
                    decoration: const InputDecoration(labelText: 'Periyot'),
                    items: const [
                      DropdownMenuItem(value: 'aylik', child: Text('Aylık')),
                      DropdownMenuItem(
                        value: 'ucAylik',
                        child: Text('3 Aylık'),
                      ),
                      DropdownMenuItem(value: 'yillik', child: Text('Yıllık')),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => periyot = v);
                    },
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  TextField(
                    controller: gunCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Üretim Günü (1–28)',
                    ),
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
          );
        },
      ),
    );
    final aciklama = aciklamaCtrl.text.trim();
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    final gun = (int.tryParse(gunCtrl.text.trim()) ?? 1).clamp(1, 28);
    aciklamaCtrl.dispose();
    tutarCtrl.dispose();
    gunCtrl.dispose();
    if (ok != true || aciklama.isEmpty || kurus <= 0) return;

    final now = DateTime.now();
    final donem = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final kategoriKodu = kategori
        .toLowerCase()
        .replaceAll('ı', 'i')
        .replaceAll('ğ', 'g')
        .replaceAll('ü', 'u')
        .replaceAll('ş', 's')
        .replaceAll('ö', 'o')
        .replaceAll('ç', 'c')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_');

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'periyodikSablonKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tip': tip,
              'kategori': kategori,
              'kategoriKodu': kategoriKodu,
              'aciklamaSablonu': aciklama,
              'periyot': periyot,
              'baslangicDonemi': donem,
              'tetiklemeGunu': gun,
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

  Future<void> _revizeEt(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> item,
  ) async {
    final tarihCtrl = TextEditingController(
      text: DateTime.now()
          .add(const Duration(days: 30))
          .toIso8601String()
          .split('T')
          .first,
    );
    final tutarCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('İleri Tarihli Tutar Revizyonu'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: tarihCtrl,
                decoration: const InputDecoration(
                  labelText: 'Geçerlilik Tarihi (YYYY-AA-GG)',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: tutarCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Yeni Tutar (₺)'),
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
    final tarih = tarihCtrl.text.trim();
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    tarihCtrl.dispose();
    tutarCtrl.dispose();
    if (ok != true || tarih.isEmpty || kurus <= 0) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'periyodikSablonRevizeEt',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'sablonId': item['id'],
              'revizyonTarihi': tarih,
              'yeniTutarKurus': kurus,
            },
          );
      ref.invalidate(periyodikSablonlarProvider(yapiId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('İleri tarihli tutar revizyonu kaydedildi.'),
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

  Future<void> _toggleAktif(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> item,
  ) async {
    final nextAktif = item['aktif_mi'] != true;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'periyodikSablonKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tip': item['tip'] ?? 'gelir',
              'kategori': item['kategori'] ?? 'Aidat',
              'kategoriKodu': item['kategori_kodu'] ?? 'aidat',
              'aciklamaSablonu': item['aciklama_sablonu'] ?? 'Şablon',
              'periyot': item['periyot'] ?? 'aylik',
              'baslangicDonemi': item['baslangic_donemi'] ?? '2026-01',
              'tetiklemeGunu': item['tetikleme_gunu'] ?? 1,
              'sabitToplamTutarKurus': item['sabit_toplam_tutar_kurus'] ?? 0,
              'aktifMi': nextAktif,
            },
          );
      ref.invalidate(periyodikSablonlarProvider(yapiId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              nextAktif
                  ? 'Periyodik şablon yeniden aktifleştirildi.'
                  : 'Periyodik şablon silinmeden duraklatıldı.',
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
                final giderMi = item['tip'] == 'gider';
                final gun = item['tetikleme_gunu'] ?? 1;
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
                            Wrap(
                              spacing: AppSpacing.xs,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  (item['aciklama_sablonu'] as String?) ??
                                      'Şablon',
                                  style: AppTypography.body(
                                    c.brandText,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                AppStatusChip(
                                  label: giderMi ? 'Gider' : 'Gelir',
                                  tone: giderMi
                                      ? AppStatusTone.warning
                                      : AppStatusTone.success,
                                ),
                              ],
                            ),
                            Text(
                              '${item['periyot']} · Her dönem $gun. gün · Başlangıç: ${item['baslangic_donemi']}',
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
                              label: aktif ? 'Aktif' : 'Duraklatıldı',
                              tone: aktif
                                  ? AppStatusTone.success
                                  : AppStatusTone.neutral,
                            ),
                            TextButton(
                              onPressed: () => _toggleAktif(context, ref, item),
                              child: Text(aktif ? 'Duraklat' : 'Devam Ettir'),
                            ),
                            TextButton(
                              onPressed: () => _revizeEt(context, ref, item),
                              child: const Text('İleri Tarihli Revize'),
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
