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
import '../widgets/operasyon_kartlari.dart';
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

  Future<void> _openGenelKurulCagri(BuildContext context, WidgetRef ref) async {
    final t1Ctrl = TextEditingController(
      text: DateTime.now()
          .add(const Duration(days: 16))
          .toIso8601String()
          .split('T')
          .first,
    );
    final t2Ctrl = TextEditingController(
      text: DateTime.now()
          .add(const Duration(days: 23))
          .toIso8601String()
          .split('T')
          .first,
    );
    final yerCtrl = TextEditingController(text: 'Toplantı Salonu');
    final gundemCtrl = TextEditingController(text: 'Yıllık bütçe ve seçim');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('KMK Genel Kurul Çağrısı'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: t1Ctrl,
                decoration: const InputDecoration(
                  labelText: '1. Toplantı (YYYY-AA-GG)',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: t2Ctrl,
                decoration: const InputDecoration(
                  labelText: '2. Toplantı (YYYY-AA-GG)',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: yerCtrl,
                decoration: const InputDecoration(labelText: 'Yer'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: gundemCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Gündem'),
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
            child: const Text('Duyur'),
          ),
        ],
      ),
    );
    final t1 = t1Ctrl.text.trim();
    final t2 = t2Ctrl.text.trim();
    final yer = yerCtrl.text.trim();
    final gundem = gundemCtrl.text.trim();
    t1Ctrl.dispose();
    t2Ctrl.dispose();
    yerCtrl.dispose();
    gundemCtrl.dispose();
    if (ok != true || t1.isEmpty || t2.isEmpty) return;
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'genelKurulCagriOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'birinciTarih': t1,
              'ikinciTarih': t2,
              'yer': yer,
              'gundem': gundem,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['kmkSureUygunMu'] == true
                  ? 'Çağrı yayınlandı (KMK ≥15 gün uygun).'
                  : 'Uyarı: Çağrı süresi 15 günden kısa (${res['tebligGunFarki']} gün).',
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

  Future<void> _openHazirunKaydet(BuildContext context, WidgetRef ref) async {
    final malikCtrl = TextEditingController();
    final arsaCtrl = TextEditingController(text: '100');
    String oy = 'kabul';
    final serhCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Hazirun & Karar Oyu Kaydet'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: malikCtrl,
                decoration: const InputDecoration(labelText: 'Malik Ad Soyad'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: arsaCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Arsa Payı'),
              ),
              const SizedBox(height: AppSpacing.xs),
              DropdownButtonFormField<String>(
                initialValue: oy,
                decoration: const InputDecoration(labelText: 'Oy Kararı'),
                items: const [
                  DropdownMenuItem(value: 'kabul', child: Text('Kabul')),
                  DropdownMenuItem(value: 'ret', child: Text('Ret')),
                  DropdownMenuItem(value: 'cekimser', child: Text('Çekimser')),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => oy = v);
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: serhCtrl,
                decoration: const InputDecoration(
                  labelText: 'Muhalefet Şerhi (Opsiyonel)',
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
      ),
    );
    final malik = malikCtrl.text.trim();
    final arsa = double.tryParse(arsaCtrl.text.trim()) ?? 1;
    final serh = serhCtrl.text.trim();
    malikCtrl.dispose();
    arsaCtrl.dispose();
    serhCtrl.dispose();
    if (ok != true || malik.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'genelKurulHazirunKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'malikAdi': malik,
              'arsaPayi': arsa,
              'oyKarari': oy,
              'muhalefetSerhi': serh.isEmpty ? null : serh,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Hazirun & oy kaydı oluşturuldu.')),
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

  Future<void> _openVekaletKaydet(BuildContext context, WidgetRef ref) async {
    final malikCtrl = TextEditingController();
    final vekilCtrl = TextEditingController();
    final talimatCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Genel Kurul Vekalet Kaydı'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: malikCtrl,
              decoration: const InputDecoration(
                labelText: 'Vekalet Veren Malik',
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: vekilCtrl,
              decoration: const InputDecoration(labelText: 'Vekil Ad Soyad'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: talimatCtrl,
              decoration: const InputDecoration(
                labelText: 'Oy Talimatı (Opsiyonel)',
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
    final malik = malikCtrl.text.trim();
    final vekil = vekilCtrl.text.trim();
    final talimat = talimatCtrl.text.trim();
    malikCtrl.dispose();
    vekilCtrl.dispose();
    talimatCtrl.dispose();
    if (ok != true || malik.isEmpty || vekil.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'vekaletKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'malikAdi': malik,
              'vekilAdi': vekil,
              'oyTalimati': talimat.isEmpty ? null : talimat,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vekalet kaydı oluşturuldu.')),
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

  Future<void> _openYeterSayiHesapla(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final bolumCtrl = TextEditingController(text: '10');
    final arsaCtrl = TextEditingController(text: '500');
    final vekaletCtrl = TextEditingController(text: '1');
    String kararTuru = 'basit';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Hazirun & Vekalet Kontrolü'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: bolumCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Katılan Bölüm Sayısı',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: arsaCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Katılan Arsa Payı Toplamı',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: vekaletCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Bir Kişideki En Yüksek Vekalet',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<String>(
                  initialValue: kararTuru,
                  decoration: const InputDecoration(labelText: 'Karar Türü'),
                  items: const [
                    DropdownMenuItem(
                      value: 'basit',
                      child: Text('Basit Çoğunluk'),
                    ),
                    DropdownMenuItem(
                      value: 'cifte',
                      child: Text('Çifte Çoğunluk'),
                    ),
                    DropdownMenuItem(
                      value: 'dortBes',
                      child: Text('4/5 Çoğunluk'),
                    ),
                    DropdownMenuItem(
                      value: 'oybirligi',
                      child: Text('Oybirliği'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDlg(() => kararTuru = v);
                  },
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
              child: const Text('Hesapla'),
            ),
          ],
        ),
      ),
    );
    final bolum = int.tryParse(bolumCtrl.text.trim()) ?? 0;
    final arsa =
        double.tryParse(arsaCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    final vekalet = int.tryParse(vekaletCtrl.text.trim()) ?? 0;
    bolumCtrl.dispose();
    arsaCtrl.dispose();
    vekaletCtrl.dispose();
    if (ok != true) return;
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'genelKurulYeterSayiHesapla',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'katilanBolumSayisi': bolum,
              'katilanArsaPayi': arsa,
              'enYuksekVekaletSayisi': vekalet,
              'kararTuru': kararTuru,
            },
          );
      if (context.mounted) {
        final msg =
            'Toplam: ${res['toplamBolum']} · Max Vekalet: ${res['maxVekaletSiniri']}\n'
            'Vekalet İhlali: ${res['vekaletIhlaliVarMi'] == true ? 'VAR!' : 'Yok'}\n'
            'Toplantı Yeter Sayısı: ${res['toplantiYeterSayisiSaglandiMi'] == true ? 'Sağlandı' : 'Sağlanmadı'}\n'
            'Karar Yeter Sayısı: ${res['kararYeterSayisiSaglandiMi'] == true ? 'Sağlandı' : 'Sağlanmadı'}';
        showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Hazirun Kontrol Sonucu'),
            content: Text(msg),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Kapat'),
              ),
            ],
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
    final asyncList = ref.watch(genelKurullarProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Genel Kurul'),
        actions: [
          IconButton(
            tooltip: 'Asaleten / Vekaleten / Şerh Özeti',
            icon: const Icon(Icons.fact_check_outlined),
            onPressed: () async {
              try {
                final res = await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'vekilOySerhOzeti',
                      body: <String, dynamic>{'yapiId': yapiId},
                    );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Asaleten: ${res['asaletenOy']} · Vekaleten: ${res['vekaletenOy']} · Şerh: ${res['serhSayisi']}',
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
          IconButton(
            tooltip: 'KMK Çağrı Oluştur',
            icon: const Icon(Icons.campaign_outlined),
            onPressed: () => _openGenelKurulCagri(context, ref),
          ),
          IconButton(
            tooltip: 'Tutanak Doğrulama Kodu',
            icon: const Icon(Icons.qr_code_2_outlined),
            onPressed: () async {
              try {
                final res = await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'vekilTutanakDogrulamaOzeti',
                      body: <String, dynamic>{'yapiId': yapiId},
                    );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Doğrulama Kodu: ${res['dogrulamaKodu']} · Karar: ${res['kararSayisi']}',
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
          IconButton(
            tooltip: 'Hazirun & Oy Kaydet',
            icon: const Icon(Icons.playlist_add_check_outlined),
            onPressed: () => _openHazirunKaydet(context, ref),
          ),
          IconButton(
            tooltip: 'Vekil Gündem & Hazirun Teyidi',
            icon: const Icon(Icons.fact_check_outlined),
            onPressed: () async {
              try {
                final res = await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'vekilGundemVeHazirunOzeti',
                      body: <String, dynamic>{'yapiId': yapiId},
                    );
                final gundem = (res['gundemler'] as List?) ?? const [];
                final hazirun = (res['hazirun'] as List?) ?? const [];
                if (!context.mounted) return;
                showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Vekil Gündem & Hazirun Teyidi'),
                    content: SingleChildScrollView(
                      child: Text(
                        'Erişim Bitiş Zamanı: Toplantı bitişiyle otomatik sona erer\n'
                        'Bireysel borç/defter gizli: Evet\n'
                        'Gündem/Karar Sayısı: ${gundem.length}\n'
                        'Hazirun Kayıtları: ${hazirun.length}\n'
                        '${hazirun.whereType<Map<String, dynamic>>().map((h) => '${h['malikAdi']} (${h['bolumNo'] ?? '-'}) · Pay: ${h['arsaPayi']} · ${h['katilimTipi']}').join('\n')}',
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Kapat'),
                      ),
                    ],
                  ),
                );
              } on ApiException catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(e.userMessage)));
                }
              }
            },
          ),
          IconButton(
            tooltip: 'Vekalet Kaydet',
            icon: const Icon(Icons.assignment_ind_outlined),
            onPressed: () => _openVekaletKaydet(context, ref),
          ),
          IconButton(
            tooltip: 'Hazirun & %5 Vekalet Hesapla',
            icon: const Icon(Icons.how_to_vote_outlined),
            onPressed: () => _openYeterSayiHesapla(context, ref),
          ),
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
                    final tarih =
                        DateTime.tryParse(
                          (g['toplanti_tarihi'] as String?) ?? '',
                        ) ??
                        DateTime.now();
                    final hazirunList = (g['hazirun'] is List)
                        ? g['hazirun'] as List
                        : const [];
                    final vekaletList = (g['vekaletler'] is List)
                        ? g['vekaletler'] as List
                        : const [];
                    final kararList = (g['kararlar'] is List)
                        ? g['kararlar'] as List
                        : const [];
                    return GenelKurulKarti(
                      baslik: (g['baslik'] as String?) ?? 'Toplantı',
                      birinciTarih: tarih,
                      hazirunYuzdesi:
                          (g['hazirun_yuzdesi'] as num?)?.toInt() ??
                          (hazirunList.isNotEmpty ? 55 : 0),
                      yeterSayiYuzdesi: 51,
                      vekaletSayisi: vekaletList.length,
                      kararSayisi: kararList.length,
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
