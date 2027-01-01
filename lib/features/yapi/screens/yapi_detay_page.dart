import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_state_views.dart';
import '../../../core/widgets/global_top_bar_actions.dart';
import '../../finans/screens/finans_ozet_page.dart';
import '../../../core/widgets/rol_bilgi_bandi.dart';
import '../../kisiler/screens/kisiler_page.dart';
import '../models/yapi_models.dart';
import '../widgets/bolum_karti.dart';
import '../widgets/yapi_karti.dart';

final altBloklarListProvider = FutureProvider.autoDispose
    .family<List<Yapi>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Yapi>(
            'altBloklarListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: Yapi.fromSnakeJson,
          );
      return page.items;
    });

final bolumlerListProvider = FutureProvider.autoDispose
    .family<List<Bolum>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Bolum>(
            'bolumlerListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: Bolum.fromSnakeJson,
          );
      return page.items;
    });

/// `/yapi/:yapiId` — Site ise bağlı blokları (`YapiKarti`), blok/apartman ise
/// bölümleri (`BolumKarti`) listeler (`docs/06-ui-screens-ux.md`).
class YapiDetayPage extends ConsumerWidget {
  const YapiDetayPage({super.key, required this.yapiId, this.yapiAdi});

  final String yapiId;
  final String? yapiAdi;

