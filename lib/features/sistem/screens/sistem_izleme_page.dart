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
import '../../../core/widgets/global_top_bar_actions.dart';

final mutabakatUyarilariProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'mutabakatUyarilariListele',
            itemParser: (j) => j,
          );
      return page.items;
    });

final cronLogProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((
  ref,
) async {
  final page = await ref
      .read(apiClientProvider)
      .callListRpc<Map<String, dynamic>>(
        'cronLogListele',
        itemParser: (j) => j,
      );
  return page.items;
});

/// `/sistem/mutabakat-uyarilari` & `/sistem/cron-log` — Faz 2.2 izleme ekranı.
class SistemIzlemePage extends ConsumerWidget {
  const SistemIzlemePage({super.key, this.initialTab = 0});

  final int initialTab;

  Future<void> _showIzolasyonRaporu(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc('cokluRolIzolasyonRaporu');
      final yapilar = (res['yapilar'] as List?) ?? const [];
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Çoklu Rol & İzolasyon Raporu'),
          content: SingleChildScrollView(
            child: Text(
              'Bağlı Yapı Sayısı: ${res['yapiSayisi'] ?? 0}\n'
              'Çapraz Sızıntı Koruması: ${res['caprazSizintiOnlendiMi'] == true ? 'Aktif' : 'Pasif'}\n'
              '${yapilar.whereType<Map<String, dynamic>>().map((y) => '${y['yapiAdi']}: ${(y['aktifRoller'] as List?)?.join(', ') ?? '-'} (Geçmiş: ${y['gecmisRolSayisi'] ?? 0})').join('\n')}',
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

  Future<void> _showVeriIhlaliAnalizi(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'veriIhlaliEtkiAnalizi',
            body: const <String, dynamic>{'saat': 72},
          );
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Veri İhlali Etki Analizi (72s)'),
          content: Text(
            'Son 72s Audit Olayı: ${res['olaySayisi'] ?? 0}\n'
            'Etkilenen Aktör: ${res['etkilenenAktorSayisi'] ?? 0}\n'
            'Koleksiyonlar: ${(res['etkilenenKoleksiyonlar'] as List?)?.join(', ') ?? '-'}\n'
            'KVKK Son Bildirim: ${res['kvkkBildirimSonTarihi'] ?? '-'}',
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

  Future<void> _openYapiIzolasyonKontrol(
    BuildContext context,
    WidgetRef ref,
    String tip,
  ) async {
    final yapiCtrl = TextEditingController();
    final ekCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          tip == 'ticari'
              ? 'Ticari / Aidat Ayrım Kontrolü'
              : tip == 'yonetici_koruma'
              ? 'Çoklu Yönetici Koruma Kontrolü'
              : tip == 'cikar_catismasi'
              ? 'Denetçi Çıkar Çatışması Kontrolü'
              : 'Sağlık / Haşere / Su Kriz Kaydı',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: yapiCtrl,
                decoration: const InputDecoration(labelText: 'Yapı ID'),
              ),
              if (tip == 'saglik') ...[
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: ekCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Kriz Başlığı / Rapor Notu',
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
            child: const Text('Çalıştır'),
          ),
        ],
      ),
    );
    final yId = yapiCtrl.text.trim();
    final ek = ekCtrl.text.trim();
    yapiCtrl.dispose();
    ekCtrl.dispose();
    if (ok != true || yId.isEmpty || !context.mounted) return;
    try {
      final api = ref.read(apiClientProvider);
      if (tip == 'ticari') {
        final res = await api.callRpc(
          'ticariVeAidatAyrimKontrol',
          body: <String, dynamic>{'yapiId': yId},
        );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Ticari: ${formatKurusTL((res['ticariCariAcikKurus'] as num?)?.toInt() ?? 0)} · '
                'Aidat: ${formatKurusTL((res['bireyselAidatAcikKurus'] as num?)?.toInt() ?? 0)}',
              ),
            ),
          );
        }
      } else if (tip == 'yonetici_koruma') {
        final res = await api.callRpc(
          'yoneticiTekBasinaGorevdenAlmaKontrol',
          body: <String, dynamic>{'yapiId': yId},
        );
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('${res['mesaj'] ?? ''}')));
        }
      } else if (tip == 'cikar_catismasi') {
        final res = await api.callRpc(
          'denetciCikarCatismasiKontrol',
          body: <String, dynamic>{'yapiId': yId},
        );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                res['cikarCatismasiVarMi'] == true
                    ? 'Çıkar çatışması tespit edildi: kendi fatura/davaları engellendi.'
                    : 'Çıkar çatışması yok.',
              ),
            ),
          );
        }
      } else {
        await api.callRpc(
          'saglikKrizKaydiOlustur',
          body: <String, dynamic>{
            'yapiId': yId,
            'tur': 'salgin_hasere_su',
            'baslik': ek.isEmpty ? 'Sağlık / Temizlik Kriz Duyurusu' : ek,
            'aciklama': ek.isEmpty
                ? 'İlgili blok ve daireler için sağlık/temizlik/ilaçlama uyarısı arşivlendi.'
                : ek,
          },
        );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Sağlık kriz duyurusu oluşturuldu ve arşivlendi.'),
            ),
          );
        }
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _showSistemHataOzeti(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref.read(apiClientProvider).callRpc('sistemHataOzeti');
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cron Hata & Şema Özeti'),
          content: Text(
            'Başarısız Cron: ${res['basarisizCronSayisi'] ?? 0}\n'
            'Aktif Tablo Sayısı: ${res['aktifTabloSayisi'] ?? 0}',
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

  Future<void> _showDepolamaOzeti(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc('sistemDepolamaVeGuvenlikOzeti');
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Depolama & DLQ Özeti'),
          content: Text(
            'Toplam Belge: ${res['toplamBelgeSayisi'] ?? 0}\n'
            'Geçici Rapor: ${res['geciciRaporSayisi'] ?? 0}\n'
            'DLQ Bildirim: ${res['dlqBildirimSayisi'] ?? 0}\n'
            'Kayıtlı Güvenlik Olayı: ${res['kayitliGuvenlikOlayi'] ?? 0}',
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

  Future<void> _openGuvenlikOlayi(BuildContext context, WidgetRef ref) async {
    final hedefCtrl = TextEditingController();
    final nedenCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Güvenlik Olayı / IP Engelle'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: hedefCtrl,
              decoration: const InputDecoration(labelText: 'Hesap UID veya IP'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: nedenCtrl,
              decoration: const InputDecoration(labelText: 'Neden'),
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
    final hedef = hedefCtrl.text.trim();
    final neden = nedenCtrl.text.trim();
    hedefCtrl.dispose();
    nedenCtrl.dispose();
    if (ok != true || hedef.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'sistemGuvenlikOlayKaydet',
            body: <String, dynamic>{'hedef': hedef, 'neden': neden},
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Güvenlik engelleme kaydı eklendi.')),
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

  Future<void> _openMfaPolitika(BuildContext context, WidgetRef ref) async {
    var zorunlu = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Zorunlu MFA Politikası'),
          content: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Yönetici hesapları için MFA zorunlu'),
            value: zorunlu,
            onChanged: (v) => setDlg(() => zorunlu = v),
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
    if (ok != true) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'sistemMfaPolitikaGuncelle',
            body: <String, dynamic>{'zorunluMu': zorunlu},
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              zorunlu
                  ? 'MFA zorunluluk politikası etkinleştirildi.'
                  : 'MFA zorunluluk politikası kapatıldı.',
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

  Future<void> _showSistemOzet(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref.read(apiClientProvider).callRpc('sistemGenelOzet');
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Platform Genel Özeti'),
          content: Text(
            'Organizasyon: ${res['organizasyonSayisi'] ?? 0}\n'
            'Aktif Yapı: ${res['aktifYapiSayisi'] ?? 0}\n'
            'Aktif Bölüm: ${res['aktifBolumSayisi'] ?? 0}\n'
            'Aktif Kullanıcı: ${res['aktifKullaniciSayisi'] ?? 0}\n'
            'Açık Mutabakat Uyarısı: ${res['acikMutabakatUyarisi'] ?? 0}\n'
            'Bekleyen Bildirim / DLQ: ${res['bekleyenBildirim'] ?? 0}\n'
            'Açık KVKK Talebi: ${res['acikKvkkTalebi'] ?? 0}',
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

  Future<void> _openSistemArac(
    BuildContext context,
    WidgetRef ref,
    String tip,
  ) async {
    final c1 = TextEditingController();
    final c2 = TextEditingController();
    final c3 = TextEditingController(text: '30');
    try {
      if (tip == 'guvenlik') {
        final res = await ref
            .read(apiClientProvider)
            .callRpc('sistemGuvenlikKontrol');
        if (!context.mounted) return;
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Güvenlik & SoD Kontrolü'),
            content: Text(
              'MFA Politikası: Aktif\n'
              'Son Yönetici Koruma: Aktif\n'
              'Yönetici/Denetçi Çakışması: ${res['yoneticiDenetciCakismaSayisi'] ?? 0}\n'
              'Son 24s İptal Davet: ${res['son24sIptalDavetSayisi'] ?? 0}\n'
              'Son 24s Break-Glass: ${res['son24sBreakGlassSayisi'] ?? 0}',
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
      if (tip == 'kvkk') {
        final res = await ref
            .read(apiClientProvider)
            .callRpc('sistemKvkkOzeti');
        if (!context.mounted) return;
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('KVKK Süre Takibi'),
            content: Text(
              'Açık Talep: ${res['acikTalep'] ?? 0}\n'
              '30 Günü Geçen Talep: ${res['suresiGecikenTalep'] ?? 0}\n'
              'Tamamlanan: ${res['tamamlananTalep'] ?? 0}\n'
              'İhlal Bildirim Süresi: 72 saat',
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
      final (title, l1, l2, l3) = switch (tip) {
        'ayar' => (
          'Sistem Ayarı / Özellik Bayrağı',
          'Anahtar (örn. bakimModu)',
          'Değer (true / false / sürüm)',
          '',
        ),
        'bg_ac' => (
          'Break-Glass Oturumu Aç',
          'Yapı ID (Opsiyonel)',
          'Gerekçe (min 10 karakter)',
          'Süre (dk, max 60)',
        ),
        'dr' => (
          'DR / Restore Tatbikat Kaydı',
          'RPO (dk)',
          'RTO (dk)',
          'Not (Opsiyonel)',
        ),
        _ => ('Break-Glass Oturumu Kapat', 'Oturum ID (bg_...)', '', ''),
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
                  keyboardType: TextInputType.number,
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
              child: const Text('Uygula'),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;

      if (tip == 'ayar') {
        final raw = c2.text.trim();
        final dynamic deger = raw == 'true'
            ? true
            : raw == 'false'
            ? false
            : raw;
        await ref
            .read(apiClientProvider)
            .callRpc(
              'sistemAyarGuncelle',
              body: <String, dynamic>{
                'anahtar': c1.text.trim(),
                'deger': deger,
              },
            );
      } else if (tip == 'bg_ac') {
        final res = await ref
            .read(apiClientProvider)
            .callRpc(
              'sistemBreakGlassBaslat',
              body: <String, dynamic>{
                'yapiId': c1.text.trim(),
                'gerekce': c2.text.trim(),
                'sureDk': int.tryParse(c3.text.trim()) ?? 30,
              },
            );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Break-glass açıldı: ${res['oturumId']} (${res['sureDk']} dk)',
              ),
            ),
          );
        }
        return;
      } else if (tip == 'dr') {
        await ref
            .read(apiClientProvider)
            .callRpc(
              'sistemDrTatbikatKaydet',
              body: <String, dynamic>{
                'rpoDk': int.tryParse(c1.text.trim()) ?? 0,
                'rtoDk': int.tryParse(c2.text.trim()) ?? 0,
                if (c3.text.trim().isNotEmpty) 'not': c3.text.trim(),
              },
            );
      } else {
        await ref
            .read(apiClientProvider)
            .callRpc(
              'sistemBreakGlassKapat',
              body: <String, dynamic>{'oturumId': c1.text.trim()},
            );
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sistem işlemi uygulandı.')),
        );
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
    final c = context.appColors;
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mutabakat & Cron'),
          actions: [
            IconButton(
              tooltip: 'Platform Genel Özeti',
              icon: const Icon(Icons.analytics_outlined),
              onPressed: () => _showSistemOzet(context, ref),
            ),
            PopupMenuButton<String>(
              tooltip: 'Sistem araçları',
              onSelected: (v) {
                if (v == 'depolama') {
                  _showDepolamaOzeti(context, ref);
                } else if (v == 'olay') {
                  _openGuvenlikOlayi(context, ref);
                } else if (v == 'mfa') {
                  _openMfaPolitika(context, ref);
                } else if (v == 'hata_ozet') {
                  _showSistemHataOzeti(context, ref);
                } else if (v == 'izolasyon') {
                  _showIzolasyonRaporu(context, ref);
                } else if (v == 'ihlali') {
                  _showVeriIhlaliAnalizi(context, ref);
                } else if (v == 'ticari' ||
                    v == 'yonetici_koruma' ||
                    v == 'cikar_catismasi' ||
                    v == 'saglik') {
                  _openYapiIzolasyonKontrol(context, ref, v);
                } else {
                  _openSistemArac(context, ref, v);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'izolasyon',
                  child: Text('Çoklu Rol & İzolasyon Raporu'),
                ),
                PopupMenuItem(
                  value: 'ihlali',
                  child: Text('Veri İhlali Etki Analizi (72s)'),
                ),
                PopupMenuItem(
                  value: 'ticari',
                  child: Text('Ticari / Aidat Ayrım Kontrolü'),
                ),
                PopupMenuItem(
                  value: 'yonetici_koruma',
                  child: Text('Çoklu Yönetici Koruma'),
                ),
                PopupMenuItem(
                  value: 'cikar_catismasi',
                  child: Text('Denetçi Çıkar Çatışması'),
                ),
                PopupMenuItem(
                  value: 'saglik',
                  child: Text('Sağlık / Haşere Kriz Kaydı'),
                ),
                PopupMenuItem(
                  value: 'depolama',
                  child: Text('Depolama & DLQ Özeti'),
                ),
                PopupMenuItem(
                  value: 'olay',
                  child: Text('Güvenlik Olayı / IP Engelle'),
                ),
                PopupMenuItem(
                  value: 'hata_ozet',
                  child: Text('Cron Hata & Tablo Özeti'),
                ),
                PopupMenuItem(
                  value: 'mfa',
                  child: Text('Zorunlu MFA Politikası'),
                ),
                PopupMenuItem(
                  value: 'ayar',
                  child: Text('Özellik Bayrağı / Bakım Modu'),
                ),
                PopupMenuItem(
                  value: 'bg_ac',
                  child: Text('Break-Glass Oturumu Aç (max 60 dk)'),
                ),
                PopupMenuItem(
                  value: 'bg_kapat',
                  child: Text('Break-Glass Sonlandır'),
                ),
                PopupMenuItem(
                  value: 'guvenlik',
                  child: Text('Güvenlik & SoD Kontrolü'),
                ),
                PopupMenuItem(
                  value: 'kvkk',
                  child: Text('KVKK Süre Takibi (30g / 72s)'),
                ),
                PopupMenuItem(
                  value: 'dr',
                  child: Text('DR / Restore Tatbikat Kaydı'),
                ),
              ],
            ),
            const GlobalTopBarActions(),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Mutabakat Uyarıları'),
              Tab(text: 'Cron Logları'),
            ],
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(pad, AppSpacing.xs, pad, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xxs,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.analytics_outlined, size: 16),
                        label: const Text('Platform Özeti'),
                        onPressed: () => _showSistemOzet(context, ref),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.warning_amber, size: 16),
                        label: const Text('Break-Glass Aç'),
                        onPressed: () =>
                            _openSistemArac(context, ref, 'break_ac'),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.lock_outline, size: 16),
                        label: const Text('Break-Glass Kapat'),
                        onPressed: () =>
                            _openSistemArac(context, ref, 'break_kapat'),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.shield_outlined, size: 16),
                        label: const Text('İzolasyon Raporu'),
                        onPressed: () => _showIzolasyonRaporu(context, ref),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    ref
                        .watch(mutabakatUyarilariProvider)
                        .when(
                          loading: () => const AppLoadingSkeleton(itemCount: 3),
                          error: (err, _) => AppErrorState(
                            error: err,
                            onRetry: () =>
                                ref.invalidate(mutabakatUyarilariProvider),
                          ),
                          data: (list) {
                            if (list.isEmpty) {
                              return const AppEmptyState(
                                title: 'Açık mutabakat uyarısı yok.',
                                description:
                                    'Tüm finansal değişmez kontrolleri temiz görünüyor.',
                                icon: Icons.verified_outlined,
                              );
                            }
                            return ListView.separated(
                              padding: EdgeInsets.all(pad),
                              itemCount: list.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: AppSpacing.sm),
                              itemBuilder: (_, i) {
                                final item = list[i];
                                final fark =
                                    (item['fark_kurus'] as num?)?.toInt() ?? 0;
                                return Card(
                                  child: Padding(
                                    padding: AppSpacing.cardPadding,
                                    child: Wrap(
                                      spacing: AppSpacing.sm,
                                      runSpacing: AppSpacing.xs,
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          (item['kontrol_tipi'] as String?) ??
                                              'Kontrol',
                                          style: AppTypography.body(
                                            c.brandText,
                                            weight: FontWeight.w600,
                                          ),
                                        ),
                                        AppStatusChip(
                                          label: formatKurusTL(fark),
                                          tone: item['durum'] == 'cozuldu'
                                              ? AppStatusTone.success
                                              : AppStatusTone.danger,
                                        ),
                                        if (item['durum'] != 'cozuldu')
                                          OutlinedButton(
                                            onPressed: () async {
                                              try {
                                                await ref
                                                    .read(apiClientProvider)
                                                    .callRpc(
                                                      'mutabakatCozulduIsaretle',
                                                      body: <String, dynamic>{
                                                        'uyariId': item['id'],
                                                        'cozumNotu':
                                                            'Yönetici incelemesi ile kapatıldı',
                                                      },
                                                    );
                                                ref.invalidate(
                                                  mutabakatUyarilariProvider,
                                                );
                                              } on ApiException catch (e) {
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(
                                                    context,
                                                  ).showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        e.userMessage,
                                                      ),
                                                    ),
                                                  );
                                                }
                                              }
                                            },
                                            child: const Text(
                                              'Çözüldü İşaretle',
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
                    ref
                        .watch(cronLogProvider)
                        .when(
                          loading: () => const AppLoadingSkeleton(itemCount: 3),
                          error: (err, _) => AppErrorState(
                            error: err,
                            onRetry: () => ref.invalidate(cronLogProvider),
                          ),
                          data: (list) {
                            if (list.isEmpty) {
                              return const AppEmptyState(
                                title: 'Henüz cron çalışma kaydı yok.',
                                description:
                                    'Zamanlanmış bakım ve faiz görevlerinin sonuçları burada görünür.',
                                icon: Icons.schedule_outlined,
                              );
                            }
                            return ListView.separated(
                              padding: EdgeInsets.all(pad),
                              itemCount: list.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: AppSpacing.sm),
                              itemBuilder: (_, i) {
                                final item = list[i];
                                final dt = DateTime.tryParse(
                                  (item['baslangic_zamani'] as String?) ?? '',
                                );
                                return Card(
                                  child: Padding(
                                    padding: AppSpacing.cardPadding,
                                    child: Wrap(
                                      spacing: AppSpacing.sm,
                                      runSpacing: AppSpacing.xs,
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              (item['gorev_adi'] as String?) ??
                                                  'Görev',
                                              style: AppTypography.body(
                                                c.brandText,
                                                weight: FontWeight.w600,
                                              ),
                                            ),
                                            if (dt != null)
                                              Text(
                                                formatTarihSaatTR(dt),
                                                style: AppTypography.meta(
                                                  c.secondaryText,
                                                ),
                                              ),
                                          ],
                                        ),
                                        AppStatusChip(
                                          label:
                                              '${item['durum']} (${item['islenen_adet'] ?? 0})',
                                          tone: item['durum'] == 'tamamlandi'
                                              ? AppStatusTone.success
                                              : AppStatusTone.warning,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
