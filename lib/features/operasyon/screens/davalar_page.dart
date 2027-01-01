import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';
import '../../../core/widgets/app_state_views.dart';
import '../services/yasal_pdf_service.dart';

final davalarProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'davalarListele',
            filters: yapiId.isEmpty
                ? const <String, dynamic>{}
                : <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/yapi/:yapiId/davalar` ve `/avukat` — Faz 3.2 Dava / İcra Takip ekranı.
class DavalarPage extends ConsumerWidget {
  const DavalarPage({super.key, this.yapiId});

  final String? yapiId;

  Future<void> _openDurusmaEkle(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> dava,
  ) async {
    final baslikCtrl = TextEditingController();
    final tarihCtrl = TextEditingController(
      text: DateTime.now()
          .add(const Duration(days: 14))
          .toIso8601String()
          .split('T')
          .first,
    );
    final notCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Duruşma / Süre Notu'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: tarihCtrl,
              decoration: const InputDecoration(
                labelText: 'Tarih (YYYY-AA-GG)',
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: baslikCtrl,
              decoration: const InputDecoration(labelText: 'Başlık'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: notCtrl,
              decoration: const InputDecoration(labelText: 'Not (Opsiyonel)'),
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
    final baslik = baslikCtrl.text.trim();
    final tarih = tarihCtrl.text.trim();
    final notMetni = notCtrl.text.trim();
    baslikCtrl.dispose();
    tarihCtrl.dispose();
    notCtrl.dispose();
    if (ok != true || baslik.isEmpty || tarih.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'davaDurusmaEkle',
            body: <String, dynamic>{
              'yapiId': key,
              'davaId': dava['id'],
              'tarih': tarih,
              'baslik': baslik,
              'notMetni': notMetni.isEmpty ? null : notMetni,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Duruşma / süre notu kaydedildi.')),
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

  Future<void> _yeniDava(BuildContext context, WidgetRef ref) async {
    final targetYapi = yapiId ?? '';
    if (targetYapi.isEmpty) return;
    final dosyaCtrl = TextEditingController();
    final mahkemeCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Dava / İcra Dosyası'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: dosyaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Dosya No (Opsiyonel)',
                  hintText: '2026/123 E.',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: mahkemeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Mahkeme / İcra Dairesi',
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
    );
    final dosyaNo = dosyaCtrl.text.trim();
    final mahkeme = mahkemeCtrl.text.trim();
    dosyaCtrl.dispose();
    mahkemeCtrl.dispose();
    if (ok != true) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'davaAcVeTahakkukBagla',
            body: <String, dynamic>{
              'yapiId': targetYapi,
              'bagliTahakkukIdleri': const <String>[],
              if (dosyaNo.isNotEmpty) 'dosyaNo': dosyaNo,
              if (mahkeme.isNotEmpty) 'mahkemeAdi': mahkeme,
            },
          );
      ref.invalidate(davalarProvider(targetYapi));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _masrafDialog(
    BuildContext context,
    WidgetRef ref,
    String targetYapi,
    Map<String, dynamic> dava,
  ) async {
    final davaId = (dava['id'] as String?) ?? '';
    final aciklamaCtrl = TextEditingController();
    final tutarCtrl = TextEditingController();
    List<Map<String, dynamic>> masraflar = const [];
    try {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'davaMasraflariListele',
            filters: <String, dynamic>{'yapiId': targetYapi, 'davaId': davaId},
            itemParser: (j) => j,
          );
      masraflar = page.items;
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
      aciklamaCtrl.dispose();
      tutarCtrl.dispose();
      return;
    }
    if (!context.mounted) {
      aciklamaCtrl.dispose();
      tutarCtrl.dispose();
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Dava Masrafları & Onay'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: aciklamaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Masraf Açıklaması',
                  hintText: 'Harç / Tebligat gideri',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: tutarCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Tutar (₺)'),
              ),
              const SizedBox(height: AppSpacing.sm),
              FilledButton(
                onPressed: () async {
                  final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
                  if (kurus <= 0) return;
                  try {
                    await ref
                        .read(apiClientProvider)
                        .callRpc(
                          'davaMasrafEkle',
                          body: <String, dynamic>{
                            'yapiId': targetYapi,
                            'davaId': davaId,
                            'aciklama': aciklamaCtrl.text.trim().isEmpty
                                ? 'Dava masrafı'
                                : aciklamaCtrl.text.trim(),
                            'tutarKurus': kurus,
                          },
                        );
                    if (ctx.mounted) Navigator.pop(ctx);
                  } on ApiException catch (e) {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(
                        ctx,
                      ).showSnackBar(SnackBar(content: Text(e.userMessage)));
                    }
                  }
                },
                child: const Text('Masraf Ekle (Onaya Gönder)'),
              ),
              if (masraflar.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                const Divider(),
                for (final m in masraflar)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xxs,
                    ),
                    child: Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xxs,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${m['aciklama']} · ${formatKurusTL((m['tutar_kurus'] as num?)?.toInt() ?? 0)}',
                        ),
                        AppStatusChip(
                          label: (m['durum'] as String?) ?? 'bekliyor',
                          tone: m['durum'] == 'onaylandi'
                              ? AppStatusTone.success
                              : (m['durum'] == 'reddedildi'
                                    ? AppStatusTone.danger
                                    : AppStatusTone.warning),
                        ),
                        if (m['durum'] == 'bekliyor')
                          Wrap(
                            spacing: AppSpacing.xxs,
                            children: [
                              TextButton(
                                onPressed: () async {
                                  await ref
                                      .read(apiClientProvider)
                                      .callRpc(
                                        'davaMasrafKararVer',
                                        body: <String, dynamic>{
                                          'yapiId': targetYapi,
                                          'masrafId': m['id'],
                                          'onaylaMi': true,
                                        },
                                      );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                },
                                child: const Text('Onayla'),
                              ),
                              TextButton(
                                onPressed: () async {
                                  await ref
                                      .read(apiClientProvider)
                                      .callRpc(
                                        'davaMasrafKararVer',
                                        body: <String, dynamic>{
                                          'yapiId': targetYapi,
                                          'masrafId': m['id'],
                                          'onaylaMi': false,
                                        },
                                      );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                },
                                child: const Text('Reddet'),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
              ],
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
    aciklamaCtrl.dispose();
    tutarCtrl.dispose();
  }

  Future<void> _durumGuncelle(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> dava,
  ) async {
    String durum = (dava['durum'] as String?) ?? 'icraTakibi';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          title: const Text('Dava Durumunu Güncelle'),
          content: DropdownButtonFormField<String>(
            initialValue: durum,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Yeni Durum'),
            items: const [
              DropdownMenuItem(value: 'hazirlik', child: Text('Hazırlık')),
              DropdownMenuItem(value: 'icraTakibi', child: Text('İcra Takibi')),
              DropdownMenuItem(value: 'davaAcildi', child: Text('Dava Açıldı')),
              DropdownMenuItem(value: 'istinaf', child: Text('İstinaf')),
              DropdownMenuItem(value: 'sonuclandi', child: Text('Sonuçlandı')),
              DropdownMenuItem(
                value: 'tahsilEdildi',
                child: Text('Tahsil Edildi'),
              ),
              DropdownMenuItem(value: 'reddedildi', child: Text('Reddedildi')),
              DropdownMenuItem(value: 'feragat', child: Text('Feragat')),
              DropdownMenuItem(value: 'sulh', child: Text('Sulh')),
            ],
            onChanged: (v) {
              if (v != null) setStateDlg(() => durum = v);
            },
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
      ),
    );
    if (ok != true) return;
    final targetYapi = (dava['yapi_id'] as String?) ?? yapiId ?? '';
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'davaDurumGuncelle',
            body: <String, dynamic>{
              'yapiId': targetYapi,
              'davaId': dava['id'],
              'durum': durum,
            },
          );
      ref.invalidate(davalarProvider(yapiId ?? ''));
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
    final key = yapiId ?? '';
    final asyncList = ref.watch(davalarProvider(key));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: Text(key.isEmpty ? 'Avukat Portalı' : 'Davalar & İcra'),
        actions: [
          IconButton(
            tooltip: 'Müteselsil & Devir Özeti',
            icon: const Icon(Icons.balance_outlined),
            onPressed: () async {
              try {
                final res = await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'avukatMuteselsilVeHissedarOzeti',
                      body: <String, dynamic>{'yapiId': key, 'bolumId': ''},
                    );
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Malik: ${res['aktifMalikSayisi']} · Kiracı: ${res['aktifKiraciSayisi']} · '
                      'Müteselsil: ${res['muteselsilSorumlulukVarMi'] == true ? 'Var' : 'Yok'} · '
                      'Devir: ${res['gecmisDevirSayisi']}',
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
            },
          ),
          IconButton(
            tooltip: 'Çoklu Site Dosya Özeti',
            icon: const Icon(Icons.gavel_outlined),
            onPressed: () async {
              try {
                final res = await ref
                    .read(apiClientProvider)
                    .callRpc('avukatCokluSiteOzeti');
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Açık dosya: ${res['toplamAcikDava']} · Kapanan: ${res['toplamKapaliDava']}',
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
            },
          ),
        ],
      ),
      body: SafeArea(
        child: asyncList.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(davalarProvider(key)),
          ),
          data: (list) {
            if (list.isEmpty) {
              return AppEmptyState(
                title: 'Kayıtlı dava veya icra dosyası yok.',
                description:
                    'Yasal takip süreçleri ve avukat atamaları burada yönetilir.',
                icon: Icons.gavel_outlined,
                actionLabel: key.isNotEmpty ? 'Yeni Dava Aç' : null,
                onAction: key.isNotEmpty ? () => _yeniDava(context, ref) : null,
              );
            }
            return ListView.separated(
              padding: EdgeInsets.all(pad),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (_, i) {
                final d = list[i];
                final durum = (d['durum'] as String?) ?? 'hazirlik';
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
                              (d['dosya_no'] as String?)?.isNotEmpty == true
                                  ? d['dosya_no'] as String
                                  : 'Dava Dosyası',
                              style: AppTypography.body(
                                c.brandText,
                                weight: FontWeight.w600,
                              ),
                            ),
                            AppStatusChip(
                              label: durum,
                              tone: durum == 'tahsilEdildi' || durum == 'sulh'
                                  ? AppStatusTone.success
                                  : AppStatusTone.warning,
                            ),
                          ],
                        ),
                        if ((d['mahkeme_adi'] as String?)?.isNotEmpty ==
                            true) ...[
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            d['mahkeme_adi'] as String,
                            style: AppTypography.meta(c.secondaryText),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.xs),
                        // Aşama stepper çipleri (§6.9)
                        Wrap(
                          spacing: AppSpacing.xxs,
                          runSpacing: AppSpacing.xxs,
                          children: [
                            for (final s in const [
                              ('hazirlik', 'İhtar'),
                              ('acildi', 'İcra'),
                              ('teblig', 'Tebliğ'),
                              ('itiraz', 'İtiraz'),
                              ('tahsilEdildi', 'Kapalı'),
                            ])
                              AppStatusChip(
                                label: s.$2,
                                tone: durum == s.$1
                                    ? AppStatusTone.info
                                    : AppStatusTone.neutral,
                              ),
                          ],
                        ),
                        if (key.isNotEmpty)
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xxs,
                            alignment: WrapAlignment.end,
                            children: [
                              TextButton.icon(
                                onPressed: () =>
                                    _openDurusmaEkle(context, ref, d),
                                icon: const Icon(
                                  Icons.event_note_outlined,
                                  size: 16,
                                ),
                                label: const Text('Duruşma / Süre'),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  String asama =
                                      (d['hukuki_asama'] as String?) ??
                                      'ihtarname';
                                  String kat =
                                      (d['dava_kategorisi'] as String?) ??
                                      'aidatIcra';
                                  final ok = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => StatefulBuilder(
                                      builder: (ctx, setDlg) => AlertDialog(
                                        title: const Text('Aşama & Kategori'),
                                        content: SingleChildScrollView(
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              DropdownButtonFormField<String>(
                                                initialValue: asama,
                                                isExpanded: true,
                                                decoration:
                                                    const InputDecoration(
                                                      labelText: 'Hukuki Aşama',
                                                    ),
                                                items: const [
                                                  DropdownMenuItem(
                                                    value: 'ihtarname',
                                                    child: Text('İhtarname'),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'icraTakibi',
                                                    child: Text('İcra Takibi'),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'odemeEmriTeblig',
                                                    child: Text(
                                                      'Ödeme Emri Tebliğ',
                                                    ),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'itiraz',
                                                    child: Text('İtiraz'),
                                                  ),
                                                  DropdownMenuItem(
                                                    value:
                                                        'itirazinIptaliDavasi',
                                                    child: Text(
                                                      'İtirazın İptali Davası',
                                                    ),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'kesinlesme',
                                                    child: Text('Kesinleşme'),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'hacizSatis',
                                                    child: Text(
                                                      'Haciz / Satış',
                                                    ),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'tahsilat',
                                                    child: Text('Tahsilat'),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'kapamaSulhFeragat',
                                                    child: Text(
                                                      'Kapama / Sulh / Feragat',
                                                    ),
                                                  ),
                                                ],
                                                onChanged: (v) {
                                                  if (v != null) {
                                                    setDlg(() => asama = v);
                                                  }
                                                },
                                              ),
                                              const SizedBox(
                                                height: AppSpacing.xs,
                                              ),
                                              DropdownButtonFormField<String>(
                                                initialValue: kat,
                                                isExpanded: true,
                                                decoration:
                                                    const InputDecoration(
                                                      labelText:
                                                          'Dava Kategorisi',
                                                    ),
                                                items: const [
                                                  DropdownMenuItem(
                                                    value: 'aidatIcra',
                                                    child: Text('Aidat / İcra'),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'ortakAlanMudahale',
                                                    child: Text(
                                                      'Ortak Alana Müdahale',
                                                    ),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'kacakYapiTadilat',
                                                    child: Text(
                                                      'Kaçak Yapı / Tadilat',
                                                    ),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'komsulukHukuku',
                                                    child: Text(
                                                      'Komşuluk Hukuku',
                                                    ),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'tedarikciAyipliIs',
                                                    child: Text(
                                                      'Tedarikçi Ayıplı İş',
                                                    ),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'isciKidemIhbar',
                                                    child: Text(
                                                      'İşçi Kıdem / İhbar',
                                                    ),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'sigortaRucu',
                                                    child: Text('Sigorta Rücu'),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'genelKurulIptal',
                                                    child: Text(
                                                      'Genel Kurul İptal',
                                                    ),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'diger',
                                                    child: Text('Diğer'),
                                                  ),
                                                ],
                                                onChanged: (v) {
                                                  if (v != null) {
                                                    setDlg(() => kat = v);
                                                  }
                                                },
                                              ),
                                            ],
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx, false),
                                            child: const Text('Vazgeç'),
                                          ),
                                          FilledButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx, true),
                                            child: const Text('Kaydet'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                  if (ok != true || !context.mounted) return;
                                  try {
                                    await ref
                                        .read(apiClientProvider)
                                        .callRpc(
                                          'davaAsamaVeKategoriGuncelle',
                                          body: <String, dynamic>{
                                            'yapiId': key,
                                            'davaId': d['id'],
                                            'hukukiAsama': asama,
                                            'davaKategorisi': kat,
                                          },
                                        );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Aşama ve kategori güncellendi.',
                                          ),
                                        ),
                                      );
                                    }
                                  } on ApiException catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(content: Text(e.userMessage)),
                                      );
                                    }
                                  }
                                },
                                icon: const Icon(
                                  Icons.timeline_outlined,
                                  size: 16,
                                ),
                                label: const Text('Aşama / Tür'),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  try {
                                    final res = await ref
                                        .read(apiClientProvider)
                                        .callRpc(
                                          'avukatIkiZincirMasrafOzeti',
                                          body: <String, dynamic>{
                                            'yapiId': key,
                                            'davaId': d['id'] ?? '',
                                          },
                                        );
                                    if (!context.mounted) return;
                                    showDialog<void>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        title: const Text(
                                          'İki Zincir Masraf / Vekalet',
                                        ),
                                        content: Text(
                                          'Avukata Ödeme Açık: ${formatKurusTL((res['avukataOdemeAcikKurus'] as num?)?.toInt() ?? 0)}\n'
                                          'Avukata Ödeme Kapalı: ${formatKurusTL((res['avukataOdemeKapaliKurus'] as num?)?.toInt() ?? 0)}\n'
                                          'Borçluya Yansıtılan Açık: ${formatKurusTL((res['borcluyaYansitilanAcikKurus'] as num?)?.toInt() ?? 0)}\n'
                                          'Borçluya Yansıtılan Kapalı: ${formatKurusTL((res['borcluyaYansitilanKapaliKurus'] as num?)?.toInt() ?? 0)}',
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
                                      ).showSnackBar(
                                        SnackBar(content: Text(e.userMessage)),
                                      );
                                    }
                                  }
                                },
                                icon: const Icon(
                                  Icons.account_tree_outlined,
                                  size: 16,
                                ),
                                label: const Text('2 Zincir'),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  final ctrl = TextEditingController();
                                  final ok = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: const Text(
                                        'Hukuki Görüş / İhtarname',
                                      ),
                                      content: TextField(
                                        controller: ctrl,
                                        maxLines: 3,
                                        decoration: const InputDecoration(
                                          labelText: 'Görüş veya Şablon Notu',
                                        ),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, false),
                                          child: const Text('Vazgeç'),
                                        ),
                                        FilledButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, true),
                                          child: const Text('Kaydet'),
                                        ),
                                      ],
                                    ),
                                  );
                                  final text = ctrl.text.trim();
                                  ctrl.dispose();
                                  if (ok != true ||
                                      text.isEmpty ||
                                      !context.mounted) {
                                    return;
                                  }
                                  try {
                                    await ref
                                        .read(apiClientProvider)
                                        .callRpc(
                                          'avukatHukukiGorusKaydet',
                                          body: <String, dynamic>{
                                            'yapiId': key,
                                            'tur': 'hukukiGorus',
                                            'aciklama': text,
                                          },
                                        );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Hukuki görüş kaydedildi.',
                                          ),
                                        ),
                                      );
                                    }
                                  } on ApiException catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(content: Text(e.userMessage)),
                                      );
                                    }
                                  }
                                },
                                icon: const Icon(
                                  Icons.gavel_outlined,
                                  size: 16,
                                ),
                                label: const Text('Görüş'),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  try {
                                    final res = await ref
                                        .read(apiClientProvider)
                                        .callRpc(
                                          'avukatVekaletDurumOzeti',
                                          body: <String, dynamic>{
                                            'yapiId': key,
                                            'avukatKisiId':
                                                d['avukat_kisi_id'] ?? '',
                                          },
                                        );
                                    if (!context.mounted) return;
                                    showDialog<void>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        title: const Text('Vekalet Durumu'),
                                        content: Text(
                                          'Aktif Avukat Yetkisi: ${res['aktifAvukatYetkiSayisi'] ?? 0}\n'
                                          'Korunan Geçmiş Dava: ${res['korunanGecmisDavaSayisi'] ?? 0}\n'
                                          'Geçmiş Cari Koruma: ${res['gecmisCariKorumaGarantisi'] == true ? 'Aktif' : 'Pasif'}',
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
                                      ).showSnackBar(
                                        SnackBar(content: Text(e.userMessage)),
                                      );
                                    }
                                  }
                                },
                                icon: const Icon(
                                  Icons.verified_user_outlined,
                                  size: 16,
                                ),
                                label: const Text('Vekalet'),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  final ctrl = TextEditingController();
                                  final ok = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: const Text(
                                        'Tebligat İletişim (Audit)',
                                      ),
                                      content: TextField(
                                        controller: ctrl,
                                        decoration: const InputDecoration(
                                          labelText: 'Borçlu Kişi ID',
                                        ),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, false),
                                          child: const Text('Vazgeç'),
                                        ),
                                        FilledButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, true),
                                          child: const Text('Sorgula'),
                                        ),
                                      ],
                                    ),
                                  );
                                  final kisiId = ctrl.text.trim();
                                  ctrl.dispose();
                                  if (ok != true ||
                                      kisiId.isEmpty ||
                                      !context.mounted) {
                                    return;
                                  }
                                  try {
                                    final res = await ref
                                        .read(apiClientProvider)
                                        .callRpc(
                                          'avukatTebligatAdresiGetir',
                                          body: <String, dynamic>{
                                            'yapiId': key,
                                            'kisiId': kisiId,
                                          },
                                        );
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          '${res['kisiAdi']}: ${res['maskeliIletisim']} (Audit loglandı)',
                                        ),
                                      ),
                                    );
                                  } on ApiException catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(content: Text(e.userMessage)),
                                      );
                                    }
                                  }
                                },
                                icon: const Icon(
                                  Icons.contact_mail_outlined,
                                  size: 16,
                                ),
                                label: const Text('Tebligat'),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  try {
                                    final res = await ref
                                        .read(apiClientProvider)
                                        .callRpc(
                                          'avukatDavaOzetGetir',
                                          body: <String, dynamic>{
                                            'yapiId': key,
                                            'davaId': d['id'],
                                          },
                                        );
                                    final oz =
                                        (res['tahakkukOzetleri'] as List?)
                                            ?.length ??
                                        0;
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Dava özeti: $oz bağlı borç kaydı.',
                                          ),
                                        ),
                                      );
                                    }
                                  } on ApiException catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(content: Text(e.userMessage)),
                                      );
                                    }
                                  }
                                },
                                icon: const Icon(
                                  Icons.visibility_outlined,
                                  size: 16,
                                ),
                                label: const Text('Özet'),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  final ctrl = TextEditingController();
                                  final ok = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: const Text('Davaya Borç Bağla'),
                                      content: TextField(
                                        controller: ctrl,
                                        decoration: const InputDecoration(
                                          labelText: 'Tahakkuk ID',
                                        ),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, false),
                                          child: const Text('Vazgeç'),
                                        ),
                                        FilledButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, true),
                                          child: const Text('Bağla'),
                                        ),
                                      ],
                                    ),
                                  );
                                  final tid = ctrl.text.trim();
                                  ctrl.dispose();
                                  if (ok != true || tid.isEmpty) return;
                                  try {
                                    await ref
                                        .read(apiClientProvider)
                                        .callRpc(
                                          'davayaTahakkukEkle',
                                          body: <String, dynamic>{
                                            'yapiId': key,
                                            'davaId': d['id'],
                                            'tahakkukId': tid,
                                          },
                                        );
                                    ref.invalidate(davalarProvider(key));
                                  } on ApiException catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(content: Text(e.userMessage)),
                                      );
                                    }
                                  }
                                },
                                icon: const Icon(Icons.link_outlined, size: 16),
                                label: const Text('Borç Bağla'),
                              ),
                              if (d['onerilen_durum'] != null) ...[
                                TextButton.icon(
                                  onPressed: () async {
                                    try {
                                      await ref
                                          .read(apiClientProvider)
                                          .callRpc(
                                            'avukatDavaOneriKararVer',
                                            body: <String, dynamic>{
                                              'yapiId': key,
                                              'davaId': d['id'],
                                              'onaylaMi': true,
                                            },
                                          );
                                      ref.invalidate(davalarProvider(key));
                                    } on ApiException catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(e.userMessage),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.check_circle_outline,
                                    size: 16,
                                  ),
                                  label: const Text('Öneriyi Onayla'),
                                ),
                                TextButton.icon(
                                  onPressed: () async {
                                    try {
                                      await ref
                                          .read(apiClientProvider)
                                          .callRpc(
                                            'avukatDavaOneriKararVer',
                                            body: <String, dynamic>{
                                              'yapiId': key,
                                              'davaId': d['id'],
                                              'onaylaMi': false,
                                            },
                                          );
                                      ref.invalidate(davalarProvider(key));
                                    } on ApiException catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(e.userMessage),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.cancel_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Öneriyi Reddet'),
                                ),
                              ],
                              TextButton.icon(
                                onPressed: () =>
                                    _masrafDialog(context, ref, key, d),
                                icon: const Icon(
                                  Icons.receipt_long_outlined,
                                  size: 16,
                                ),
                                label: const Text('Masraflar'),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  final bytes =
                                      await YasalPdfService.buildIcraOdemeEmriPdf(
                                        davaId: (d['id'] as String?) ?? '-',
                                        dosyaNo:
                                            (d['dosya_no'] as String?) ?? '-',
                                        mahkemeAdi:
                                            (d['mahkeme_adi'] as String?) ??
                                            '-',
                                        durum:
                                            (d['durum'] as String?) ??
                                            'hazirlik',
                                        bagliBorcSayisi:
                                            (d['bagli_tahakkuk_idleri']
                                                    as List?)
                                                ?.length ??
                                            0,
                                        toplamTutarKurus:
                                            (d['onerilen_masraf_kurus'] as num?)
                                                ?.toInt() ??
                                            0,
                                      );
                                  await Printing.layoutPdf(
                                    onLayout: (_) async => bytes,
                                  );
                                },
                                icon: const Icon(
                                  Icons.picture_as_pdf_outlined,
                                  size: 16,
                                ),
                                label: const Text('İcra Emri PDF'),
                              ),
                              TextButton.icon(
                                onPressed: () =>
                                    _durumGuncelle(context, ref, d),
                                icon: const Icon(Icons.edit_outlined, size: 16),
                                label: const Text('Durum Güncelle'),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  try {
                                    await ref
                                        .read(apiClientProvider)
                                        .callRpc(
                                          'davaKapat',
                                          body: <String, dynamic>{
                                            'yapiId': key,
                                            'davaId': d['id'],
                                            'durum': 'sonuclandi',
                                          },
                                        );
                                    ref.invalidate(davalarProvider(key));
                                  } on ApiException catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(content: Text(e.userMessage)),
                                      );
                                    }
                                  }
                                },
                                icon: const Icon(Icons.close, size: 16),
                                label: const Text('Davayı Kapat'),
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
      floatingActionButton: key.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: () => _yeniDava(context, ref),
              icon: const Icon(Icons.gavel_outlined),
              label: const Text('Yeni Dava'),
            )
          : null,
    );
  }
}