  Future<void> _openBolumDuzenle(
    BuildContext context,
    WidgetRef ref,
    Bolum bolum,
  ) async {
    final kapiCtrl = TextEditingController(text: bolum.kapiNumarasi ?? '');
    final arsaCtrl = TextEditingController(text: '${bolum.arsaPayi}');
    DolulukDurumu doluluk = bolum.dolulukDurumu;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          title: Text('Bölüm ${bolum.bolumNumarasi} Düzenle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: kapiCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Kapı No / Etiket',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: arsaCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Arsa Payı'),
                ),
                const SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<DolulukDurumu>(
                  initialValue: doluluk,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Doluluk Durumu',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: DolulukDurumu.dolu,
                      child: Text('Dolu'),
                    ),
                    DropdownMenuItem(
                      value: DolulukDurumu.bos,
                      child: Text('Boş'),
                    ),
                    DropdownMenuItem(
                      value: DolulukDurumu.tadilatta,
                      child: Text('Tadilatta'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setStateDlg(() => doluluk = v);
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
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    final kapi = kapiCtrl.text.trim();
    final arsa = int.tryParse(arsaCtrl.text.trim());
    kapiCtrl.dispose();
    arsaCtrl.dispose();
    if (ok != true) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'bolumGuncelle',
            body: <String, dynamic>{
              'yapiId': bolum.yapiId,
              'bolumId': bolum.id,
              if (kapi.isNotEmpty) 'kapiNumarasi': kapi,
              if (arsa != null && arsa > 0) 'arsaPayi': arsa,
              'dolulukDurumu': doluluk.name,
            },
          );
      ref.invalidate(bolumlerListProvider(yapiId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bölüm bilgileri güncellendi.')),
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

  Future<void> _openBolumTekilBorc(
    BuildContext context,
    WidgetRef ref,
    Bolum bolum,
    String bolumEtiket,
  ) async {
    final tutarCtrl = TextEditingController();
    final acikCtrl = TextEditingController(text: '$bolumEtiket Aidat');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$bolumEtiket — Tekil Borçlandır'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: tutarCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Tutar (TL)',
                  hintText: '1.500,00',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: acikCtrl,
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
            child: const Text('Borç Yaz'),
          ),
        ],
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
            'tahakkukOlustur',
            mutasyonMu: true,
            body: <String, dynamic>{
              'yapiId': bolum.yapiId,
              'bolumId': bolum.id,
              'kaynakId': bolum.yapiId,
              'kaynakTuru': 'anaYapi',
              'kaynakAdi': yapiAdi?.trim().isNotEmpty == true
                  ? yapiAdi!.trim()
                  : 'Yapı Yönetimi',
              'hedefId': bolum.id,
              'hedefTuru': 'bolum',
              'hedefAdi': bolumEtiket,
              'tutarKurus': kurus,
              'kategori': 'Aidat',
              'kategoriKodu': 'aidat',
              'aciklama': acik,
              'sorumluKisiId': bolum.iletisimKisisiId,
              'sorumlulukTipi': 'malik',
            },
          );
      ref.invalidate(bolumlerListProvider(yapiId));
      ref.invalidate(finansOzetProvider(yapiId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$bolumEtiket için borç kaydedildi.')),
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

  Future<void> _openTopluSiteAidati(BuildContext context, WidgetRef ref) async {
    final tutarCtrl = TextEditingController();
    final aciklamaCtrl = TextEditingController(text: 'Aylık Site Aidatı Payı');
    DateTime sonOdeme = DateTime.now().add(const Duration(days: 15));

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          title: const Text('Tüm Bloklara Site Aidatı Yaz'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Toplam site aidatı, yönetilen ve harici yönetim olan tüm aktif bloklara eşit (Largest Remainder) dağıtılır.',
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: tutarCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Toplam Site Aidatı (TL)',
                    hintText: '30.000,00',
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
                    if (secilen != null) setStateDlg(() => sonOdeme = secilen);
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
              child: const Text('Oluştur'),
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
              'kategoriKodu': 'aidat',
              'aciklama': aciklama,
              'sonOdeme': sonOdemeIso,
            },
          );
      ref.invalidate(altBloklarListProvider(yapiId));
      ref.invalidate(finansOzetProvider(yapiId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${res['uretilenAdet'] ?? 0} blok için site aidatı tahakkuku oluşturuldu.',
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
    final asyncBloklar = ref.watch(altBloklarListProvider(yapiId));
    final baglam = ref.watch(kullaniciBaglamProvider).value;
    final yapiBaglam = baglam?.yapiBul(yapiId);
    final isAktifYonetici =
        (baglam?.isSistemYoneticisi ?? false) ||
        (yapiBaglam?.isYonetici ?? false);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);
    final title = (yapiAdi != null && yapiAdi!.trim().isNotEmpty)
        ? yapiAdi!.trim()
        : 'Yapı Özeti';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Blok Özeti',
            icon: const Icon(Icons.analytics_outlined),
            onPressed: () async {
              try {
                final res = await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'blokOzet',
                      body: <String, dynamic>{'yapiId': yapiId},
                    );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Blok: ${res['blokSayisi'] ?? 0} · Toplam Bölüm: ${res['bolumSayisi'] ?? 0}',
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
            tooltip: 'Blok Ekle',
            icon: const Icon(Icons.add_business_outlined),
            onPressed: () async {
              final ctrl = TextEditingController();
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Yeni Blok Ekle'),
                  content: TextField(
                    controller: ctrl,
                    decoration: const InputDecoration(labelText: 'Blok Adı'),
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
              final ad = ctrl.text.trim();
              ctrl.dispose();
              if (ok != true || ad.isEmpty) return;
              try {
                await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'blokOlustur',
                      body: <String, dynamic>{'ustYapiId': yapiId, 'ad': ad},
                    );
                ref.invalidate(altBloklarListProvider(yapiId));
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
            tooltip: 'Blok Notu Ekle',
            icon: const Icon(Icons.sticky_note_2_outlined),
            onPressed: () async {
              final ctrl = TextEditingController();
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Blok / Yapı Notu Ekle'),
                  content: TextField(
                    controller: ctrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Not Metni'),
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
              final metin = ctrl.text.trim();
              ctrl.dispose();
              if (ok != true || metin.length < 3) return;
              try {
                await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'blokNotuEkle',
                      body: <String, dynamic>{
                        'yapiId': yapiId,
                        'notMetni': metin,
                      },
                    );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Not kaydedildi.')),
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
            tooltip: 'Temsilci / Denetçi / Görevli Ekle',
            icon: const Icon(Icons.badge_outlined),
            onPressed: () async {
              final added = await showModalBottomSheet<bool>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (_) => _YapiGorevliEkleSheet(
                  yapiId: yapiId,
                  isBlok: yapiAdi?.contains('Blok') ?? false,
                ),
              );
              if (added == true) {
                ref.invalidate(kisilerOzetProvider(yapiId));
                ref.invalidate(kisilerOzetProvider(''));
                ref.invalidate(altBloklarListProvider(yapiId));
              }
            },
          ),
          IconButton(
            tooltip: 'Kurulum & Proaktif Rehber',
            icon: const Icon(Icons.checklist_outlined),
            onPressed: () => context.push('/yapi/$yapiId/kurulum'),
          ),
          IconButton(
            tooltip: 'Finans & Kasa',
            icon: const Icon(Icons.account_balance_wallet_outlined),
            onPressed: () => context.push('/yapi/$yapiId/finans'),
          ),
          IconButton(
            tooltip: 'Kişiler',
            icon: const Icon(Icons.people_outline),
            onPressed: () => context.push('/kisiler?yapiId=$yapiId'),
          ),
          IconButton(
            tooltip: 'Davetler',
            icon: const Icon(Icons.person_add_outlined),
            onPressed: () => context.push('/yapi/$yapiId/davetler'),
          ),
          IconButton(
            tooltip: 'Ayarlar',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/yapi/$yapiId/ayarlar'),
          ),
          GlobalTopBarActions(activeYapiId: yapiId),
        ],
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _YapiOzetPaneli(yapiId: yapiId)),
            SliverToBoxAdapter(
              child: asyncBloklar.when(
                loading: () => Padding(
                  padding: EdgeInsets.all(pad),
                  child: const AppLoadingSkeleton(itemCount: 3),
                ),
                error: (err, _) => Padding(
                  padding: EdgeInsets.all(pad),
                  child: AppErrorState(
                    error: err,
                    onRetry: () =>
                        ref.invalidate(altBloklarListProvider(yapiId)),
                  ),
                ),
                data: (bloklar) {
                  if (bloklar.isNotEmpty) {
                    return Padding(
                      padding: EdgeInsets.fromLTRB(
                        pad,
                        AppSpacing.sm,
                        pad,
                        AppSpacing.xl,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              Text(
                                'Bloklar (${bloklar.length})',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              if (isAktifYonetici)
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _openTopluSiteAidati(context, ref),
                                  icon: const Icon(
                                    Icons.receipt_long_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Tüm Bloklara Site Aidatı'),
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          for (var i = 0; i < bloklar.length; i++) ...[
                            if (i > 0) const SizedBox(height: AppSpacing.sm),
                            Builder(
                              builder: (context) {
                                final blok = bloklar[i];
                                final blokBaslik =
                                    yapiAdi != null &&
                                        yapiAdi!.trim().isNotEmpty
                                    ? '${yapiAdi!.trim()} - ${blok.ad}'
                                    : blok.ad;
                                return YapiKarti(
                                  yapi: blok,
                                  onTap: () {
                                    if (blok.hariciYonetimMi) {
                                      showModalBottomSheet<void>(
                                        context: context,
                                        isScrollControlled: true,
                                        useSafeArea: true,
                                        builder: (_) => _HariciBlokOzetSheet(
                                          siteId: yapiId,
                                          siteAdi:
                                              yapiAdi?.trim().isNotEmpty == true
                                              ? yapiAdi!.trim()
                                              : 'Site Yönetimi',
                                          blok: blok,
                                          baslik: blokBaslik,
                                          onChanged: () {
                                            ref.invalidate(
                                              altBloklarListProvider(yapiId),
                                            );
                                            ref.invalidate(
                                              finansOzetProvider(yapiId),
                                            );
                                          },
                                        ),
                                      );
                                      return;
                                    }
                                    context.push(
                                      '/yapi/${blok.id}?ad=${Uri.encodeComponent(blokBaslik)}',
                                    );
                                  },
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    );
                  }

                  final asyncBolumler = ref.watch(bolumlerListProvider(yapiId));
                  return asyncBolumler.when(
                    loading: () => Padding(
                      padding: EdgeInsets.all(pad),
                      child: const AppLoadingSkeleton(itemCount: 4),
                    ),
                    error: (err, _) => Padding(
                      padding: EdgeInsets.all(pad),
                      child: AppErrorState(
                        error: err,
                        onRetry: () =>
                            ref.invalidate(bolumlerListProvider(yapiId)),
                      ),
                    ),
                    data: (bolumler) {
                      if (bolumler.isEmpty) {
                        return Padding(
                          padding: EdgeInsets.all(pad),
                          child: const AppEmptyState(
                            title: 'Bölüm eklenmemiş.',
                            description:
                                'Bu yapı için henüz bölüm tanımlanmamış.',
                            icon: Icons.door_front_door_outlined,
                          ),
                        );
                      }
                      return Padding(
                        padding: EdgeInsets.fromLTRB(
                          pad,
                          AppSpacing.sm,
                          pad,
                          AppSpacing.xl,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Bölümler (${bolumler.length})',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            for (var i = 0; i < bolumler.length; i++) ...[
                              if (i > 0) const SizedBox(height: AppSpacing.sm),
                              Builder(
                                builder: (context) {
                                  final bolum = bolumler[i];
                                  final bolumEtiket = switch (bolum.tip) {
                                    BolumTipi.daire =>
                                      'Daire ${bolum.bolumNumarasi}',
                                    BolumTipi.isYeri =>
                                      'İş Yeri ${bolum.bolumNumarasi}',
                                    BolumTipi.ticariOrtakAlan =>
                                      'Ortak Alan ${bolum.bolumNumarasi}',
                                  };
                                  final bolumBaslik =
                                      yapiAdi != null &&
                                          yapiAdi!.trim().isNotEmpty
                                      ? '${yapiAdi!.trim()} - $bolumEtiket'
                                      : bolumEtiket;
                                  return BolumKarti(
                                    bolum: bolum,
                                    onTap: () => context.push(
                                      '/yapi/${bolum.yapiId}/bolum/${bolum.id}?ad=${Uri.encodeComponent(bolumBaslik)}',
                                    ),
                                    onAidatAkisi: isAktifYonetici
                                        ? () => showModalBottomSheet<void>(
                                            context: context,
                                            isScrollControlled: true,
                                            useSafeArea: true,
                                            builder: (_) =>
                                                _BolumAidatAkisiSheet(
                                                  yapiId: bolum.yapiId,
                                                  bolum: bolum,
                                                  baslik: bolumBaslik,
                                                  sadeceAcik: false,
                                                  onChanged: () {
                                                    ref.invalidate(
                                                      bolumlerListProvider(
                                                        yapiId,
                                                      ),
                                                    );
                                                    ref.invalidate(
                                                      finansOzetProvider(
                                                        yapiId,
                                                      ),
                                                    );
                                                  },
                                                  onTekilBorc: () =>
                                                      _openBolumTekilBorc(
                                                        context,
                                                        ref,
                                                        bolum,
                                                        bolumEtiket,
                                                      ),
                                                ),
                                          )
                                        : null,
                                    onDuzenle: isAktifYonetici
                                        ? () => _openBolumDuzenle(
                                            context,
                                            ref,
                                            bolum,
                                          )
                                        : null,
                                    onBorclandir: isAktifYonetici
                                        ? () => _openBolumTekilBorc(
                                            context,
                                            ref,
                                            bolum,
                                            bolumEtiket,
                                          )
                                        : null,
                                    onTahsilEt: isAktifYonetici
                                        ? () => showModalBottomSheet<void>(
                                            context: context,
                                            isScrollControlled: true,
                                            useSafeArea: true,
                                            builder: (_) => _BolumAidatAkisiSheet(
                                              yapiId: bolum.yapiId,
                                              bolum: bolum,
                                              baslik:
                                                  '$bolumBaslik — Ödeme / Tahsilat',
                                              sadeceAcik: true,
                                              onChanged: () {
                                                ref.invalidate(
                                                  bolumlerListProvider(yapiId),
                                                );
                                                ref.invalidate(
                                                  finansOzetProvider(yapiId),
                                                );
                                              },
                                              onTekilBorc: () =>
                                                  _openBolumTekilBorc(
                                                    context,
                                                    ref,
                                                    bolum,
                                                    bolumEtiket,
                                                  ),
                                            ),
                                          )
                                        : null,
                                    onTalepler: isAktifYonetici
                                        ? () => showModalBottomSheet<void>(
                                            context: context,
                                            isScrollControlled: true,
                                            useSafeArea: true,
                                            builder: (_) => _BolumTalepleriSheet(
                                              yapiId: bolum.yapiId,
                                              bolumId: bolum.id,
                                              baslik:
                                                  '$bolumBaslik — Talep / Arıza',
                                            ),
                                          )
                                        : null,
                                    onDavalar: isAktifYonetici
                                        ? () => showModalBottomSheet<void>(
                                            context: context,
                                            isScrollControlled: true,
                                            useSafeArea: true,
                                            builder: (_) => _BolumDavalariSheet(
                                              yapiId: bolum.yapiId,
                                              bolumId: bolum.id,
                                              baslik:
                                                  '$bolumBaslik — Dava / İcra',
                                            ),
                                          )
                                        : null,
                                  );
                                },
                              ),
                            ],
                          ],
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
      floatingActionButton:
          (!isAktifYonetici || (asyncBloklar.value?.isNotEmpty ?? false))
          ? null
          : FloatingActionButton.extended(
              onPressed: () async {
                final noCtrl = TextEditingController();
                final kapiCtrl = TextEditingController();
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Yeni Bölüm Ekle'),
                    content: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextField(
                            controller: noCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Bölüm No',
                              hintText: '11',
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          TextField(
                            controller: kapiCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Kapı No (Opsiyonel)',
                              hintText: '11',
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
                        child: const Text('Ekle'),
                      ),
                    ],
                  ),
                );
                final bolumNo = int.tryParse(noCtrl.text.trim());
                final kapiNo = kapiCtrl.text.trim();
                noCtrl.dispose();
                kapiCtrl.dispose();
                if (ok != true || bolumNo == null || bolumNo <= 0) return;

                try {
                  await ref
                      .read(apiClientProvider)
                      .callRpc(
                        'bolumOlustur',
                        body: <String, dynamic>{
                          'yapiId': yapiId,
                          'bolumNumarasi': bolumNo,
                          if (kapiNo.isNotEmpty) 'kapiNumarasi': kapiNo,
                          'arsaPayi': 1,
                          'tip': 'daire',
                        },
                      );
                  ref.invalidate(bolumlerListProvider(yapiId));
                } on ApiException catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(e.userMessage)));
                  }
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('Bölüm Ekle'),
            ),
    );
  }
}

class _YapiGorevliEkleSheet extends ConsumerStatefulWidget {
  const _YapiGorevliEkleSheet({required this.yapiId, required this.isBlok});

  final String yapiId;
  final bool isBlok;

  @override
  ConsumerState<_YapiGorevliEkleSheet> createState() =>
      _YapiGorevliEkleSheetState();
}

class _YapiGorevliEkleSheetState extends ConsumerState<_YapiGorevliEkleSheet> {
  final _formKey = GlobalKey<FormState>();
  final _adiCtrl = TextEditingController();
  final _iletisimCtrl = TextEditingController();
  final _tcknCtrl = TextEditingController();

  late String _rolTipi;
  String _gorevAlani = 'teknik';
  bool _submitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _rolTipi = widget.isBlok ? 'temsilci' : 'denetci';
  }

  @override
  void dispose() {
    _adiCtrl.dispose();
    _iletisimCtrl.dispose();
    _tcknCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    final rawPhone = _iletisimCtrl.text.trim();
    final normalizedPhone = rawPhone.isEmpty
        ? null
        : normalizeTelefonE164('+90$rawPhone');
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'yapiGorevliEkle',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'adi': _adiCtrl.text.trim(),
              'rolTipi': _rolTipi,
              'gorevAlani': _rolTipi == 'personel' ? _gorevAlani : null,
              'birincilIletisim': normalizedPhone,
              'tckn': _tcknCtrl.text.trim().isEmpty
                  ? null
                  : _tcknCtrl.text.trim(),
            },
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorText = e.userMessage);
    } catch (e, st) {
      debugPrint('Görevli ekleme hatası: $e\n$st');
      if (mounted) setState(() => _errorText = 'Kişi eklenemedi: $e');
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
                'Temsilci / Denetçi / Görevli Ekle',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                initialValue: _rolTipi,
                decoration: const InputDecoration(
                  labelText: 'Rol',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                items: [
                  if (widget.isBlok)
                    const DropdownMenuItem<String>(
                      value: 'temsilci',
                      child: Text('Blok Temsilcisi'),
                    ),
                  const DropdownMenuItem<String>(
                    value: 'denetci',
                    child: Text('Denetçi'),
                  ),
                  const DropdownMenuItem<String>(
                    value: 'yonetici',
                    child: Text('Yönetici'),
                  ),
                  const DropdownMenuItem<String>(
                    value: 'personel',
                    child: Text('Personel'),
                  ),
                  const DropdownMenuItem<String>(
                    value: 'tedarikci',
                    child: Text('Tedarikçi'),
                  ),
                  const DropdownMenuItem<String>(
                    value: 'avukat',
                    child: Text('Avukat'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _rolTipi = v);
                },
              ),
              if (_rolTipi == 'personel') ...[
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String>(
                  initialValue: _gorevAlani,
                  decoration: const InputDecoration(
                    labelText: 'Görev Alanı',
                    prefixIcon: Icon(Icons.work_outline),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'guvenlik',
                      child: Text('Güvenlik'),
                    ),
                    DropdownMenuItem(value: 'teknik', child: Text('Teknik')),
                    DropdownMenuItem(
                      value: 'temizlik',
                      child: Text('Temizlik'),
                    ),
                    DropdownMenuItem(value: 'danisma', child: Text('Danışma')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _gorevAlani = v);
                  },
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _adiCtrl,
                decoration: const InputDecoration(
                  labelText: 'Ad Soyad',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) => (v != null && v.trim().length >= 2)
                    ? null
                    : 'En az 2 karakter girin.',
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _iletisimCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Cep Telefonu (Opsiyonel)',
                  prefixText: '+90 ',
                  hintText: '505 555 44 55',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return null;
                  return normalizeTelefonE164('+90$t') != null
                      ? null
                      : '10 haneli geçerli telefon girin.';
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _tcknCtrl,
                keyboardType: TextInputType.number,
                maxLength: 11,
                decoration: const InputDecoration(
                  labelText: 'TCKN (Opsiyonel)',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return null;
                  return AppValidators.isValidTckn(t)
                      ? null
                      : 'Geçerli 11 haneli TCKN girin.';
                },
              ),
              if (_errorText != null) ...[
                const SizedBox(height: AppSpacing.xs),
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

/// Yapı detayı üst özet paneli: finansal durum, açık işler ve yaklaşan süreçler.
/// Hızlı navigasyon butonları sol menüde yer aldığı için burada yalnızca bilgi gösterilir.
class _YapiOzetPaneli extends ConsumerWidget {
  const _YapiOzetPaneli({required this.yapiId});

  final String yapiId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final baglam = ref.watch(kullaniciBaglamProvider).value;
    final yapiBaglam = baglam?.yapiBul(yapiId);
    final komutaAsync = ref.watch(yapiKomutaOzetiProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);
    final c = context.appColors;

    return Padding(
      padding: EdgeInsets.fromLTRB(pad, AppSpacing.sm, pad, AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (yapiBaglam?.hariciYonetimMi == true) ...[
            RolBilgiBandi.hariciBlok(),
            const SizedBox(height: AppSpacing.xs),
          ],
          komutaAsync.when(
            loading: () => const Card(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: AppSpacing.sm),
                    Text('Yapı özeti yükleniyor...'),
                  ],
                ),
              ),
            ),
            error: (_, _) => const SizedBox.shrink(),
            data: (data) {
              final tahsilat =
                  (data['tahsilatOrani'] as Map<String, dynamic>?) ??
                  const <String, dynamic>{};
              final acikIsler =
                  (data['acikIsler'] as Map<String, dynamic>?) ??
                  const <String, dynamic>{};
              final yaslandirma =
                  (data['yaslandirma'] as Map<String, dynamic>?) ??
                  const <String, dynamic>{};
              final surecler = ((data['yaklasanSurecler'] as List?) ?? const [])
                  .whereType<Map<String, dynamic>>()
                  .toList(growable: false);

              final yuzde = (tahsilat['yuzde'] as num?)?.toInt() ?? 0;
              final tahsilEdilen =
                  (tahsilat['tahsilEdilenKurus'] as num?)?.toInt() ?? 0;
              final toplamTahakkuk =
                  (tahsilat['toplamTahakkukKurus'] as num?)?.toInt() ?? 0;
              final borcsuz =
                  (tahsilat['borcsuzBolumSayisi'] as num?)?.toInt() ?? 0;
              final toplamBolum =
                  (tahsilat['toplamBolumSayisi'] as num?)?.toInt() ?? 0;

              final bekleyenDekont =
                  (acikIsler['bekleyenDekontSayisi'] as num?)?.toInt() ?? 0;
              final acilTalep =
                  (acikIsler['acilTalepSayisi'] as num?)?.toInt() ?? 0;
              final acikTalep =
                  (acikIsler['acikTalepSayisi'] as num?)?.toInt() ?? 0;

              final g1_30 = (yaslandirma['gun1_30Kurus'] as num?)?.toInt() ?? 0;
              final g31_60 =
                  (yaslandirma['gun31_60Kurus'] as num?)?.toInt() ?? 0;
              final g61_90 =
                  (yaslandirma['gun61_90Kurus'] as num?)?.toInt() ?? 0;
              final g90 = (yaslandirma['gun90PlusKurus'] as num?)?.toInt() ?? 0;
              final toplamGecikmis = g1_30 + g31_60 + g61_90 + g90;

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Yapı Özeti',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 600;
                          final itemWidth = wide
                              ? (constraints.maxWidth - (AppSpacing.xs * 3)) / 4
                              : (constraints.maxWidth - AppSpacing.xs) / 2;
                          return Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              _OzetKpiKutusu(
                                width: itemWidth,
                                icon: Icons.pie_chart_outline,
                                label: 'Tahsilat Oranı',
                                value: '%$yuzde',
                                note:
                                    '${formatKurusTL(tahsilEdilen)} / ${formatKurusTL(toplamTahakkuk)}',
                                color: c.brandText,
                                bgColor: Theme.of(
                                  context,
                                ).colorScheme.primaryContainer,
                                onTap: () =>
                                    context.push('/yapi/$yapiId/finans'),
                              ),
                              _OzetKpiKutusu(
                                width: itemWidth,
                                icon: Icons.warning_amber_outlined,
                                label: 'Gecikmiş Alacak',
                                value: formatKurusTL(toplamGecikmis),
                                note: 'Borçsuz: $borcsuz / $toplamBolum bölüm',
                                color: toplamGecikmis > 0
                                    ? c.dangerText
                                    : c.successText,
                                bgColor: toplamGecikmis > 0
                                    ? c.dangerContainer
                                    : c.successContainer,
                                onTap: () =>
                                    context.push('/yapi/$yapiId/finans'),
                              ),
                              _OzetKpiKutusu(
                                width: itemWidth,
                                icon: Icons.receipt_long_outlined,
                                label: 'Bekleyen Dekont',
                                value: '$bekleyenDekont',
                                note: bekleyenDekont > 0
                                    ? 'Onay bekliyor'
                                    : 'Tümü incelendi',
                                color: bekleyenDekont > 0
                                    ? c.warningText
                                    : c.successText,
                                bgColor: bekleyenDekont > 0
                                    ? c.warningContainer
                                    : c.successContainer,
                                onTap: () => context.push(
                                  '/yapi/$yapiId/odeme-bildirimleri',
                                ),
                              ),
                              _OzetKpiKutusu(
                                width: itemWidth,
                                icon: Icons.support_agent_outlined,
                                label: 'Açık / Acil Talep',
                                value: '$acikTalep ($acilTalep acil)',
                                note: acilTalep > 0
                                    ? 'Acil müdahale var'
                                    : 'Normal seyir',
                                color: acilTalep > 0
                                    ? c.dangerText
                                    : c.secondaryText,
                                bgColor: acilTalep > 0
                                    ? c.dangerContainer
                                    : Theme.of(context).scaffoldBackgroundColor,
                                onTap: () =>
                                    context.push('/yapi/$yapiId/operasyon'),
                              ),
                            ],
                          );
                        },
                      ),
                      if (toplamGecikmis > 0) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xxs,
                          children: [
                            if (g1_30 > 0)
                              _MiniEtiket('1–30g: ${formatKurusTL(g1_30)}'),
                            if (g31_60 > 0)
                              _MiniEtiket('31–60g: ${formatKurusTL(g31_60)}'),
                            if (g61_90 > 0)
                              _MiniEtiket('61–90g: ${formatKurusTL(g61_90)}'),
                            if (g90 > 0)
                              _MiniEtiket('90+g: ${formatKurusTL(g90)}'),
                          ],
                        ),
                      ],
                      if (surecler.isNotEmpty) ...[
                        const Divider(height: AppSpacing.lg),
                        Text(
                          'Takip Edilmesi Gereken Süreçler',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        for (final s in surecler.take(4))
                          InkWell(
                            borderRadius: AppRadius.controlBorder,
                            onTap: () {
                              final tur = '${s['tur'] ?? ''}';
                              if (tur == 'aidat' || tur == 'gider') {
                                context.push(
                                  '/yapi/$yapiId/periyodik-sablonlar',
                                );
                              } else if (tur == 'gorev') {
                                context.push('/yapi/$yapiId/finans');
                              } else {
                                context.push('/yapi/$yapiId/operasyon');
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 5,
                                horizontal: 4,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.event_note_outlined,
                                    size: 16,
                                    color: c.brandText,
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  Expanded(
                                    child: Text(
                                      '${s['baslik'] ?? ''}',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  Text(
                                    '${(s['kalanGun'] as num?)?.toInt() ?? 0} gün',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color:
                                          ((s['kalanGun'] as num?)?.toInt() ??
                                                  99) <=
                                              15
                                          ? c.warningText
                                          : c.secondaryText,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    Icons.chevron_right,
                                    size: 16,
                                    color: c.secondaryText,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _OzetKpiKutusu extends StatelessWidget {
  const _OzetKpiKutusu({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    required this.note,
    required this.color,
    required this.bgColor,
    required this.onTap,
  });

  final double width;
  final IconData icon;
  final String label;
  final String value;
  final String note;
  final Color color;
  final Color bgColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bgColor,
      borderRadius: AppRadius.controlBorder,
      child: InkWell(
        borderRadius: AppRadius.controlBorder,
        onTap: onTap,
        child: Container(
          width: width,
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                note,
                style: TextStyle(
                  fontSize: 11,
                  color: context.appColors.secondaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniEtiket extends StatelessWidget {
  const _MiniEtiket(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: AppRadius.controlBorder,
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Text(text, style: const TextStyle(fontSize: 11.5)),
    );
  }
}

/// Harici yönetim bloğunun KVKK-izole **Site <-> Blok cari özeti** paneli.
/// İç bölümler, sakinler ve blok defterleri kesinlikle gösterilmez.
class _HariciBlokOzetSheet extends ConsumerStatefulWidget {
  const _HariciBlokOzetSheet({
    required this.siteId,
    required this.siteAdi,
    required this.blok,
    required this.baslik,
    required this.onChanged,
  });

  final String siteId;
  final String siteAdi;
  final Yapi blok;
  final String baslik;
  final VoidCallback onChanged;

  @override
  ConsumerState<_HariciBlokOzetSheet> createState() =>
      _HariciBlokOzetSheetState();
}

class _HariciBlokOzetSheetState extends ConsumerState<_HariciBlokOzetSheet> {
  Map<String, dynamic>? _ozet;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'hariciBlokSiteOzeti',
            body: <String, dynamic>{
              'siteId': widget.siteId,
              'blokId': widget.blok.id,
            },
          );
      if (mounted) {
        setState(() {
          _ozet = res;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  Future<void> _siteAidatiYaz() async {
    final tutarCtrl = TextEditingController();
    final aciklamaCtrl = TextEditingController(
      text: '${widget.blok.ad} Site Aidatı Payı',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Site Aidatı Tahakkuku Yaz'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: tutarCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Tutar (TL)',
                  hintText: '5.000,00',
                ),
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
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    final aciklama = aciklamaCtrl.text.trim();
    tutarCtrl.dispose();
    aciklamaCtrl.dispose();
    if (ok != true || kurus <= 0 || aciklama.isEmpty || !mounted) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'tahakkukOlustur',
            mutasyonMu: true,
            body: <String, dynamic>{
              'yapiId': widget.siteId,
              'kaynakId': widget.siteId,
              'kaynakTuru': 'topluYapi',
              'kaynakAdi': widget.siteAdi,
              'hedefId': widget.blok.id,
              'hedefTuru': 'blok',
              'hedefAdi': widget.blok.ad,
              'tutarKurus': kurus,
              'kategori': 'Aidat',
              'kategoriKodu': 'aidat',
              'aciklama': aciklama,
              'sorumlulukTipi': 'yapi',
            },
          );
      widget.onChanged();
      await _yukle();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Blok için site aidatı tahakkuku oluşturuldu.'),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _tahsilatAl(
    Map<String, dynamic> tahakkuk,
    List<Map<String, dynamic>> cuzdanlar,
  ) async {
    if (cuzdanlar.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sitede aktif kasa/banka cüzdanı bulunamadı.'),
        ),
      );
      return;
    }
    String cuzdanId = '${cuzdanlar.first['id']}';
    final bakiye = (tahakkuk['guncelBakiyeKurus'] as num?)?.toInt() ?? 0;
    final tutarCtrl = TextEditingController(
      text: (bakiye / 100).toStringAsFixed(2).replaceAll('.', ','),
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          title: const Text('Site Aidatı Tahsilatı'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: cuzdanId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Site Cüzdanı'),
                  items: cuzdanlar
                      .map(
                        (w) => DropdownMenuItem(
                          value: '${w['id']}',
                          child: Text('${w['gorunenAd'] ?? ''}'),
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
                  decoration: const InputDecoration(labelText: 'Tutar (TL)'),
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
    if (ok != true || kurus <= 0 || !mounted) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'tahsilatOlustur',
            mutasyonMu: true,
            body: <String, dynamic>{
              'yapiId': widget.siteId,
              'tahakkukId': tahakkuk['id'],
              'cuzdanId': cuzdanId,
              'tutarKurus': kurus,
              'yontem': 'bankaHavale',
              'aciklama': '${widget.blok.ad} site aidatı ödemesi',
            },
          );
      widget.onChanged();
      await _yukle();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Site aidatı tahsilatı kaydedildi.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final tahakkuklar = ((_ozet?['tahakkuklar'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final cuzdanlar = ((_ozet?['cuzdanlar'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final acik = (_ozet?['acikAlacakKurus'] as num?)?.toInt() ?? 0;
    final gecikmis = (_ozet?['gecikmisAlacakKurus'] as num?)?.toInt() ?? 0;
    final tahsil = (_ozet?['tahsilEdilenKurus'] as num?)?.toInt() ?? 0;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (ctx, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(widget.baslik, style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
              borderRadius: AppRadius.controlBorder,
              border: Border.all(color: Theme.of(ctx).dividerColor),
            ),
            child: const Text(
              'Harici yönetim izolasyonu aktif: İç bölümler, sakinler ve blok defterleri gizlidir. Yalnızca Site ↔ Blok aidat/cari özeti görüntülenir.',
              style: TextStyle(fontSize: 12.5),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (_loading)
            const AppLoadingSkeleton(itemCount: 3)
          else if (_error != null)
            AppErrorState(error: _error!, onRetry: _yukle)
          else ...[
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                _MiniOzetKart(
                  label: 'Açık Site Payı',
                  value: formatKurusTL(acik),
                  color: c.brandText,
                ),
                _MiniOzetKart(
                  label: 'Gecikmiş',
                  value: formatKurusTL(gecikmis),
                  color: gecikmis > 0 ? c.dangerText : c.secondaryText,
                ),
                _MiniOzetKart(
                  label: 'Tahsil Edilen',
                  value: formatKurusTL(tahsil),
                  color: c.successText,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                FilledButton.icon(
                  onPressed: _siteAidatiYaz,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Site Aidatı Yaz'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    context.push('/yapi/${widget.siteId}/finans');
                  },
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: const Text('Site Finansı'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Site Aidatı Hareketleri (${tahakkuklar.length})',
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            if (tahakkuklar.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Text(
                  'Bu blok için henüz site aidatı tahakkuku oluşturulmamış.',
                ),
              )
            else
              for (final t in tahakkuklar) ...[
                Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${t['aciklama'] ?? ''}',
                          style: Theme.of(ctx).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xxs,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            Text(
                              'Tutar: ${formatKurusTL((t['tutarKurus'] as num?)?.toInt() ?? 0)}',
                              style: TextStyle(color: c.secondaryText),
                            ),
                            Text(
                              'Kalan: ${formatKurusTL((t['guncelBakiyeKurus'] as num?)?.toInt() ?? 0)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: t['geciktiMi'] == true
                                    ? c.dangerText
                                    : c.brandText,
                              ),
                            ),
                          ],
                        ),
                        if (t['aktifMi'] == true &&
                            ((t['guncelBakiyeKurus'] as num?)?.toInt() ?? 0) >
                                0)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () => _tahsilatAl(t, cuzdanlar),
                              icon: const Icon(
                                Icons.payments_outlined,
                                size: 16,
                              ),
                              label: const Text('Tahsilat Al'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
          ],
        ],
      ),
    );
  }
}

class _MiniOzetKart extends StatelessWidget {
  const _MiniOzetKart({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        borderRadius: AppRadius.controlBorder,
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              color: context.appColors.secondaryText,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bölüme özel Aidat Akışı (`sadeceAcik = false`) ve Ödeme / Tahsilat
/// (`sadeceAcik = true`) paneli.
class _BolumAidatAkisiSheet extends ConsumerStatefulWidget {
  const _BolumAidatAkisiSheet({
    required this.yapiId,
    required this.bolum,
    required this.baslik,
    required this.sadeceAcik,
    required this.onChanged,
    required this.onTekilBorc,
  });

  final String yapiId;
  final Bolum bolum;
  final String baslik;
  final bool sadeceAcik;
  final VoidCallback onChanged;
  final VoidCallback onTekilBorc;

  @override
  ConsumerState<_BolumAidatAkisiSheet> createState() =>
      _BolumAidatAkisiSheetState();
}

class _BolumAidatAkisiSheetState extends ConsumerState<_BolumAidatAkisiSheet> {
  Map<String, dynamic>? _data;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'bolumAidatAkisiGetir',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'bolumId': widget.bolum.id,
            },
          );
      if (mounted) {
        setState(() {
          _data = res;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  Future<void> _islemYap(
    Map<String, dynamic> tah,
    List<Map<String, dynamic>> cuzdanlar,
    bool tahsilatMi,
  ) async {
    if (cuzdanlar.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aktif kasa/banka cüzdanı bulunamadı.')),
      );
      return;
    }
    String cuzdanId = '${cuzdanlar.first['id']}';
    final bakiye = (tah['guncel_bakiye_kurus'] as num?)?.toInt() ?? 0;
    final tutarCtrl = TextEditingController(
      text: (bakiye / 100).toStringAsFixed(2).replaceAll('.', ','),
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(tahsilatMi ? 'Bölümden Tahsilat Al' : 'Bölüme Ödeme Yap'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: cuzdanId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Cüzdan'),
                  items: cuzdanlar
                      .map(
                        (w) => DropdownMenuItem(
                          value: '${w['id']}',
                          child: Text('${w['gorunen_ad'] ?? ''}'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => cuzdanId = v);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: tutarCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Tutar (TL)'),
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
              child: Text(tahsilatMi ? 'Tahsil Et' : 'Öde'),
            ),
          ],
        ),
      ),
    );
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    tutarCtrl.dispose();
    if (ok != true || kurus <= 0 || !mounted) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'tahsilatOlustur',
            mutasyonMu: true,
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'tahakkukId': tah['id'],
              'cuzdanId': cuzdanId,
              'tutarKurus': kurus,
              'yontem': 'bankaHavale',
              'aciklama': tahsilatMi
                  ? 'Bölüm ${widget.bolum.bolumNumarasi} tahsilatı'
                  : 'Bölüm ${widget.bolum.bolumNumarasi} ödemesi',
            },
          );
      widget.onChanged();
      await _yukle();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tahsilatMi ? 'Tahsilat kaydedildi.' : 'Ödeme kaydedildi.',
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final tumTah = ((_data?['tahakkuklar'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final tahakkuklar = widget.sadeceAcik
        ? tumTah
              .where(
                (t) =>
                    t['aktif_mi'] == true &&
                    t['ters_kayit_mi'] != true &&
                    t['ters_kayitla_kapatildi_mi'] != true &&
                    ((t['guncel_bakiye_kurus'] as num?)?.toInt() ?? 0) > 0,
              )
              .toList()
        : tumTah;
    final tahsilatlar = ((_data?['tahsilatlar'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final cuzdanlar = ((_data?['cuzdanlar'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final acikBorc = (_data?['acikBorcKurus'] as num?)?.toInt() ?? 0;
    final acikAlacak = (_data?['acikAlacakKurus'] as num?)?.toInt() ?? 0;
    final toplamTah = (_data?['toplamTahsilatKurus'] as num?)?.toInt() ?? 0;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.74,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (ctx, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(widget.baslik, style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          if (_loading)
            const AppLoadingSkeleton(itemCount: 3)
          else if (_error != null)
            AppErrorState(error: _error!, onRetry: _yukle)
          else ...[
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                _MiniOzetKart(
                  label: 'Açık Borç',
                  value: formatKurusTL(acikBorc),
                  color: acikBorc > 0 ? c.dangerText : c.secondaryText,
                ),
                if (acikAlacak > 0)
                  _MiniOzetKart(
                    label: 'Daireye Ödenecek',
                    value: formatKurusTL(acikAlacak),
                    color: c.cautionText,
                  ),
                if (!widget.sadeceAcik)
                  _MiniOzetKart(
                    label: 'Toplam Ödenen',
                    value: formatKurusTL(toplamTah),
                    color: c.successText,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              widget.sadeceAcik
                  ? 'Açık Borç / Ödenecek Kalemler (${tahakkuklar.length})'
                  : 'Tahakkuklar (${tahakkuklar.length})',
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            if (tahakkuklar.isEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Text(
                  widget.sadeceAcik
                      ? 'Bu bölümün açık borcu veya ödenecek payı bulunmuyor.'
                      : 'Bu bölüm için henüz tahakkuk kaydı yok.',
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onTekilBorc();
                  },
                  icon: const Icon(Icons.note_add_outlined, size: 18),
                  label: const Text('Tekil Borç Yaz'),
                ),
              ),
            ] else
              for (final t in tahakkuklar) ...[
                Builder(
                  builder: (_) {
                    final gelirMi = '${t['kaynak_id']}' == widget.yapiId;
                    final kalan =
                        (t['guncel_bakiye_kurus'] as num?)?.toInt() ?? 0;
                    final acik =
                        t['aktif_mi'] == true &&
                        t['ters_kayit_mi'] != true &&
                        t['ters_kayitla_kapatildi_mi'] != true &&
                        kalan > 0;
                    return Card(
                      child: Padding(
                        padding: AppSpacing.cardPadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              '${t['aciklama'] ?? ''}',
                              style: Theme.of(ctx).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.xxs,
                              alignment: WrapAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${gelirMi ? 'Borç' : 'Ödenecek Pay'}: ${formatKurusTL((t['tutar_kurus'] as num?)?.toInt() ?? 0)}',
                                  style: TextStyle(color: c.secondaryText),
                                ),
                                Text(
                                  'Kalan: ${formatKurusTL(kalan)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: acik
                                        ? (gelirMi
                                              ? c.dangerText
                                              : c.cautionText)
                                        : c.successText,
                                  ),
                                ),
                              ],
                            ),
                            if (acik)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  onPressed: () =>
                                      _islemYap(t, cuzdanlar, gelirMi),
                                  icon: Icon(
                                    gelirMi
                                        ? Icons.payments_outlined
                                        : Icons.outbound_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    gelirMi ? 'Tahsilat Al' : 'Ödeme Yap',
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
            if (!widget.sadeceAcik && tahsilatlar.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Tahsilat / Ödeme Geçmişi (${tahsilatlar.length})',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              for (final th in tahsilatlar) ...[
                Card(
                  child: ListTile(
                    title: Text(
                      formatKurusTL((th['tutar_kurus'] as num?)?.toInt() ?? 0),
                    ),
                    subtitle: Text(
                      '${th['kaynak_cuzdan_adi'] ?? ''} → ${th['hedef_cuzdan_adi'] ?? ''}\n${th['aciklama'] ?? ''}',
                    ),
                    isThreeLine: true,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

/// Bölüme özel eski + yeni talep / arıza kayıtları paneli.
class _BolumTalepleriSheet extends ConsumerStatefulWidget {
  const _BolumTalepleriSheet({
    required this.yapiId,
    required this.bolumId,
    required this.baslik,
  });

  final String yapiId;
  final String bolumId;
  final String baslik;

  @override
  ConsumerState<_BolumTalepleriSheet> createState() =>
      _BolumTalepleriSheetState();
}

class _BolumTalepleriSheetState extends ConsumerState<_BolumTalepleriSheet> {
  List<Map<String, dynamic>> _items = const [];
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'bolumTalepleriListele',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'bolumId': widget.bolumId,
            },
          );
      if (mounted) {
        setState(() {
          _items = ((res['items'] as List?) ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (ctx, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(widget.baslik, style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          if (_loading)
            const AppLoadingSkeleton(itemCount: 3)
          else if (_error != null)
            AppErrorState(error: _error!, onRetry: _yukle)
          else if (_items.isEmpty)
            const Text('Bu bölüme ait talep veya arıza kaydı yok.')
          else
            for (final item in _items) ...[
              Card(
                child: ListTile(
                  title: Text('${item['baslik'] ?? ''}'),
                  subtitle: Text(
                    '${item['kategori'] ?? ''} · ${item['oncelik'] ?? ''} · ${item['durum'] ?? ''}\n${item['aciklama'] ?? ''}',
                  ),
                  isThreeLine: true,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
        ],
      ),
    );
  }
}

/// Bölüme özel eski + yeni dava / icra kayıtları paneli.
class _BolumDavalariSheet extends ConsumerStatefulWidget {
  const _BolumDavalariSheet({
    required this.yapiId,
    required this.bolumId,
    required this.baslik,
  });

  final String yapiId;
  final String bolumId;
  final String baslik;

  @override
  ConsumerState<_BolumDavalariSheet> createState() =>
      _BolumDavalariSheetState();
}

class _BolumDavalariSheetState extends ConsumerState<_BolumDavalariSheet> {
  List<Map<String, dynamic>> _items = const [];
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'bolumDavalariListele',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'bolumId': widget.bolumId,
            },
          );
      if (mounted) {
        setState(() {
          _items = ((res['items'] as List?) ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (ctx, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(widget.baslik, style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          if (_loading)
            const AppLoadingSkeleton(itemCount: 3)
          else if (_error != null)
            AppErrorState(error: _error!, onRetry: _yukle)
          else if (_items.isEmpty)
            const Text('Bu bölüme ait dava veya icra kaydı yok.')
          else
            for (final item in _items) ...[
              Card(
                child: ListTile(
                  title: Text(
                    (item['dosya_no'] as String?)?.isNotEmpty == true
                        ? 'Dosya: ${item['dosya_no']}'
                        : 'Dosya No Girilmemiş',
                  ),
                  subtitle: Text(
                    '${item['mahkeme_adi'] ?? 'Mahkeme belirtilmemiş'} · ${item['durum'] ?? ''}',
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
        ],
      ),
    );
  }
}
