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

final organizasyonlarProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'organizasyonlarListele',
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/sistem/organizasyonlar` ve `/org/:orgId/panel` — Çoklu Firma SaaS paneli.
class OrganizasyonPanelPage extends ConsumerWidget {
  const OrganizasyonPanelPage({super.key, this.orgId});

  final String? orgId;

  Future<void> _smsKontorYukle(
    BuildContext context,
    WidgetRef ref,
    String organizasyonId,
    String orgAdi,
  ) async {
    final adetCtrl = TextEditingController(text: '100');
    final aciklamaCtrl = TextEditingController(
      text: 'Simülasyon / test SMS kontör yüklemesi',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('SMS Kontör Yükle (Simülasyon) — $orgAdi'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Gerçek SMS sağlayıcısı bağlı değildir. Kontör yalnızca test '
                'bakiyesi olarak kaydedilir.',
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: adetCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Kontör Adedi'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: aciklamaCtrl,
                decoration: const InputDecoration(labelText: 'Açıklama'),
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
            child: const Text('Yükle (Simülasyon)'),
          ),
        ],
      ),
    );
    final adet = int.tryParse(adetCtrl.text.trim()) ?? 0;
    final aciklama = aciklamaCtrl.text.trim();
    adetCtrl.dispose();
    aciklamaCtrl.dispose();
    if (ok != true || adet <= 0) return;

    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'smsKontorYukle',
            body: <String, dynamic>{
              'organizasyonId': organizasyonId,
              'adet': adet,
              'aciklama': aciklama,
            },
          );
      if (context.mounted) {
        final kalan = res['kalanKontor'] ?? adet;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Simülasyon kontör yüklendi. Güncel bakiye: $kalan SMS.',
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

  Future<void> _yeniOrg(BuildContext context, WidgetRef ref) async {
    final adCtrl = TextEditingController();
    final vdCtrl = TextEditingController();
    final vknCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Organizasyon / Firma'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: adCtrl,
                decoration: const InputDecoration(labelText: 'Firma Adı'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: vdCtrl,
                decoration: const InputDecoration(labelText: 'Vergi Dairesi'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: vknCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Vergi Numarası (10 hane)',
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
    );
    final ad = adCtrl.text.trim();
    final vd = vdCtrl.text.trim();
    final vkn = vknCtrl.text.trim();
    adCtrl.dispose();
    vdCtrl.dispose();
    vknCtrl.dispose();
    if (ok != true || ad.isEmpty || vd.isEmpty || vkn.isEmpty) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'organizasyonOlustur',
            body: <String, dynamic>{
              'ad': ad,
              'vergiDairesi': vd,
              'vergiNumarasi': vkn,
            },
          );
      ref.invalidate(organizasyonlarProvider);
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _openOrgArac(
    BuildContext context,
    WidgetRef ref,
    String tip,
  ) async {
    final c1 = TextEditingController();
    final c2 = TextEditingController();
    final c3 = TextEditingController();
    try {
      if (tip == 'performans') {
        final res = await ref
            .read(apiClientProvider)
            .callRpc('orgPersonelPerformansOzeti');
        if (!context.mounted) return;
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Saha Performans Özeti'),
            content: Text(
              'Açık Talep: ${res['acikTalep'] ?? 0}\n'
              'Çözülen Talep: ${res['cozulenTalep'] ?? 0}\n'
              'Çözüm Oranı: %${res['cozumOraniYuzde'] ?? 100}\n'
              'Bekleyen Dekont: ${res['bekleyenDekont'] ?? 0}',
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
        'devir' => (
          'Saha Yöneticisi Toplu Devir',
          'Eski Yönetici Auth UID',
          'Yeni Yönetici Auth UID',
          '',
        ),
        'sozlesme' => (
          'Yönetim Sözleşmesi & Bedel',
          'Yapı ID',
          'Bitiş Tarihi (GG.AA.YYYY)',
          'Aylık Hizmet Bedeli (TL)',
        ),
        'sablon' => (
          'Merkezi Standart Şablon',
          'Şablon Başlığı',
          'Tip (duyuru/ihtar/kurul)',
          'İçerik',
        ),
        'tedarikci' => (
          'Anlaşmalı Tedarikçi Ekle',
          'Firma Adı',
          'Kategori (asansör/temizlik)',
          'İletişim',
        ),
        _ => ('6 Aylık Site Denetim Paketi', 'Yapı ID', '', ''),
      };

      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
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
              child: const Text('Çalıştır'),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;

      if (tip == 'denetim') {
        final res = await ref
            .read(apiClientProvider)
            .callRpc(
              'orgSiteDenetimRaporu',
              body: <String, dynamic>{'yapiId': c1.text.trim()},
            );
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Son 6 ay için ${res['adet'] ?? 0} maskeli denetim kaydı getirildi.',
            ),
          ),
        );
        return;
      }

      final (rpc, body) = switch (tip) {
        'devir' => (
          'orgEkipDevret',
          <String, dynamic>{
            'kaynakAuthUid': c1.text.trim(),
            'hedefAuthUid': c2.text.trim(),
          },
        ),
        'sozlesme' => (
          'orgSozlesmeKaydet',
          <String, dynamic>{
            'yapiId': c1.text.trim(),
            'baslangic': '',
            'bitis': c2.text.trim(),
            'hizmetBedeliKurus': parseTLToKurus(c3.text.trim()) ?? 0,
          },
        ),
        'sablon' => (
          'orgStandartSablonKaydet',
          <String, dynamic>{
            'organizasyonId': orgId ?? '',
            'baslik': c1.text.trim(),
            'tip': c2.text.trim(),
            'icerik': c3.text.trim(),
          },
        ),
        _ => (
          'orgMerkeziTedarikciKaydet',
          <String, dynamic>{
            'organizasyonId': orgId ?? '',
            'firmaAdi': c1.text.trim(),
            'kategori': c2.text.trim(),
            'iletisim': c3.text.trim(),
          },
        ),
      };

      await ref.read(apiClientProvider).callRpc(rpc, body: body);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('İşlem tamamlandı.')));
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

  Future<void> _openHazirSablon(BuildContext context, WidgetRef ref) async {
    final yapiCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Siteye Hazır Şablon Uygula'),
        content: TextField(
          controller: yapiCtrl,
          decoration: const InputDecoration(labelText: 'Hedef Yapı ID'),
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
    final yId = yapiCtrl.text.trim();
    yapiCtrl.dispose();
    if (ok != true || yId.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'orgHazirSablonUygula',
            body: <String, dynamic>{'orgId': orgId ?? '', 'yapiId': yId},
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Hazır şablonlar siteye uygulandı.')),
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

  Future<void> _showOrgTopluRapor(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'orgTopluRaporOzeti',
            body: <String, dynamic>{'orgId': orgId ?? ''},
          );
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Toplu Kurumsal Mali Rapor'),
          content: Text(
            'Aktif Site: ${res['aktifSiteSayisi'] ?? 0}\n'
            'Toplam Kasa+Banka: ${formatKurusTL((res['toplamKasaBankaKurus'] as num?)?.toInt() ?? 0)}\n'
            'Toplam Açık Alacak: ${formatKurusTL((res['toplamAcikAlacakKurus'] as num?)?.toInt() ?? 0)}\n'
            'Açık Talep: ${res['acikTalepSayisi'] ?? 0}',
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

  Future<void> _showOrgIcraOzeti(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'orgIcraBasariOzeti',
            body: <String, dynamic>{'orgId': orgId ?? ''},
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'İcra: ${res['toplamDosya'] ?? 0} · Kapanan: ${res['kapananDosya'] ?? 0} · Başarı: %${res['basariOraniYuzde'] ?? 0}',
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

  Future<void> _showOrgMutabakatOzeti(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'orgMutabakatUyariOzeti',
            body: <String, dynamic>{'orgId': orgId ?? ''},
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Toplam mutabakat kaydı: ${res['mutabakatKayitSayisi'] ?? 0}',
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

  Future<void> _showYonetimGelirOzeti(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'orgYonetimUcretiGelirOzeti',
            body: <String, dynamic>{'orgId': orgId ?? ''},
          );
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Yönetim Ücreti Gelir Özeti'),
          content: Text(
            'Aktif Site: ${res['aktifSiteSayisi'] ?? 0}\n'
            'Tahakkuk: ${formatKurusTL((res['toplamYonetimUcretiTahakkukKurus'] as num?)?.toInt() ?? 0)}\n'
            'Tahsil: ${formatKurusTL((res['tahsilEdilenKurus'] as num?)?.toInt() ?? 0)}\n'
            'Bekleyen: ${formatKurusTL((res['bekleyenKurus'] as num?)?.toInt() ?? 0)}',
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

  Future<void> _openSozlesmeSonlandir(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final yapiCtrl = TextEditingController();
    final gerekceCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sözleşme Sonlandır & Erişim Kapat'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: yapiCtrl,
              decoration: const InputDecoration(labelText: 'Yapı ID'),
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
            child: const Text('Sonlandır'),
          ),
        ],
      ),
    );
    final yId = yapiCtrl.text.trim();
    final gr = gerekceCtrl.text.trim();
    yapiCtrl.dispose();
    gerekceCtrl.dispose();
    if (ok != true || yId.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'orgSozlesmeSonlandir',
            body: <String, dynamic>{
              'orgId': orgId ?? '',
              'yapiId': yId,
              'gerekce': gr,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sözleşme sonlandırıldı ve firma erişimi kapatıldı.'),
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

  Future<void> _showPortfoyOzeti(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'orgPortfoyOzet',
            body: <String, dynamic>{if (orgId != null) 'organizasyonId': orgId},
          );
      if (!context.mounted) return;
      final yapilar = ((res['yapilar'] as List?) ?? const [])
          .cast<Map<String, dynamic>>();
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Portföy Özeti & Sağlık Matrisi'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Yapı: ${res['toplamYapi'] ?? 0} · '
                  'Bölüm: ${res['toplamBolum'] ?? 0} · '
                  'Kritik: ${res['kritikYapiSayisi'] ?? 0}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  'Gecikmiş Alacak: '
                  '${formatKurusTL((res['toplamGecikmisKurus'] as num?)?.toInt() ?? 0)} · '
                  'Açık Talep: ${res['toplamAcikTalep'] ?? 0}',
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final y in yapilar)
                  Card(
                    child: ListTile(
                      title: Text('${y['ad'] ?? ''}'),
                      subtitle: Text(
                        '${y['toplamBolum'] ?? 0} bölüm · '
                        '${y['acikTalepSayisi'] ?? 0} açık talep · '
                        '${formatKurusTL((y['gecikmisAlacakKurus'] as num?)?.toInt() ?? 0)}',
                      ),
                      trailing: AppStatusChip(
                        label: '${y['saglik'] ?? 'iyi'}'.toUpperCase(),
                        tone: y['saglik'] == 'kritik'
                            ? AppStatusTone.danger
                            : y['saglik'] == 'dikkat'
                            ? AppStatusTone.warning
                            : AppStatusTone.success,
                      ),
                    ),
                  ),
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
    final asyncList = ref.watch(organizasyonlarProvider);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Organizasyonlar (SaaS)'),
        actions: [
          IconButton(
            tooltip: 'Portföy Özeti & Sağlık Matrisi',
            icon: const Icon(Icons.dashboard_outlined),
            onPressed: () => _showPortfoyOzeti(context, ref),
          ),
          PopupMenuButton<String>(
            tooltip: 'Organizasyon araçları',
            onSelected: (v) {
              if (v == 'gelir_ozet') {
                _showYonetimGelirOzeti(context, ref);
              } else if (v == 'sonlandir') {
                _openSozlesmeSonlandir(context, ref);
              } else if (v == 'icra_ozet') {
                _showOrgIcraOzeti(context, ref);
              } else if (v == 'mutabakat_ozet') {
                _showOrgMutabakatOzeti(context, ref);
              } else if (v == 'toplu_rapor') {
                _showOrgTopluRapor(context, ref);
              } else if (v == 'hazir_sablon') {
                _openHazirSablon(context, ref);
              } else {
                _openOrgArac(context, ref, v);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'hazir_sablon',
                child: Text('Yeni Siteye Hazır Şablon Uygula'),
              ),
              PopupMenuItem(
                value: 'toplu_rapor',
                child: Text('Toplu Kurumsal Mali Rapor'),
              ),
              PopupMenuItem(
                value: 'icra_ozet',
                child: Text('Merkezi İcra Başarı Özeti'),
              ),
              PopupMenuItem(
                value: 'mutabakat_ozet',
                child: Text('Merkezi Mutabakat Özeti'),
              ),
              PopupMenuItem(
                value: 'gelir_ozet',
                child: Text('Yönetim Ücreti Gelir Özeti'),
              ),
              PopupMenuItem(
                value: 'sonlandir',
                child: Text('Sözleşme Sonlandır & Erişim Kapat'),
              ),
              PopupMenuItem(
                value: 'devir',
                child: Text('Saha Yöneticisi Toplu Devir'),
              ),
              PopupMenuItem(
                value: 'sozlesme',
                child: Text('Yönetim Sözleşmesi & Bedel'),
              ),
              PopupMenuItem(
                value: 'sablon',
                child: Text('Merkezi Şablon Kaydet'),
              ),
              PopupMenuItem(
                value: 'tedarikci',
                child: Text('Anlaşmalı Tedarikçi Ekle'),
              ),
              PopupMenuItem(
                value: 'denetim',
                child: Text('6 Aylık Site Denetim Paketi'),
              ),
              PopupMenuItem(
                value: 'performans',
                child: Text('Saha Performans Özeti'),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: asyncList.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(organizasyonlarProvider),
          ),
          data: (list) {
            final filtered = orgId == null
                ? list
                : list.where((o) => o['id'] == orgId).toList();
            if (filtered.isEmpty) {
              return AppEmptyState(
                title: 'Kayıtlı organizasyon yok.',
                description:
                    'Çoklu apartman/site yönetim firmaları ve abonelikler burada yönetilir.',
                icon: Icons.business_outlined,
                actionLabel: 'Firma Oluştur',
                onAction: () => _yeniOrg(context, ref),
              );
            }
            return ListView.separated(
              padding: EdgeInsets.all(pad),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (_, i) {
                final o = filtered[i];
                final bitis = DateTime.tryParse(
                  (o['abonelik_bitis_tarihi'] as String?) ?? '',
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
                              (o['ad'] as String?) ?? 'Firma',
                              style: AppTypography.body(
                                c.brandText,
                                weight: FontWeight.w600,
                              ),
                            ),
                            AppStatusChip(
                              label: (o['paket_kodu'] as String?) ?? 'standart',
                              tone: AppStatusTone.success,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          'VKN: ${o['vergi_numarasi']} · Limit: ${o['max_yapi_sayisi']} yapı / ${o['max_bolum_sayisi']} bölüm',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                        if (bitis != null)
                          Text(
                            'Abonelik Bitiş: ${formatTarihTR(bitis)}',
                            style: AppTypography.meta(c.secondaryText),
                          ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          alignment: WrapAlignment.end,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _smsKontorYukle(
                                context,
                                ref,
                                (o['id'] as String?) ?? '',
                                (o['ad'] as String?) ?? 'Firma',
                              ),
                              icon: const Icon(Icons.sms_outlined, size: 18),
                              label: const Text('SMS Kontör (Simülasyon)'),
                            ),
                            OutlinedButton(
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(apiClientProvider)
                                      .callRpc(
                                        'abonelikYenilemeTalepEt',
                                        body: <String, dynamic>{
                                          'organizasyonId': o['id'],
                                          'aciklama':
                                              'Organizasyon panelinden yenileme talebi',
                                        },
                                      );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Abonelik yenileme talebi iletildi.',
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
                              child: const Text('Yenileme Talep Et'),
                            ),
                            OutlinedButton(
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(apiClientProvider)
                                      .callRpc(
                                        'abonelikUzat',
                                        body: <String, dynamic>{
                                          'organizasyonId': o['id'],
                                          'gunSayisi': 365,
                                        },
                                      );
                                  ref.invalidate(organizasyonlarProvider);
                                } on ApiException catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(e.userMessage)),
                                    );
                                  }
                                }
                              },
                              child: const Text('+1 Yıl Uzat'),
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
        onPressed: () => _yeniOrg(context, ref),
        icon: const Icon(Icons.add_business_outlined),
        label: const Text('Firma Ekle'),
      ),
    );
  }
}
