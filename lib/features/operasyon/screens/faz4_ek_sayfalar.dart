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
import '../services/sayac_csv_parser.dart';

final rezervasyonlarProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'rezervasyonlarListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

final sayacDonemleriProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'sayacDonemleriListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

final genelKurullarProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'genelKurullarListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/yapi/:yapiId/rezervasyon` — Ortak alan rezervasyonları & onay/ret.
class RezervasyonPage extends ConsumerWidget {
  const RezervasyonPage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _yeniRezervasyon(BuildContext context, WidgetRef ref) async {
    final alanCtrl = TextEditingController(text: 'Toplantı Salonu');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Rezervasyon Talebi'),
        content: TextField(
          controller: alanCtrl,
          decoration: const InputDecoration(labelText: 'Ortak Alan Adı'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Talep Et'),
          ),
        ],
      ),
    );
    final alan = alanCtrl.text.trim();
    alanCtrl.dispose();
    if (ok != true || alan.isEmpty) return;

    final start = DateTime.now().add(const Duration(days: 1)).toUtc();
    final end = start.add(const Duration(hours: 2));
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'rezervasyonOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'alanAdi': alan,
              'baslangic': start.toIso8601String(),
              'bitis': end.toIso8601String(),
            },
          );
      ref.invalidate(rezervasyonlarProvider(yapiId));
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
    final asyncList = ref.watch(rezervasyonlarProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Ortak Alan Rezervasyon')),
      body: SafeArea(
        child: asyncList.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(rezervasyonlarProvider(yapiId)),
          ),
          data: (list) {
            if (list.isEmpty) {
              return AppEmptyState(
                title: 'Henüz rezervasyon talebi yok.',
                description:
                    'Ortak alan kullanım talepleri ve onayları buradan yönetilir.',
                icon: Icons.event_available_outlined,
                actionLabel: 'Rezervasyon Oluştur',
                onAction: () => _yeniRezervasyon(context, ref),
              );
            }
            return ListView.separated(
              padding: EdgeInsets.all(pad),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (_, i) {
                final r = list[i];
                final durum = (r['durum'] as String?) ?? 'onayBekliyor';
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
                          (r['alan_adi'] as String?) ?? 'Alan',
                          style: AppTypography.body(
                            c.brandText,
                            weight: FontWeight.w600,
                          ),
                        ),
                        Wrap(
                          spacing: AppSpacing.xs,
                          children: [
                            AppStatusChip(
                              label: durum,
                              tone: durum == 'onaylandi'
                                  ? AppStatusTone.success
                                  : (durum == 'reddedildi'
                                        ? AppStatusTone.danger
                                        : AppStatusTone.warning),
                            ),
                            if (durum == 'onayBekliyor')
                              OutlinedButton(
                                onPressed: () async {
                                  await ref
                                      .read(apiClientProvider)
                                      .callRpc(
                                        'rezervasyonKararVer',
                                        body: <String, dynamic>{
                                          'yapiId': yapiId,
                                          'rezervasyonId': r['id'],
                                          'durum': 'onaylandi',
                                        },
                                      );
                                  ref.invalidate(
                                    rezervasyonlarProvider(yapiId),
                                  );
                                },
                                child: const Text('Onayla'),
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
        onPressed: () => _yeniRezervasyon(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Talep Ekle'),
      ),
    );
  }
}

/// `/yapi/:yapiId/sayac-okuma` — Sayaç dönemleri.
class SayacOkumaPage extends ConsumerWidget {
  const SayacOkumaPage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _yeniDonem(BuildContext context, WidgetRef ref) async {
    final tutarCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Sayaç Dönemi'),
        content: TextField(
          controller: tutarCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Toplam Fatura Tutarı (₺)',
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
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    tutarCtrl.dispose();
    if (ok != true || kurus <= 0) return;

    final now = DateTime.now();
    final donem = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'sayacDonemiOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'donemAnahtari': donem,
              'sayacTipi': 'su',
              'toplamTutarKurus': kurus,
            },
          );
      ref.invalidate(sayacDonemleriProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _csvDagitDialog(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> donem,
  ) async {
    final csvCtrl = TextEditingController(
      text: 'bolumNo;oncekiEndeks;yeniEndeks\n1;100;120\n2;50;80',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('CSV Sayaç Okuma Dağıt'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Biçim: bolumNo;oncekiEndeks;yeniEndeks (Largest Remainder ile kuruş hassasiyetli dağıtılır).',
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: csvCtrl,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'CSV Okuma Verisi',
                  alignLabelWithHint: true,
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
            child: const Text('Doğrula ve Dağıt'),
          ),
        ],
      ),
    );
    final raw = csvCtrl.text;
    csvCtrl.dispose();
    if (ok != true) return;

    try {
      final satirlar = SayacCsvParser.parse(raw);
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'sayacCsvDagit',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'donemId': donem['id'],
              'satirlar': satirlar.map((e) => e.toJson()).toList(),
            },
          );
      ref.invalidate(sayacDonemleriProvider(yapiId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Dağıtım tamamlandı: ${res['uretilenTahakkuk'] ?? 0} tahakkuk oluşturuldu.',
            ),
          ),
        );
      }
    } on FormatException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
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
    final asyncList = ref.watch(sayacDonemleriProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sayaç Okuma'),
        actions: [
          IconButton(
            tooltip: 'Sayaç Özeti',
            icon: const Icon(Icons.summarize_outlined),
            onPressed: () async {
              try {
                final res = await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'sayacOzetGetir',
                      body: <String, dynamic>{'yapiId': yapiId},
                    );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Kayıtlı sayaç dönemi: ${res['donemSayisi'] ?? 0}',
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
        child: asyncList.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(sayacDonemleriProvider(yapiId)),
          ),
          data: (list) => list.isEmpty
              ? AppEmptyState(
                  title: 'Henüz sayaç dönemi yok.',
                  description:
                      'Su, ısı ve doğalgaz dağıtım dönemleri burada yönetilir.',
                  icon: Icons.speed_outlined,
                  actionLabel: 'Dönem Ekle',
                  onAction: () => _yeniDonem(context, ref),
                )
              : ListView.separated(
                  padding: EdgeInsets.all(pad),
                  itemCount: list.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (_, i) {
                    final s = list[i];
                    final durum = (s['durum'] as String?) ?? 'taslak';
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
                              '${s['donem_anahtari']} · ${s['sayac_tipi']}',
                              style: AppTypography.body(
                                c.brandText,
                                weight: FontWeight.w600,
                              ),
                            ),
                            Wrap(
                              spacing: AppSpacing.xs,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  formatKurusTL(
                                    (s['toplam_tutar_kurus'] as num?)
                                            ?.toInt() ??
                                        0,
                                  ),
                                  style: AppTypography.money(c.brandText),
                                ),
                                AppStatusChip(
                                  label: durum == 'dagitildi'
                                      ? 'Dağıtıldı'
                                      : 'Taslak',
                                  tone: durum == 'dagitildi'
                                      ? AppStatusTone.success
                                      : AppStatusTone.warning,
                                ),
                                if (durum != 'dagitildi')
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        _csvDagitDialog(context, ref, s),
                                    icon: const Icon(
                                      Icons.upload_file_outlined,
                                      size: 16,
                                    ),
                                    label: const Text('CSV Dağıt'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _yeniDonem(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Dönem Ekle'),
      ),
    );
  }
}

/// `/yapi/:yapiId/genel-kurul` — Genel kurul toplantı kayıtları.
class GenelKurulPage extends ConsumerWidget {
  const GenelKurulPage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _yeniKurul(BuildContext context, WidgetRef ref) async {
    final baslikCtrl = TextEditingController(text: 'Olağan Genel Kurul');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Genel Kurul'),
        content: TextField(
          controller: baslikCtrl,
          decoration: const InputDecoration(labelText: 'Toplantı Başlığı'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Planla'),
          ),
        ],
      ),
    );
    final baslik = baslikCtrl.text.trim();
    baslikCtrl.dispose();
    if (ok != true || baslik.isEmpty) return;

    final tarih = DateTime.now()
        .add(const Duration(days: 15))
        .toIso8601String()
        .split('T')
        .first;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'genelKurulOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'baslik': baslik,
              'toplantiTarihi': tarih,
            },
          );
      ref.invalidate(genelKurullarProvider(yapiId));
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
    final asyncList = ref.watch(genelKurullarProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Genel Kurul'),
        actions: [
          IconButton(
            tooltip: 'Özet',
            icon: const Icon(Icons.summarize_outlined),
            onPressed: () async {
              try {
                final res = await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'genelKurulOzetGetir',
                      body: <String, dynamic>{'yapiId': yapiId},
                    );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Kurul: ${res['genelKurulSayisi'] ?? 0} · Anket: ${res['anketSayisi'] ?? 0}',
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
        child: asyncList.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(genelKurullarProvider(yapiId)),
          ),
          data: (list) => list.isEmpty
              ? AppEmptyState(
                  title: 'Planlanmış genel kurul yok.',
                  description:
                      'Olağan ve olağanüstü toplantı kayıtları burada yönetilir.',
                  icon: Icons.groups_outlined,
                  actionLabel: 'Genel Kurul Planla',
                  onAction: () => _yeniKurul(context, ref),
                )
              : ListView.separated(
                  padding: EdgeInsets.all(pad),
                  itemCount: list.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (_, i) {
                    final g = list[i];
                    return Card(
                      child: Padding(
                        padding: AppSpacing.cardPadding,
                        child: Wrap(
                          spacing: AppSpacing.sm,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            Text(
                              (g['baslik'] as String?) ?? 'Toplantı',
                              style: AppTypography.body(
                                c.brandText,
                                weight: FontWeight.w600,
                              ),
                            ),
                            AppStatusChip(
                              label: (g['toplanti_tarihi'] as String?) ?? '-',
                              tone: AppStatusTone.neutral,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _yeniKurul(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Toplantı Planla'),
      ),
    );
  }
}
