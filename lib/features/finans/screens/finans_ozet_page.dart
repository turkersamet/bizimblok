import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_state_views.dart';
import '../../../core/widgets/otomatik_surec_takvim_karti.dart';
import '../../../core/widgets/yumusak_karar_alani.dart';
import '../models/finans_models.dart';
import '../widgets/bakiye_hero_karti.dart';
import '../widgets/finans_kartlari.dart';
import '../widgets/komuta_grafik_kartlari.dart';

final yapiKomutaOzetiProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, yapiId) async {
      return ref
          .read(apiClientProvider)
          .callRpc(
            'yapiKomutaOzeti',
            body: <String, dynamic>{'yapiId': yapiId},
          );
    });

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
      final rawSitePayi = (res['sitePayiBorclari'] as List?) ?? const [];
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
        sitePayiBorclari: rawSitePayi
            .whereType<Map<String, dynamic>>()
            .map(Tahakkuk.fromSnakeJson)
            .toList(growable: false),
      );
    });

/// `/yapi/:yapiId/finans` — Kasadaki Gerçek Para (`Nakit + Banka`),
/// tek akış "Gider Kaydet ve Öde" / "Gelir Kaydet ve Tahsil Et" ve
/// "Düzelt / Geri Al" (ters kayıt) ekranı.
class FinansOzetPage extends ConsumerWidget {
  const FinansOzetPage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _openButceDisiGelir(BuildContext context, WidgetRef ref) async {
    String sinif = 'ortakAlanKira';
    final tutarCtrl = TextEditingController();
    final acikCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Bütçe Dışı Gelir Kaydet'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: sinif,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Gelir Sınıfı'),
                items: const [
                  DropdownMenuItem(
                    value: 'faizMevduat',
                    child: Text('Faiz / Mevduat'),
                  ),
                  DropdownMenuItem(
                    value: 'ortakAlanKira',
                    child: Text('Ortak Alan Kirası'),
                  ),
                  DropdownMenuItem(
                    value: 'sigortaTazminat',
                    child: Text('Sigorta Tazminatı'),
                  ),
                  DropdownMenuItem(
                    value: 'hurdaSatis',
                    child: Text('Hurda / Atık Satışı'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => sinif = v);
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
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: acikCtrl,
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
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    final acik = acikCtrl.text.trim();
    tutarCtrl.dispose();
    acikCtrl.dispose();
    if (ok != true || kurus <= 0 || acik.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'butceDisiGelirKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'sinif': sinif,
              'tutarKurus': kurus,
              'aciklama': acik,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bütçe dışı gelir kaydedildi.')),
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

  Future<void> _openMuteselsilBildirim(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final bolumCtrl = TextEditingController();
    final notCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Müteselsil Bildirim (Malik+Kiracı)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: bolumCtrl,
              decoration: const InputDecoration(labelText: 'Bölüm / Daire No'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: notCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Bildirim Metni'),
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
            child: const Text('Gönder'),
          ),
        ],
      ),
    );
    final bolum = bolumCtrl.text.trim();
    final notM = notCtrl.text.trim();
    bolumCtrl.dispose();
    notCtrl.dispose();
    if (ok != true || bolum.isEmpty || notM.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'muteselsilBildirimOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'bolumBilgisi': bolum,
              'not': notM,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Eşzamanlı müteselsil bildirim kaydedildi.'),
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

  Future<void> _openGiderPaylastir(BuildContext context, WidgetRef ref) async {
    final acikCtrl = TextEditingController();
    final tutarCtrl = TextEditingController();
    final blokCtrl = TextEditingController(text: '2');
    final kararCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gider Bağla & Bloklara Paylaştır'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: acikCtrl,
                decoration: const InputDecoration(
                  labelText: 'Gider Açıklaması',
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
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: blokCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Blok Sayısı'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: kararCtrl,
                decoration: const InputDecoration(
                  labelText: 'Karar No / Talep ID (Opsiyonel)',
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
            child: const Text('Paylaştır'),
          ),
        ],
      ),
    );
    final acik = acikCtrl.text.trim();
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    final blok = (int.tryParse(blokCtrl.text.trim()) ?? 1).clamp(1, 50);
    final karar = kararCtrl.text.trim();
    acikCtrl.dispose();
    tutarCtrl.dispose();
    blokCtrl.dispose();
    kararCtrl.dispose();
    if (ok != true || acik.isEmpty || kurus <= 0) return;
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'giderBaglaVePaylastir',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'aciklama': acik,
              'tutarKurus': kurus,
              'blokSayisi': blok,
              'kararNo': karar.isEmpty ? null : karar,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${res['blokSayisi']} bloğa paylaştırıldı: ${res['blokPaylariKurus']}',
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

  Future<void> _openTedarikciIade(BuildContext context, WidgetRef ref) async {
    final firmaCtrl = TextEditingController();
    final tutarCtrl = TextEditingController();
    final gerekceCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tedarikçi İade / Ters Tahakkuk'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: firmaCtrl,
              decoration: const InputDecoration(labelText: 'Tedarikçi Adı'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: tutarCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'İade Tutarı (₺)'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: gerekceCtrl,
              decoration: const InputDecoration(labelText: 'Gerekçe'),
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
    final firma = firmaCtrl.text.trim();
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    final gerekce = gerekceCtrl.text.trim();
    firmaCtrl.dispose();
    tutarCtrl.dispose();
    gerekceCtrl.dispose();
    if (ok != true || firma.isEmpty || kurus <= 0) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'tedarikciIadeTersTahakkuk',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tedarikciAdi': firma,
              'tutarKurus': kurus,
              'gerekce': gerekce.isEmpty ? null : gerekce,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tedarikçi iade ters tahakkuku kaydedildi.'),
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

  Future<void> _openFifoOnizleme(BuildContext context, WidgetRef ref) async {
    final tutarCtrl = TextEditingController();
    String mod = 'fifo';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('FIFO / Faiz Tahsilat Önizleme'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: tutarCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Tutar (₺)'),
              ),
              const SizedBox(height: AppSpacing.xs),
              DropdownButtonFormField<String>(
                initialValue: mod,
                decoration: const InputDecoration(labelText: 'Dağıtım Sırası'),
                items: const [
                  DropdownMenuItem(
                    value: 'fifo',
                    child: Text('En Eski Vade (FIFO)'),
                  ),
                  DropdownMenuItem(
                    value: 'faizOncelikli',
                    child: Text('Yüksek Faiz Öncelikli'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => mod = v);
                },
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
              child: const Text('Önizle'),
            ),
          ],
        ),
      ),
    );
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    tutarCtrl.dispose();
    if (ok != true || kurus <= 0) return;
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'tahsilatDagitimOnizle',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'hedefId': '',
              'tutarKurus': kurus,
              'siraModu': mod,
            },
          );
      final adet = ((res['dagitilan'] as List?) ?? const []).length;
      final avans = (res['avansKalanKurus'] as num?)?.toInt() ?? 0;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$adet borca dağıtılır · Avans kalan: ${formatKurusTL(avans)}',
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

  Future<void> _openBankaAkilliOneri(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final aciklamaCtrl = TextEditingController();
    final tutarCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Akıllı Banka Eşleştirme Önerisi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: aciklamaCtrl,
              decoration: const InputDecoration(labelText: 'Banka Açıklaması'),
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
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Öner'),
          ),
        ],
      ),
    );
    final acik = aciklamaCtrl.text.trim();
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    aciklamaCtrl.dispose();
    tutarCtrl.dispose();
    if (ok != true) return;
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'bankaAkilliEslestirmeOner',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'aciklama': acik,
              'tutarKurus': kurus,
            },
          );
      final adet = ((res['items'] as List?) ?? const []).length;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$adet akıllı eşleştirme önerisi bulundu.')),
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

  Future<void> _openTedarikciSozlesme(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final firmaCtrl = TextEditingController();
    final isCtrl = TextEditingController();
    final tutarCtrl = TextEditingController();
    final stopajCtrl = TextEditingController(text: '0');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tedarikçi Sözleşme / Stopaj'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: firmaCtrl,
              decoration: const InputDecoration(labelText: 'Firma Adı'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: isCtrl,
              decoration: const InputDecoration(labelText: 'İş Tanımı'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: tutarCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Toplam Bedel (₺)'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: stopajCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Stopaj (%)'),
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
    final firma = firmaCtrl.text.trim();
    final isT = isCtrl.text.trim();
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    final stopaj = double.tryParse(stopajCtrl.text.trim()) ?? 0;
    firmaCtrl.dispose();
    isCtrl.dispose();
    tutarCtrl.dispose();
    stopajCtrl.dispose();
    if (ok != true || firma.isEmpty || kurus <= 0) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'tedarikciSozlesmeKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'firmaAdi': firma,
              'isTanimi': isT,
              'toplamTutarKurus': kurus,
              'stopajOrani': stopaj,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tedarikçi sözleşmesi kaydedildi.')),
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

  Future<void> _showBelgeYenileme(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'belgeYenilemeUyarilari',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Belge: ${res['toplamBelge'] ?? 0} · 30g sözleşme: ${res['yaklasanSozlesme30Gun'] ?? 0} · 7g: ${res['yaklasanSozlesme7Gun'] ?? 0}',
          ),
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

  Future<void> _openEkButce(BuildContext context, WidgetRef ref) async {
    final kararCtrl = TextEditingController();
    final tutarCtrl = TextEditingController();
    final gerekceCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ek Bütçe / Yedek Akçe'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: kararCtrl,
              decoration: const InputDecoration(labelText: 'Karar No'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: tutarCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Tutar (₺)'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: gerekceCtrl,
              decoration: const InputDecoration(labelText: 'Gerekçe'),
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
    final karar = kararCtrl.text.trim();
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    final gerekce = gerekceCtrl.text.trim();
    kararCtrl.dispose();
    tutarCtrl.dispose();
    gerekceCtrl.dispose();
    if (ok != true || kurus <= 0 || gerekce.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'ekButceKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'kararNo': karar,
              'tutarKurus': kurus,
              'gerekce': gerekce,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ek bütçe kaydı oluşturuldu.')),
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

  Future<void> _showFonAyrimOzeti(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc('fonAyrimOzeti', body: <String, dynamic>{'yapiId': yapiId});
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Fon Ayrımı Özeti'),
          content: Text(
            'İşletme: ${formatKurusTL((res['isletmeKurus'] as num?)?.toInt() ?? 0)}\n'
            'Yedek Akçe: ${formatKurusTL((res['yedekAkceKurus'] as num?)?.toInt() ?? 0)}\n'
            'Demirbaş / Yatırım: ${formatKurusTL((res['demirbasKurus'] as num?)?.toInt() ?? 0)}\n'
            'Kıdem Tazminatı: ${formatKurusTL((res['kidemTazminatiKurus'] as num?)?.toInt() ?? 0)}',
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

  Future<void> _showGecikmisFaturalar(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'gecikmisTedarikciFaturalari',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gecikmiş: ${res['gecikmisAdet'] ?? 0} (${formatKurusTL((res['gecikmisTutarKurus'] as num?)?.toInt() ?? 0)}) · '
            '7 gün içinde: ${res['yaklasan7GunAdet'] ?? 0}',
          ),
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

  Future<void> _showResmiIncelemePaketi(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final now = DateTime.now();
    final bas = now
        .subtract(const Duration(days: 365))
        .toIso8601String()
        .split('T')
        .first;
    final bit = now.toIso8601String().split('T').first;
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'resmiIncelemePaketi',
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
          title: const Text('Resmi İnceleme Paketi (Son 1 Yıl)'),
          content: Text(
            'Tahakkuk: ${res['tahakkukSayisi'] ?? 0}\n'
            'Tahsilat: ${res['tahsilatSayisi'] ?? 0}\n'
            'Karar: ${res['kararSayisi'] ?? 0}\n'
            'Belge: ${res['belgeSayisi'] ?? 0}\n'
            'Denetim Kaydı: ${res['denetimSayisi'] ?? 0}',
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

  Future<void> _openPersonelIzin(BuildContext context, WidgetRef ref) async {
    final adCtrl = TextEditingController();
    String tur = 'yillikIzin';
    final tutarCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Personel İzin / Kıdem Notu'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: adCtrl,
                decoration: const InputDecoration(labelText: 'Personel Adı'),
              ),
              const SizedBox(height: AppSpacing.xs),
              DropdownButtonFormField<String>(
                initialValue: tur,
                decoration: const InputDecoration(labelText: 'Tür'),
                items: const [
                  DropdownMenuItem(
                    value: 'yillikIzin',
                    child: Text('Yıllık İzin'),
                  ),
                  DropdownMenuItem(value: 'rapor', child: Text('Rapor')),
                  DropdownMenuItem(
                    value: 'bayramMesai',
                    child: Text('Bayram Mesai'),
                  ),
                  DropdownMenuItem(
                    value: 'kidemKarsilik',
                    child: Text('Kıdem Karşılığı'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => tur = v);
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: tutarCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Tutar (₺, Opsiyonel)',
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
    final ad = adCtrl.text.trim();
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    adCtrl.dispose();
    tutarCtrl.dispose();
    if (ok != true || ad.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'personelIzinKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'personelAdi': ad,
              'tur': tur,
              'baslangic': DateTime.now().toIso8601String().split('T').first,
              'tutarKurus': kurus,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Personel kaydı oluşturuldu.')),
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

  Future<void> _openProjeTaksit(BuildContext context, WidgetRef ref) async {
    final adCtrl = TextEditingController();
    final tutarCtrl = TextEditingController();
    final taksitCtrl = TextEditingController(text: '12');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Taksitli Proje Planı'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: adCtrl,
              decoration: const InputDecoration(labelText: 'Proje Adı'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: tutarCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Toplam Tutar (₺)'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: taksitCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Taksit Sayısı'),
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
            child: const Text('Planla'),
          ),
        ],
      ),
    );
    final ad = adCtrl.text.trim();
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    final taksit = (int.tryParse(taksitCtrl.text.trim()) ?? 12).clamp(2, 60);
    adCtrl.dispose();
    tutarCtrl.dispose();
    taksitCtrl.dispose();
    if (ok != true || ad.isEmpty || kurus <= 0) return;
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'projeTaksitPlaniOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'projeAdi': ad,
              'toplamTutarKurus': kurus,
              'taksitSayisi': taksit,
              'baslangicTarihi': DateTime.now()
                  .toIso8601String()
                  .split('T')
                  .first,
            },
          );
      final aylik = (res['aylikYaklasikTaksitKurus'] as num?)?.toInt() ?? 0;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Plan kaydedildi. Aylık yaklaşık: ${formatKurusTL(aylik)}',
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

  Future<void> _openZamliButce(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController(text: '25');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Geçen Yıldan Zamlı Bütçe'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Artış Oranı (%)'),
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
    final oran = double.tryParse(ctrl.text.trim().replaceAll(',', '.')) ?? 0;
    ctrl.dispose();
    if (ok != true) return;
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'butceGecenYildanKopyala',
            body: <String, dynamic>{'yapiId': yapiId, 'artisYuzde': oran},
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${res['guncellenenKalem'] ?? 0} bütçe kalemi güncellendi.',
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

  Future<void> _openYaslandirma(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'gecikmisBorclularOnceliklendir',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Gecikmiş Borç Yaşlandırma'),
          content: Text(
            'Toplam Gecikmiş Kayıt: ${res['gecikmisAdet'] ?? 0}\n'
            '1–30 gün: ${formatKurusTL((res['gun1_30Kurus'] as num?)?.toInt() ?? 0)}\n'
            '31–60 gün: ${formatKurusTL((res['gun31_60Kurus'] as num?)?.toInt() ?? 0)}\n'
            '61–90 gün: ${formatKurusTL((res['gun61_90Kurus'] as num?)?.toInt() ?? 0)}\n'
            '90+ gün: ${formatKurusTL((res['gun90UstuKurus'] as num?)?.toInt() ?? 0)}',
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

  Future<void> _openMukerrerKontrol(BuildContext context, WidgetRef ref) async {
    final firmaCtrl = TextEditingController();
    final tutarCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mükerrer Fatura Kontrolü'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: firmaCtrl,
              decoration: const InputDecoration(labelText: 'Tedarikçi Adı'),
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
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kontrol Et'),
          ),
        ],
      ),
    );
    final firma = firmaCtrl.text.trim();
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    firmaCtrl.dispose();
    tutarCtrl.dispose();
    if (ok != true || firma.isEmpty || kurus <= 0) return;
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'tedarikciFaturaMukerrerKontrol',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'hedefAdi': firma,
              'tutarKurus': kurus,
            },
          );
      final varMi = res['mukerrerVarMi'] == true;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              varMi
                  ? 'Uyarı: ${res['eslesenAdet']} adet benzer fatura bulundu!'
                  : 'Mükerrer fatura bulunmadı.',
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

  Future<void> _openButceAnaliz(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'butceAnalizVeNakitAkisi',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      final kasa = (res['kasaBankaKurus'] as num?)?.toInt() ?? 0;
      final gelir = (res['ucAyBeklenenTahsilatKurus'] as num?)?.toInt() ?? 0;
      final gider = (res['ucAyBeklenenOdemeKurus'] as num?)?.toInt() ?? 0;
      final net = (res['ucAyNetFarkKurus'] as num?)?.toInt() ?? 0;
      final risk = res['nakitRiskiVarMi'] == true;
      final kalemler = (res['kalemler'] as List?) ?? const [];
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Bütçe Analiz & 3 Aylık Nakit'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Kasa + Banka: ${formatKurusTL(kasa)}'),
                Text('3 Ay Beklenen Tahsilat: ${formatKurusTL(gelir)}'),
                Text('3 Ay Beklenen Ödeme: ${formatKurusTL(gider)}'),
                Text('Net Projeksiyon: ${formatKurusTL(net)}'),
                Text(
                  risk
                      ? 'Uyarı: Önümüzdeki 3 ayda nakit açığı riski var!'
                      : 'Nakit akışı dengeli görünüyor.',
                ),
                Text(
                  'Arşivlenmiş bütçe sürümü: ${res['eskiSurumSayisi'] ?? 0}',
                ),
                const Divider(),
                if (kalemler.isEmpty)
                  const Text('Tanımlı alt bütçe kalemi yok.')
                else
                  ...kalemler.whereType<Map<String, dynamic>>().map(
                    (k) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '${k['kategori']}: %${k['oranYuzde']} (${k['uyari']})',
                      ),
                    ),
                  ),
              ],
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
  }

  Future<void> _openOdemeTaahhut(BuildContext context, WidgetRef ref) async {
    final muhatapCtrl = TextEditingController();
    final tutarCtrl = TextEditingController();
    final taksitCtrl = TextEditingController(text: '3');
    final aciklamaCtrl = TextEditingController();
    String ihtarYontemi = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Ödeme Taahhüdü & İhtar'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: muhatapCtrl,
                  decoration: const InputDecoration(labelText: 'Muhatap'),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: tutarCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Toplam (₺)'),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: taksitCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Taksit Sayısı'),
                ),
                const SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<String>(
                  initialValue: ihtarYontemi,
                  decoration: const InputDecoration(labelText: 'İhtar Yöntemi'),
                  items: const [
                    DropdownMenuItem(value: '', child: Text('İhtar Yok')),
                    DropdownMenuItem(value: 'noter', child: Text('Noter')),
                    DropdownMenuItem(
                      value: 'iadeliTaahhutlu',
                      child: Text('İadeli Taahhütlü'),
                    ),
                    DropdownMenuItem(
                      value: 'eTebligat',
                      child: Text('e-Tebligat'),
                    ),
                    DropdownMenuItem(
                      value: 'eldenImza',
                      child: Text('Elden İmza'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDlg(() => ihtarYontemi = v);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: aciklamaCtrl,
                  decoration: const InputDecoration(labelText: 'Not'),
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
    final muhatap = muhatapCtrl.text.trim();
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    final taksit = (int.tryParse(taksitCtrl.text.trim()) ?? 1).clamp(1, 60);
    final aciklama = aciklamaCtrl.text.trim();
    muhatapCtrl.dispose();
    tutarCtrl.dispose();
    taksitCtrl.dispose();
    aciklamaCtrl.dispose();
    if (ok != true || muhatap.isEmpty || kurus <= 0) return;
    final bugun = DateTime.now().toIso8601String().split('T').first;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'odemeTaahhuduKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'muhatapAdi': muhatap,
              'toplamTutarKurus': kurus,
              'taksitSayisi': taksit,
              'baslangicTarihi': bugun,
              'ihtarTarihi': ihtarYontemi.isEmpty ? null : bugun,
              'ihtarYontemi': ihtarYontemi.isEmpty ? null : ihtarYontemi,
              'aciklama': aciklama.isEmpty ? null : aciklama,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ödeme taahhüdü kaydedildi.')),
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

  Future<void> _openTedarikciTeklif(BuildContext context, WidgetRef ref) async {
    final isCtrl = TextEditingController();
    final firmaCtrl = TextEditingController();
    final tutarCtrl = TextEditingController();
    final gerekceCtrl = TextEditingController();
    var secildi = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Tedarikçi Teklifi Ekle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: isCtrl,
                  decoration: const InputDecoration(
                    labelText: 'İş / Proje Adı',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: firmaCtrl,
                  decoration: const InputDecoration(labelText: 'Firma Adı'),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: tutarCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Teklif (₺)'),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: gerekceCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Seçim Gerekçesi',
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Seçilen teklif'),
                  value: secildi,
                  onChanged: (v) => setDlg(() => secildi = v == true),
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
    final isBasligi = isCtrl.text.trim();
    final firma = firmaCtrl.text.trim();
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    final gerekce = gerekceCtrl.text.trim();
    isCtrl.dispose();
    firmaCtrl.dispose();
    tutarCtrl.dispose();
    gerekceCtrl.dispose();
    if (ok != true || isBasligi.isEmpty || firma.isEmpty || kurus <= 0) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'tedarikciTeklifKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'isBasligi': isBasligi,
              'firmaAdi': firma,
              'tutarKurus': kurus,
              'secildiMi': secildi,
              'gerekce': gerekce.isEmpty ? null : gerekce,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tedarikçi teklifi arşivlendi.')),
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

  Future<void> _openKasaMutabakat(BuildContext context, WidgetRef ref) async {
    final ozet = ref.read(finansOzetProvider(yapiId)).value;
    final cuzdanlar = ozet?.cuzdanlar ?? const <Cuzdan>[];
    if (cuzdanlar.isEmpty) return;
    var seciliId = cuzdanlar.first.id;
    final fizikiCtrl = TextEditingController();
    final notCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Ay Sonu Kasa Mutabakatı'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: seciliId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Cüzdan'),
                  items: cuzdanlar
                      .map(
                        (cz) => DropdownMenuItem(
                          value: cz.id,
                          child: Text(cz.gorunenAd),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => seciliId = v);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: fizikiCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Fiziki / Ekstre Bakiye (₺)',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: notCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Mutabakat Notu',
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
    final fiziki = parseTLToKurus(fizikiCtrl.text.trim());
    final notMetni = notCtrl.text.trim();
    fizikiCtrl.dispose();
    notCtrl.dispose();
    if (ok != true || fiziki == null) return;
    final now = DateTime.now();
    final donem = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'kasaMutabakatKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'cuzdanId': seciliId,
              'donemKodu': donem,
              'fizikiBakiyeKurus': fiziki,
              'notMetni': notMetni.isEmpty ? null : notMetni,
            },
          );
      final fark = (res['farkKurus'] as num?)?.toInt() ?? 0;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Mutabakat kaydedildi. Fark: ${formatKurusTL(fark)}'),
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
      final res = await ref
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
      ref.invalidate(yapiKomutaOzetiProvider(yapiId));
      if (context.mounted) {
        final faiz = (res['faizdenDusenKurus'] as num?)?.toInt() ?? 0;
        final temerrut = (res['temerruttenDusenKurus'] as num?)?.toInt() ?? 0;
        final anapara = (res['anaparadanDusenKurus'] as num?)?.toInt() ?? 0;
        final avans = (res['avansaAktarilanKurus'] as num?)?.toInt() ?? 0;
        final parcalar = <String>[
          if (faiz > 0) 'Faiz: ${formatKurusTL(faiz)}',
          if (temerrut > 0) 'Temerrüt: ${formatKurusTL(temerrut)}',
          if (anapara > 0) 'Anapara: ${formatKurusTL(anapara)}',
          if (avans > 0) 'Avansa Aktarılan: ${formatKurusTL(avans)}',
        ];
        final ozet = parcalar.isEmpty
            ? 'Tahsilat kaydedildi.'
            : 'Tahsilat kaydedildi (${parcalar.join(', ')})';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ozet)));
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _openTopluBorclandirma(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final tutarCtrl = TextEditingController();
    final aciklamaCtrl = TextEditingController(text: 'Aylık Toplu Aidat');
    String kategoriKodu = 'aidat';
    DateTime sonOdeme = DateTime.now().add(const Duration(days: 15));

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          title: const Text('Toplu Aidat / Borçlandırma'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Toplam tutar tüm aktif bölümlere Largest Remainder ile eşit dağıtılır.',
                  style: AppTypography.meta(ctx.appColors.secondaryText),
                ),
                const SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<String>(
                  initialValue: kategoriKodu,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: const [
                    DropdownMenuItem(value: 'aidat', child: Text('Aidat')),
                    DropdownMenuItem(
                      value: 'yakit_avansi',
                      child: Text('Yakıt Avansı'),
                    ),
                    DropdownMenuItem(
                      value: 'demirbas',
                      child: Text('Demirbaş / Yatırım'),
                    ),
                    DropdownMenuItem(
                      value: 'ek_butce',
                      child: Text('Ek Bütçe'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setStateDlg(() => kategoriKodu = v);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: tutarCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Toplam Tutar (TL)',
                    hintText: '12.000,00',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: aciklamaCtrl,
                  decoration: const InputDecoration(labelText: 'Açıklama'),
                ),
                const SizedBox(height: AppSpacing.xs),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Son Ödeme Tarihi'),
                  subtitle: Text(
                    '${sonOdeme.day.toString().padLeft(2, '0')}.${sonOdeme.month.toString().padLeft(2, '0')}.${sonOdeme.year}',
                  ),
                  trailing: const Icon(Icons.calendar_today_outlined, size: 18),
                  onTap: () async {
                    final secilen = await showDatePicker(
                      context: ctx,
                      initialDate: sonOdeme,
                      firstDate: DateTime.now().subtract(
                        const Duration(days: 30),
                      ),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (secilen != null) {
                      setStateDlg(() => sonOdeme = secilen);
                    }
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
              child: const Text('Borçlandır'),
            ),
          ],
        ),
      ),
    );

    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    final aciklama = aciklamaCtrl.text.trim();
    tutarCtrl.dispose();
    aciklamaCtrl.dispose();
    if (ok != true || kurus <= 0 || aciklama.isEmpty) return;

    final sonOdemeIso =
        '${sonOdeme.year}-${sonOdeme.month.toString().padLeft(2, '0')}-${sonOdeme.day.toString().padLeft(2, '0')}';

    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'topluBorclandirmaOlustur',
            mutasyonMu: true,
            body: <String, dynamic>{
              'yapiId': yapiId,
              'toplamTutarKurus': kurus,
              'kategoriKodu': kategoriKodu,
              'aciklama': aciklama,
              'sonOdeme': sonOdemeIso,
            },
          );
      ref.invalidate(finansOzetProvider(yapiId));
      ref.invalidate(yapiKomutaOzetiProvider(yapiId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${res['uretilenAdet'] ?? 0} bölüm için toplu borçlandırma oluşturuldu.',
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

  Future<void> _openIcrayaGonder(
    BuildContext context,
    WidgetRef ref,
    Tahakkuk t,
  ) async {
    final dosyaCtrl = TextEditingController();
    final mahkemeCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Dava / İcraya Gönder'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${t.aciklama} (${formatKurusTL(t.guncelBakiyeKurus)}) yeni bir icra/dava hazırlık dosyasına bağlanacaktır.',
                style: AppTypography.meta(ctx.appColors.secondaryText),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: dosyaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Dosya No (Opsiyonel)',
                  hintText: 'Örn: 2026/1234',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: mahkemeCtrl,
                decoration: const InputDecoration(
                  labelText: 'İcra Dairesi / Mahkeme (Opsiyonel)',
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
            child: const Text('Dosya Aç'),
          ),
        ],
      ),
    );
    final dosyaNo = dosyaCtrl.text.trim();
    final mahkemeAdi = mahkemeCtrl.text.trim();
    dosyaCtrl.dispose();
    mahkemeCtrl.dispose();
    if (ok != true) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'davaAcVeTahakkukBagla',
            mutasyonMu: true,
            body: <String, dynamic>{
              'yapiId': yapiId,
              'bagliTahakkukIdleri': <String>[t.id],
              'dosyaNo': dosyaNo.isEmpty ? null : dosyaNo,
              'mahkemeAdi': mahkemeAdi.isEmpty ? null : mahkemeAdi,
              'bolumId': t.bolumId,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Tahakkuk icra/dava hazırlık dosyasına bağlandı.',
            ),
            action: SnackBarAction(
              label: 'Dosyalara Git',
              onPressed: () => context.push('/yapi/$yapiId/davalar'),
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
                    DropdownMenuItem(
                      value: 'krediKarti',
                      child: Text('Kredi Kartı / POS'),
                    ),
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
          PopupMenuButton<String>(
            tooltip: 'Finans Araçları',
            onSelected: (v) async {
              if (v == 'butce') _openButceAnaliz(context, ref);
              if (v == 'taahhut') _openOdemeTaahhut(context, ref);
              if (v == 'teklif') _openTedarikciTeklif(context, ref);
              if (v == 'mutabakat') _openKasaMutabakat(context, ref);
              if (v == 'taksit_proje') _openProjeTaksit(context, ref);
              if (v == 'zamli_butce') _openZamliButce(context, ref);
              if (v == 'yaslandirma') _openYaslandirma(context, ref);
              if (v == 'mukerrer_fatura') _openMukerrerKontrol(context, ref);
              if (v == 'ek_butce') _openEkButce(context, ref);
              if (v == 'fon_ayrim') _showFonAyrimOzeti(context, ref);
              if (v == 'gecikmis_fatura') _showGecikmisFaturalar(context, ref);
              if (v == 'resmi_paket') _showResmiIncelemePaketi(context, ref);
              if (v == 'personel_izin') _openPersonelIzin(context, ref);
              if (v == 'fifo') _openFifoOnizleme(context, ref);
              if (v == 'banka_oner') _openBankaAkilliOneri(context, ref);
              if (v == 'sozlesme') _openTedarikciSozlesme(context, ref);
              if (v == 'belge_uyari') _showBelgeYenileme(context, ref);
              if (v == 'gider_paylastir') _openGiderPaylastir(context, ref);
              if (v == 'tedarikci_iade') _openTedarikciIade(context, ref);
              if (v == 'butce_disi_gelir') _openButceDisiGelir(context, ref);
              if (v == 'muteselsil') _openMuteselsilBildirim(context, ref);
              if (v == 'isletme_projesi') {
                final yilCtrl = TextEditingController(
                  text: '${DateTime.now().year}',
                );
                final faizCtrl = TextEditingController(text: '5');
                final gunCtrl = TextEditingController(text: '1');
                final notCtrl = TextEditingController();
                bool hemenKesinlestir = true;
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => StatefulBuilder(
                    builder: (ctx, setStateDlg) => AlertDialog(
                      title: const Text('KMK İşletme Projesi Kaydet'),
                      content: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextField(
                              controller: yilCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Dönem Yılı',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            TextField(
                              controller: faizCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Aylık Gecikme Faiz Oranı (%)',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            TextField(
                              controller: gunCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Aidat Günü (1–28)',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            TextField(
                              controller: notCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Not / Karar Detayı (Opsiyonel)',
                              ),
                            ),
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              value: hemenKesinlestir,
                              title: const Text('Hemen Kesinleştir'),
                              subtitle: const Text(
                                'İşaretliyse "Geçici Bütçe / Süresi Doldu" rozeti kalkar.',
                              ),
                              onChanged: (v) => setStateDlg(
                                () => hemenKesinlestir = v ?? false,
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
                final yil =
                    int.tryParse(yilCtrl.text.trim()) ?? DateTime.now().year;
                final faiz =
                    double.tryParse(
                      faizCtrl.text.trim().replaceAll(',', '.'),
                    ) ??
                    5.0;
                final gun = (int.tryParse(gunCtrl.text.trim()) ?? 1).clamp(
                  1,
                  28,
                );
                final detay = notCtrl.text.trim();
                yilCtrl.dispose();
                faizCtrl.dispose();
                gunCtrl.dispose();
                notCtrl.dispose();
                if (ok == true && context.mounted) {
                  try {
                    final res = await ref
                        .read(apiClientProvider)
                        .callRpc(
                          'isletmeProjesiKaydet',
                          body: <String, dynamic>{
                            'yapiId': yapiId,
                            'donemBaslangici': '$yil-01-01',
                            'donemBitisi': '$yil-12-31',
                            'faizOrani': faiz,
                            'aidatGunu': gun,
                            if (detay.isNotEmpty) 'detaylar': detay,
                          },
                        );
                    final projeId = '${res['projeId'] ?? ''}';
                    if (hemenKesinlestir && projeId.isNotEmpty) {
                      await ref
                          .read(apiClientProvider)
                          .callRpc(
                            'isletmeProjesiKesinlestir',
                            body: <String, dynamic>{
                              'yapiId': yapiId,
                              'projeId': projeId,
                            },
                          );
                    }
                    ref.invalidate(finansOzetProvider(yapiId));
                    ref.invalidate(yapiKomutaOzetiProvider(yapiId));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            hemenKesinlestir
                                ? '$yil dönemi işletme projesi kesinleştirildi.'
                                : '$yil dönemi geçici işletme projesi kaydedildi.',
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
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'isletme_projesi',
                child: Text('KMK İşletme Projesi'),
              ),
              PopupMenuItem(
                value: 'butce_disi_gelir',
                child: Text('Bütçe Dışı Gelir Kaydet'),
              ),
              PopupMenuItem(
                value: 'muteselsil',
                child: Text('Müteselsil Bildirim (Malik+Kiracı)'),
              ),
              PopupMenuItem(
                value: 'gider_paylastir',
                child: Text('Gider Bağla & Bloklara Paylaştır'),
              ),
              PopupMenuItem(
                value: 'tedarikci_iade',
                child: Text('Tedarikçi İade / Ters Tahakkuk'),
              ),
              PopupMenuItem(
                value: 'fifo',
                child: Text('FIFO / Faiz Tahsilat Önizleme'),
              ),
              PopupMenuItem(
                value: 'banka_oner',
                child: Text('Akıllı Banka Eşleştirme Önerisi'),
              ),
              PopupMenuItem(
                value: 'sozlesme',
                child: Text('Tedarikçi Sözleşme / Stopaj'),
              ),
              PopupMenuItem(
                value: 'belge_uyari',
                child: Text('Belge / Sözleşme Yenileme (30/7g)'),
              ),
              PopupMenuItem(
                value: 'fon_ayrim',
                child: Text('Fon Ayrımı (İşletme/Demirbaş/Kıdem)'),
              ),
              PopupMenuItem(
                value: 'ek_butce',
                child: Text('Ek Bütçe / Yedek Akçe'),
              ),
              PopupMenuItem(
                value: 'gecikmis_fatura',
                child: Text('Gecikmiş Tedarikçi Faturaları'),
              ),
              PopupMenuItem(
                value: 'resmi_paket',
                child: Text('Resmi İnceleme Paketi'),
              ),
              PopupMenuItem(
                value: 'personel_izin',
                child: Text('Personel İzin / Kıdem Notu'),
              ),
              PopupMenuItem(
                value: 'butce',
                child: Text('Bütçe Analiz & Nakit Akışı'),
              ),
              PopupMenuItem(
                value: 'zamli_butce',
                child: Text('Geçen Yıldan Zamlı Bütçe'),
              ),
              PopupMenuItem(
                value: 'taksit_proje',
                child: Text('Taksitli Proje Planı'),
              ),
              PopupMenuItem(
                value: 'yaslandirma',
                child: Text('Gecikmiş Borç Yaşlandırma'),
              ),
              PopupMenuItem(
                value: 'mukerrer_fatura',
                child: Text('Mükerrer Fatura Kontrolü'),
              ),
              PopupMenuItem(
                value: 'taahhut',
                child: Text('Ödeme Taahhüdü & İhtar'),
              ),
              PopupMenuItem(value: 'teklif', child: Text('Tedarikçi 3 Teklif')),
              PopupMenuItem(
                value: 'mutabakat',
                child: Text('Ay Sonu Kasa Mutabakatı'),
              ),
            ],
          ),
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
              ref.invalidate(yapiKomutaOzetiProvider(yapiId));
              await ref.read(finansOzetProvider(yapiId).future);
            },
            child: ListView(
              padding: EdgeInsets.all(pad),
              children: [
                // Kasadaki Gerçek Para Hero Kartı (genel_* gizli)
                BakiyeHeroKarti(cuzdanlar: ozet.cuzdanlar),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    FilledButton.icon(
                      onPressed: () =>
                          _openHizliIslem(context, ref, ozet.cuzdanlar, true),
                      icon: const Icon(Icons.remove_circle_outline),
                      label: const Text('Gider Kaydet ve Öde'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          _openHizliIslem(context, ref, ozet.cuzdanlar, false),
                      icon: const Icon(Icons.add_circle_outline),
                      label: const Text('Gelir Kaydet ve Tahsil Et'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _openBorcYaz(context, ref),
                      icon: const Icon(Icons.note_add_outlined),
                      label: const Text('Tekil Borç Yaz'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _openTopluBorclandirma(context, ref),
                      icon: const Icon(Icons.groups_outlined),
                      label: const Text('Toplu Aidat / Borçlandır'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          context.push('/yapi/$yapiId/periyodik-sablonlar'),
                      icon: const Icon(Icons.autorenew_outlined),
                      label: const Text('Periyodik Şablonlar'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          context.push('/yapi/$yapiId/avans-havuzu'),
                      icon: const Icon(Icons.swap_horiz_outlined),
                      label: const Text('Avans & Mahsup'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.push('/yapi/$yapiId/davalar'),
                      icon: const Icon(Icons.gavel_outlined),
                      label: const Text('Dava & İcra'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _KomutaOzetiBolumu(yapiId: yapiId),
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
                if (ozet.sitePayiBorclari.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Üst Siteye Ödenecek Site Payları',
                    style: AppTypography.cardTitle(c.brandText),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  for (final sp in ozet.sitePayiBorclari) ...[
                    Card(
                      child: Padding(
                        padding: AppSpacing.cardPadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              sp.aciklama,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.xxs,
                              alignment: WrapAlignment.spaceBetween,
                              children: [
                                Text(
                                  sp.kaynakAdi,
                                  style: AppTypography.meta(c.secondaryText),
                                ),
                                Text(
                                  'Kalan: ${formatKurusTL(sp.guncelBakiyeKurus)}',
                                  style: AppTypography.money(
                                    sp.guncelBakiyeKurus > 0
                                        ? c.dangerText
                                        : c.successText,
                                    size: 13.5,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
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
                          runSpacing: AppSpacing.xxs,
                          alignment: WrapAlignment.end,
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
                              onPressed: () =>
                                  _openIcrayaGonder(context, ref, t),
                              icon: const Icon(Icons.gavel_outlined, size: 16),
                              label: const Text('İcraya Gönder'),
                            ),
                            TextButton.icon(
                              onPressed: () =>
                                  _confirmTersKayit(context, ref, t),
                              icon: const Icon(Icons.undo_outlined, size: 16),
                              label: const Text('Ters Kayıt'),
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
  String? _kararId;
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
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'Aynı anda kapalı borç/alacak kaydı ve bağlı ödeme oluşturulacaktır.',
                style: AppTypography.meta(c.secondaryText),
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
              const SizedBox(height: AppSpacing.sm),
              YumusakKararAlani(
                seciliKararId: _kararId,
                onKararBagla: () async {
                  final ctrl = TextEditingController(text: _kararId ?? '');
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Dayanak Karar Bağla'),
                      content: TextField(
                        controller: ctrl,
                        decoration: const InputDecoration(
                          labelText: 'Karar No / ID',
                          hintText: 'Örn: krr_2027_01',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Vazgeç'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Bağla'),
                        ),
                      ],
                    ),
                  );
                  final val = ctrl.text.trim();
                  ctrl.dispose();
                  if (ok == true && mounted) {
                    setState(() => _kararId = val.isEmpty ? null : val);
                  }
                },
                onTemizle: () => setState(() => _kararId = null),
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

class _KomutaOzetiBolumu extends ConsumerWidget {
  const _KomutaOzetiBolumu({required this.yapiId});

  final String yapiId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(yapiKomutaOzetiProvider(yapiId));
    return async.when(
      loading: () =>
          const AppLoadingSkeleton(itemCount: 2, padding: EdgeInsets.zero),
      error: (_, _) => const SizedBox.shrink(),
      data: (d) {
        final tahsilat =
            (d['tahsilatOrani'] as Map?)?.cast<String, dynamic>() ?? const {};
        final yaslandirma =
            (d['yaslandirma'] as Map?)?.cast<String, dynamic>() ?? const {};
        final butce = ((d['butceGerceklesen'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        final nakit = ((d['nakitAkis3Ay'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        final surecler = ((d['yaklasanSurecler'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(
              (s) => OtomatikSurecOgesi(
                baslik: '${s['baslik'] ?? ''}',
                kalanGun: (s['kalanGun'] as num?)?.toInt() ?? 0,
                tur: '${s['tur'] ?? 'aidat'}',
                altNot: s['altNot'] as String?,
                degiskenTutarliMi: (s['degiskenTutarliMi'] as bool?) ?? false,
              ),
            )
            .toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            TahsilatOraniKarti(
              yuzde: (tahsilat['yuzde'] as num?)?.toInt() ?? 0,
              borcsuzBolumSayisi:
                  (tahsilat['borcsuzBolumSayisi'] as num?)?.toInt() ?? 0,
              toplamBolumSayisi:
                  (tahsilat['toplamBolumSayisi'] as num?)?.toInt() ?? 0,
              tahsilEdilenKurus: (tahsilat['tahsilEdilenKurus'] as num?)
                  ?.toInt(),
              toplamTahakkukKurus: (tahsilat['toplamTahakkukKurus'] as num?)
                  ?.toInt(),
            ),
            const SizedBox(height: AppSpacing.sm),
            AlacakYaslandirmaSeridi(
              gun1_30Kurus: (yaslandirma['gun1_30Kurus'] as num?)?.toInt() ?? 0,
              gun31_60Kurus:
                  (yaslandirma['gun31_60Kurus'] as num?)?.toInt() ?? 0,
              gun61_90Kurus:
                  (yaslandirma['gun61_90Kurus'] as num?)?.toInt() ?? 0,
              gun90PlusKurus:
                  (yaslandirma['gun90PlusKurus'] as num?)?.toInt() ?? 0,
            ),
            if (butce.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              ButceGerceklesenKarti(kalemler: butce),
            ],
            if (nakit.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              NakitAkisTahminKarti(aylar: nakit),
            ],
            if (surecler.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              OtomatikSurecTakvimKarti(ogeler: surecler),
            ],
          ],
        );
      },
    );
  }
}
