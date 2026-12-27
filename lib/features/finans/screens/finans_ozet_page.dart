import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_state_views.dart';
import '../models/finans_models.dart';
import '../widgets/finans_kartlari.dart';

final finansOzetProvider = FutureProvider.autoDispose
    .family<FinansOzet, String>((ref, yapiId) async {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'finansOzetGetir',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      final rawCuz = (res['cuzdanlar'] as List?) ?? const [];
      final rawTah = (res['tahakkuklar'] as List?) ?? const [];
      final rawTsh = (res['tahsilatlar'] as List?) ?? const [];
      return FinansOzet(
        kasaBankaToplamKurus:
            (res['kasaBankaToplamKurus'] as num?)?.toInt() ?? 0,
        cuzdanlar: rawCuz
            .whereType<Map<String, dynamic>>()
            .map(Cuzdan.fromSnakeJson)
            .toList(growable: false),
        tahakkuklar: rawTah
            .whereType<Map<String, dynamic>>()
            .map(Tahakkuk.fromSnakeJson)
            .toList(growable: false),
        tahsilatlar: rawTsh
            .whereType<Map<String, dynamic>>()
            .map(Tahsilat.fromSnakeJson)
            .toList(growable: false),
      );
    });

/// `/yapi/:yapiId/finans` — Kasadaki Gerçek Para (`Nakit + Banka`),
/// tek akış "Gider Kaydet ve Öde" / "Gelir Kaydet ve Tahsil Et" ve
/// "Düzelt / Geri Al" (ters kayıt) ekranı.
class FinansOzetPage extends ConsumerWidget {
  const FinansOzetPage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _openBorcYaz(BuildContext context, WidgetRef ref) async {
    final hedefCtrl = TextEditingController();
    final aciklamaCtrl = TextEditingController(text: 'Ek Ödeme / Aidat');
    final tutarCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Borç Yaz (Tahakkuk)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: hedefCtrl,
                decoration: const InputDecoration(
                  labelText: 'Muhatap Adı',
                  hintText: 'Örn: Daire 5 / Ahmet Yılmaz',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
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
                decoration: const InputDecoration(labelText: 'Tutar (₺)'),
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
    final hedef = hedefCtrl.text.trim();
    final aciklama = aciklamaCtrl.text.trim();
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    hedefCtrl.dispose();
    aciklamaCtrl.dispose();
    tutarCtrl.dispose();
    if (ok != true || hedef.isEmpty || kurus <= 0) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'tahakkukOlustur',
            mutasyonMu: true,
            body: <String, dynamic>{
              'yapiId': yapiId,
              'kaynakId': yapiId,
              'kaynakTuru': 'anaYapi',
              'kaynakAdi': 'Yapı Yönetimi',
              'hedefId': 'manuel_${DateTime.now().millisecondsSinceEpoch}',
              'hedefTuru': 'kisi',
              'hedefAdi': hedef,
              'tutarKurus': kurus,
              'kategori': 'Aidat',
              'kategoriKodu': 'aidat',
              'aciklama': aciklama.isEmpty ? 'Borç kaydı' : aciklama,
            },
          );
      ref.invalidate(finansOzetProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _openKistelyevm(
    BuildContext context,
    WidgetRef ref,
    Tahakkuk t,
  ) async {
    final gunCtrl = TextEditingController(text: '15');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gün Bazlı Paylaştırma (Kıstelyevm)'),
        content: TextField(
          controller: gunCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Gün Sayısı (1–30)',
            hintText: '15',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Uygula'),
          ),
        ],
      ),
    );
    final gun = int.tryParse(gunCtrl.text.trim()) ?? 0;
    gunCtrl.dispose();
    if (ok != true || gun < 1 || gun > 30) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'kistelyevmDuzelt',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tahakkukId': t.id,
              'gunSayisi': gun,
            },
          );
      ref.invalidate(finansOzetProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _openTahsilatDuzelt(
    BuildContext context,
    WidgetRef ref,
    Tahsilat tsh,
  ) async {
    final aciklamaCtrl = TextEditingController(text: tsh.aciklama ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tahsilat Açıklamasını Düzelt'),
        content: TextField(
          controller: aciklamaCtrl,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Yeni Açıklama'),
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
    aciklamaCtrl.dispose();
    if (ok != true || aciklama.isEmpty) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'tahsilatDuzelt',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tahsilatId': tsh.id,
              'grupModu': 'tekilSatir',
              'yeniAciklama': aciklama,
            },
          );
      ref.invalidate(finansOzetProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _openFaizIndirimi(
    BuildContext context,
    WidgetRef ref,
    Tahakkuk t,
  ) async {
    String tip = 'tamaminiSilVeDurdur';
    final degerCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          title: const Text('Faiz İndirimi Uygula'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: tip,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'İndirim Türü'),
                  items: const [
                    DropdownMenuItem(
                      value: 'tamaminiSilVeDurdur',
                      child: Text('Tamamını Sil ve Durdur'),
                    ),
                    DropdownMenuItem(
                      value: 'sabitTutar',
                      child: Text('Sabit Tutar (₺)'),
                    ),
                    DropdownMenuItem(value: 'yuzde', child: Text('Yüzde (%)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setStateDlg(() => tip = v);
                  },
                ),
                if (tip != 'tamaminiSilVeDurdur') ...[
                  const SizedBox(height: AppSpacing.xs),
                  TextField(
                    controller: degerCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: tip == 'yuzde' ? 'Oran (%)' : 'Tutar (₺)',
                    ),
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
              child: const Text('Uygula'),
            ),
          ],
        ),
      ),
    );
    final raw = degerCtrl.text.trim();
    degerCtrl.dispose();
    if (ok != true) return;
    final deger = tip == 'sabitTutar'
        ? (parseTLToKurus(raw) ?? 0)
        : (int.tryParse(raw) ?? 0);

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'faizIndirimiUygula',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tahakkukId': t.id,
              'tip': tip,
              'neden': 'genelKurulAffi',
              'deger': deger,
            },
          );
      ref.invalidate(finansOzetProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _openTahsilatAl(
    BuildContext context,
    WidgetRef ref,
    List<Cuzdan> cuzdanlar,
    Tahakkuk t,
  ) async {
    final aktifCuzdanlar = cuzdanlar
        .where((w) => w.aktifMi && (w.tip == 'banka' || w.tip == 'nakit'))
        .toList();
    if (aktifCuzdanlar.isEmpty) return;
    String cuzdanId = aktifCuzdanlar.first.id;
    final tutarCtrl = TextEditingController(
      text: (t.guncelBakiyeKurus / 100).toStringAsFixed(2).replaceAll('.', ','),
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          title: const Text('Tahsilat Al'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: cuzdanId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Hedef Cüzdan'),
                  items: aktifCuzdanlar
                      .map(
                        (w) => DropdownMenuItem(
                          value: w.id,
                          child: Text(w.gorunenAd),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setStateDlg(() => cuzdanId = v);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: tutarCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Tutar (₺)'),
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
              child: const Text('Tahsil Et'),
            ),
          ],
        ),
      ),
    );
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    tutarCtrl.dispose();
    if (ok != true || kurus <= 0) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'tahsilatOlustur',
            mutasyonMu: true,
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tahakkukId': t.id,
              'cuzdanId': cuzdanId,
              'tutarKurus': kurus,
              'yontem': 'bankaHavale',
              'aciklama': 'Manuel tahsilat',
            },
          );
      ref.invalidate(finansOzetProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _openCuzdanEkle(BuildContext context, WidgetRef ref) async {
    final adCtrl = TextEditingController();
    final bakiyeCtrl = TextEditingController(text: '0,00');
    String tip = 'banka';
    String fonTuru = 'isletme';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          title: const Text('Yeni Cüzdan Ekle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: adCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Cüzdan Adı',
                    hintText: 'Örn: Ziraat Aidat Hesabı',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<String>(
                  initialValue: tip,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Tür'),
                  items: const [
                    DropdownMenuItem(value: 'banka', child: Text('Banka')),
                    DropdownMenuItem(value: 'nakit', child: Text('Nakit Kasa')),
                  ],
                  onChanged: (v) {
                    if (v != null) setStateDlg(() => tip = v);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<String>(
                  initialValue: fonTuru,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Fon'),
                  items: const [
                    DropdownMenuItem(value: 'isletme', child: Text('İşletme')),
                    DropdownMenuItem(
                      value: 'yedekAkce',
                      child: Text('Yedek Akçe'),
                    ),
                    DropdownMenuItem(
                      value: 'demirbas',
                      child: Text('Demirbaş'),
                    ),
                    DropdownMenuItem(
                      value: 'kidemTazminati',
                      child: Text('Kıdem Tazminatı'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setStateDlg(() => fonTuru = v);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: bakiyeCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Açılış Bakiyesi (₺)',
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
      ),
    );
    final ad = adCtrl.text.trim();
    final acilis = parseTLToKurus(bakiyeCtrl.text.trim()) ?? 0;
    adCtrl.dispose();
    bakiyeCtrl.dispose();
    if (ok != true || ad.isEmpty) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'cuzdanOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'gorunenAd': ad,
              'tip': tip,
              'tur': 'varlik',
              'fonTuru': fonTuru,
              'acilisBakiyeKurus': acilis,
            },
          );
      ref.invalidate(finansOzetProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _openHizliIslem(
    BuildContext context,
    WidgetRef ref,
    List<Cuzdan> cuzdanlar,
    bool giderMi,
  ) async {
    if (cuzdanlar.isEmpty) return;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _HizliGelirGiderSheet(
        yapiId: yapiId,
        cuzdanlar: cuzdanlar,
        giderMi: giderMi,
      ),
    );
    if (ok == true) ref.invalidate(finansOzetProvider(yapiId));
  }

  Future<void> _confirmTersKayit(
    BuildContext context,
    WidgetRef ref,
    Tahakkuk t,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('İptal Et (Düzeltme Kaydıyla)'),
        content: Text(
          '"${t.aciklama}" kaydı silinmez; ters kayıt ile kapatılır. Devam edilsin mi?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ters Kayıt Oluştur'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'tersKayitOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tahakkukId': t.id,
              'aciklama': 'Kullanıcı düzeltme / ters kayıt',
            },
          );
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
    final asyncOzet = ref.watch(finansOzetProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Finans & Kasa'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(finansOzetProvider(yapiId)),
          ),
        ],
      ),
      body: SafeArea(
        child: asyncOzet.when(
          loading: () => const AppLoadingSkeleton(itemCount: 4),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(finansOzetProvider(yapiId)),
          ),
          data: (ozet) => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(finansOzetProvider(yapiId));
              await ref.read(finansOzetProvider(yapiId).future);
            },
            child: ListView(
              padding: EdgeInsets.all(pad),
              children: [
                // Kasadaki Gerçek Para KPI Kartı
                Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kasadaki Gerçek Para (Nakit + Banka)',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          formatKurusTL(ozet.kasaBankaToplamKurus),
                          style: AppTypography.kpi(c.brandText),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            FilledButton.icon(
                              onPressed: () => _openHizliIslem(
                                context,
                                ref,
                                ozet.cuzdanlar,
                                true,
                              ),
                              icon: const Icon(Icons.remove_circle_outline),
                              label: const Text('Gider Kaydet ve Öde'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _openHizliIslem(
                                context,
                                ref,
                                ozet.cuzdanlar,
                                false,
                              ),
                              icon: const Icon(Icons.add_circle_outline),
                              label: const Text('Gelir Kaydet ve Tahsil Et'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _openBorcYaz(context, ref),
                              icon: const Icon(Icons.note_add_outlined),
                              label: const Text('Borç Yaz'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Cüzdanlar',
                      style: AppTypography.cardTitle(c.brandText),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _openCuzdanEkle(context, ref),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Cüzdan Ekle'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                for (final cuz in ozet.cuzdanlar) ...[
                  CuzdanKarti(cuzdan: cuz),
                  const SizedBox(height: AppSpacing.xs),
                ],
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Borç / Alacak Kayıtları',
                  style: AppTypography.cardTitle(c.brandText),
                ),
                const SizedBox(height: AppSpacing.xs),
                if (ozet.tahakkuklar.isEmpty)
                  const AppEmptyState(
                    title: 'Henüz finansal hareket yok.',
                    description:
                        'Yukarıdaki butonlarla ilk gider veya gelirinizi ekleyebilirsiniz.',
                    icon: Icons.receipt_long_outlined,
                  )
                else
                  for (final t in ozet.tahakkuklar) ...[
                    TahakkukKarti(
                      tahakkuk: t,
                      onTersKayit: () => _confirmTersKayit(context, ref, t),
                    ),
                    if (t.aktifMi && !t.tersKayitMi && t.guncelBakiyeKurus > 0)
                      Align(
                        alignment: Alignment.centerRight,
                        child: Wrap(
                          spacing: AppSpacing.xs,
                          children: [
                            if (t.faizGuncelBakiyeKurus > 0)
                              TextButton.icon(
                                onPressed: () =>
                                    _openFaizIndirimi(context, ref, t),
                                icon: const Icon(
                                  Icons.percent_outlined,
                                  size: 16,
                                ),
                                label: const Text('Faiz İndirimi'),
                              ),
                            TextButton.icon(
                              onPressed: () => _openKistelyevm(context, ref, t),
                              icon: const Icon(
                                Icons.calendar_today_outlined,
                                size: 16,
                              ),
                              label: const Text('Kıstelyevm'),
                            ),
                            TextButton.icon(
                              onPressed: () => _openTahsilatAl(
                                context,
                                ref,
                                ozet.cuzdanlar,
                                t,
                              ),
                              icon: const Icon(
                                Icons.payments_outlined,
                                size: 16,
                              ),
                              label: const Text('Tahsilat Al'),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                if (ozet.tahsilatlar.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Tahsilat / Ödeme Hareketleri',
                    style: AppTypography.cardTitle(c.brandText),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  for (final tsh in ozet.tahsilatlar) ...[
                    TahsilatKarti(tahsilat: tsh),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _openTahsilatDuzelt(context, ref, tsh),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Düzelt'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HizliGelirGiderSheet extends ConsumerStatefulWidget {
  const _HizliGelirGiderSheet({
    required this.yapiId,
    required this.cuzdanlar,
    required this.giderMi,
  });

  final String yapiId;
  final List<Cuzdan> cuzdanlar;
  final bool giderMi;

  @override
  ConsumerState<_HizliGelirGiderSheet> createState() =>
      _HizliGelirGiderSheetState();
}

class _HizliGelirGiderSheetState extends ConsumerState<_HizliGelirGiderSheet> {
  final _formKey = GlobalKey<FormState>();
  final _karsiTarafCtrl = TextEditingController();
  final _tutarCtrl = TextEditingController();
  final _aciklamaCtrl = TextEditingController();

  late String _cuzdanId;
  late String _idempotencyKey;
  bool _submitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _cuzdanId = widget.cuzdanlar.first.id;
    _idempotencyKey = ref.read(apiClientProvider).generateIdempotencyKey();
  }

  @override
  void dispose() {
    _karsiTarafCtrl.dispose();
    _tutarCtrl.dispose();
    _aciklamaCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    final kurus = parseTLToKurus(_tutarCtrl.text.trim()) ?? 0;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            widget.giderMi ? 'giderKaydetVeOde' : 'gelirKaydetVeTahsilEt',
            mutasyonMu: true,
            idempotencyKey: _idempotencyKey,
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'karsiTarafAdi': _karsiTarafCtrl.text.trim(),
              'kategoriKodu': widget.giderMi ? 'diger_gider' : 'diger_gelir',
              'tutarKurus': kurus,
              'cuzdanId': _cuzdanId,
              'yontem': 'bankaHavale',
              'aciklama': _aciklamaCtrl.text.trim(),
            },
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorText = e.userMessage);
    } catch (e, st) {
      debugPrint('Finans hızlı işlem hatası: $e\n$st');
      if (mounted) setState(() => _errorText = 'İşlem kaydedilemedi: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.giderMi
                    ? 'Gider Kaydet ve Öde'
                    : 'Gelir Kaydet ve Tahsil Et',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _karsiTarafCtrl,
                decoration: InputDecoration(
                  labelText: widget.giderMi ? 'Tedarikçi / Kime' : 'Kimden',
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                validator: (v) => (v != null && v.trim().length >= 2)
                    ? null
                    : 'En az 2 karakter girin.',
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _tutarCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Tutar (₺)',
                  hintText: '1.250,00',
                  prefixIcon: Icon(Icons.payments_outlined),
                ),
                validator: (v) => AppValidators.isValidTutarTL(v ?? '')
                    ? null
                    : 'Pozitif tutar girin.',
              ),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<String>(
                initialValue: _cuzdanId,
                decoration: const InputDecoration(
                  labelText: 'Cüzdan',
                  prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                ),
                items: [
                  for (final cuz in widget.cuzdanlar)
                    DropdownMenuItem<String>(
                      value: cuz.id,
                      child: Text(cuz.gorunenAd),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _cuzdanId = v);
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _aciklamaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Açıklama (Opsiyonel)',
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: c.dangerContainer,
                    borderRadius: AppRadius.controlBorder,
                  ),
                  child: Text(
                    _errorText!,
                    style: TextStyle(color: c.dangerText),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: Text(_submitting ? 'Kaydediliyor...' : 'Kaydet'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
