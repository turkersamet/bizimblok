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
import '../../../core/widgets/rol_bilgi_bandi.dart';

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

  Future<void> _openFizikiTeslimDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final secimler = <String, bool>{
      'Karar Defteri': true,
      'İşletme Defteri': true,
      'Apartman / Site Kaşesi': false,
      'Yedek Anahtarlar': false,
      'Banka Token / Şifre Zarfı': false,
      'Islak İmzalı Sözleşme / Faturalar': false,
    };
    final notCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Fiziki Belge & Anahtar Teslimi'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final k in secimler.keys)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: secimler[k],
                    onChanged: (v) => setD(() => secimler[k] = v ?? false),
                    title: Text(k),
                  ),
                TextField(
                  controller: notCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Ek Not (Opsiyonel)',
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
        ),
      ),
    );
    final kalemler = secimler.entries
        .where((e) => e.value)
        .map((e) => e.key)
        .toList();
    final not = notCtrl.text.trim();
    notCtrl.dispose();
    if (ok != true || !context.mounted) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'eskiYoneticiFizikiTeslimKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'teslimKalemleri': kalemler,
              if (not.isNotEmpty) 'not': not,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${kalemler.length} fiziki teslim kalemi denetim kaydına işlendi.',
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

  Future<void> _bildirimleriKapat(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'eskiYoneticiBildirimKapat',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Eski görev bildirimleri kapatıldı (${res['temizlenenCihazSayisi'] ?? 0} cihaz).',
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

  Future<void> _showDevirQrOzeti(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'devirTeslimQrOzeti',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Devir-Teslim QR Doğrulama'),
          content: Text(
            'Doğrulama Kodu: ${res['dogrulamaKodu']}\n'
            'Kasa+Banka: ${formatKurusTL((res['kasaBankaKurus'] as num?)?.toInt() ?? 0)}\n'
            'Açık Alacak: ${formatKurusTL((res['acikAlacakKurus'] as num?)?.toInt() ?? 0)}\n'
            'Açık Dava: ${res['acikDavaSayisi'] ?? 0}',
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
  }

  Future<void> _openIbraPaketi(BuildContext context, WidgetRef ref) async {
    try {
      final now = DateTime.now().toUtc();
      final bas = now.subtract(const Duration(days: 365)).toIso8601String();
      final bit = now.toIso8601String();
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'eskiYoneticiIbraPaketi',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'baslangic': bas,
              'bitis': bit,
            },
          );
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('İbra & Savunma Paketi'),
          content: Text(
            'Tahakkuk: ${res['tahakkukSayisi'] ?? 0}\n'
            'Tahsilat: ${formatKurusTL((res['tahsilatToplamKurus'] as num?)?.toInt() ?? 0)}\n'
            'Devredilen Açık Dava: ${res['devredilenAcikDavaSayisi'] ?? 0}\n'
            'Karar: ${res['kararSayisi'] ?? 0}\n'
            'Maskeli Denetim Kaydı: ${res['maskeliDenetimSayisi'] ?? 0}',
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
  }

  Future<void> _openTedarikciDekontDogrula(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tedarikçi Dekont Doğrula'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Firma / Fatura Ara'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ara'),
          ),
        ],
      ),
    );
    final q = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || q.isEmpty) return;
    try {
      final now = DateTime.now().toUtc();
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'eskiYoneticiTedarikciDekontDogrula',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'arama': q,
              'baslangic': now
                  .subtract(const Duration(days: 730))
                  .toIso8601String(),
              'bitis': now.toIso8601String(),
            },
          );
      final adet = ((res['items'] as List?) ?? const []).length;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$adet eşleşen gider/ödeme kaydı bulundu.')),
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

  Future<void> _iletisimTemizleOnay(BuildContext context, WidgetRef ref) async {
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'eskiYoneticiIletisimTemizleOnay',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'not': 'Kişisel e-posta ve telefon aktif kayıtlardan çıkarıldı.',
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('İletişim çıkarım onayı kaydedildi.')),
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

  Future<void> _openDonemArsivi(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'eskiYoneticiDonemOzeti',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      if (!context.mounted) return;
      final coolingOff = res['coolingOffUyarisi'] == true;
      final tahakkuklar = ((res['tahakkukOzet'] as List?) ?? const [])
          .cast<Map<String, dynamic>>();
      final denetimler = ((res['denetimOzet'] as List?) ?? const [])
          .cast<Map<String, dynamic>>();

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Salt-Okunur Görev Dönemi Arşivi'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Canlı kasa/banka bakiyesi, güncel avans havuzu ve yeni sakin '
                  'verileri bu görünümde gösterilmez. Yalnızca kendi görev '
                  'döneminize [baslangic, bitis) ait kayıtlar listelenir.',
                  style: TextStyle(color: ctx.appColors.secondaryText),
                ),
                if (coolingOff) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Cooling-off Uyarısı: Denetçi rolünüz olsa da kendi eski '
                    'yöneticilik döneminizi denetleyemezsiniz.',
                    style: TextStyle(color: ctx.appColors.warningText),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Tahakkuk: ${res['tahakkukAdet'] ?? 0} · '
                  'Tahsilat: ${res['tahsilatAdet'] ?? 0} · '
                  'Dava: ${res['davaAdet'] ?? 0} · '
                  'Denetim İzi: ${res['denetimAdet'] ?? 0}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (tahakkuklar.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const Text(
                    'Dönem Tahakkukları (son 25)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  for (final t in tahakkuklar.take(10))
                    Text(
                      '• ${t['aciklama'] ?? ''} '
                      '(${t['acikMi'] == true ? 'Açık' : 'Kapalı'})',
                    ),
                ],
                if (denetimler.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const Text(
                    'Maskeli Denetim İzi (son 25)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  for (final d in denetimler.take(10))
                    Text(
                      '• ${d['islemTipi'] ?? ''} (${d['koleksiyon'] ?? ''})',
                    ),
                ],
              ],
            ),
          ),
          actions: [
            FilledButton(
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
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.appColors;
    final asyncList = ref.watch(devirTeslimProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Devir-Teslim Tutanakları'),
        actions: [
          IconButton(
            tooltip: 'Görev Dönemi Arşivi (Salt-Okunur)',
            icon: const Icon(Icons.history_edu_outlined),
            onPressed: () => _openDonemArsivi(context, ref),
          ),
          PopupMenuButton<String>(
            tooltip: 'Devir işlemleri',
            onSelected: (value) {
              if (value == 'fiziki') {
                _openFizikiTeslimDialog(context, ref);
              } else if (value == 'bildirim') {
                _bildirimleriKapat(context, ref);
              } else if (value == 'ibra') {
                _openIbraPaketi(context, ref);
              } else if (value == 'tedarikci_dekont') {
                _openTedarikciDekontDogrula(context, ref);
              } else if (value == 'iletisim_temizle') {
                _iletisimTemizleOnay(context, ref);
              } else if (value == 'qr_ozet') {
                _showDevirQrOzeti(context, ref);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem<String>(
                value: 'qr_ozet',
                child: Text('Devir QR Doğrulama Özeti'),
              ),
              PopupMenuItem<String>(
                value: 'ibra',
                child: Text('İbra & Savunma Paketi'),
              ),
              PopupMenuItem<String>(
                value: 'tedarikci_dekont',
                child: Text('Tedarikçi Dekont Doğrula'),
              ),
              PopupMenuItem<String>(
                value: 'iletisim_temizle',
                child: Text('Kişisel İletişim Çıkarım Onayı'),
              ),
              PopupMenuItem<String>(
                value: 'fiziki',
                child: Text('Fiziki Belge / Anahtar Teslimi'),
              ),
              PopupMenuItem<String>(
                value: 'bildirim',
                child: Text('Eski Görev Bildirimlerini Kapat'),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(pad, AppSpacing.xs, pad, 0),
              child: RolBilgiBandi.eskiYonetici(
                donemMetni: 'Devir-Teslim & Dönem Arşivi',
              ),
            ),
            Expanded(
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
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (_, i) {
                      final t = list[i];
                      final durum = (t['durum'] as String?) ?? 'onayBekliyor';
                      final ozet =
                          (t['cuzdan_bakiyeleri_ozet_kurus'] as List?) ??
                          const [];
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
                                    dt != null
                                        ? formatTarihSaatTR(dt)
                                        : 'Tutanak',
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
                                      onPressed: () =>
                                          _karar(context, ref, t, false),
                                      child: const Text('İtiraz Et'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          _karar(context, ref, t, true),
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
          ],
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
