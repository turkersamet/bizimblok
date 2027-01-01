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

Future<List<Map<String, dynamic>>> _fetchItems(
  Ref ref,
  String rpc,
  String yapiId,
) async {
  final res = await ref
      .read(apiClientProvider)
      .callRpc(rpc, body: <String, dynamic>{'yapiId': yapiId});
  final raw = res['items'];
  if (raw is! List) return const [];
  return raw.whereType<Map<String, dynamic>>().toList(growable: false);
}

final _personelGorevlerProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>(
      (ref, yapiId) => _fetchItems(ref, 'personelGorevleriListele', yapiId),
    );

final _tedarikciIslerProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>(
      (ref, yapiId) => _fetchItems(ref, 'tedarikciIsEmirleriListele', yapiId),
    );

final _durusmalarProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>(
      (ref, yapiId) => _fetchItems(ref, 'davaDurusmalarListele', yapiId),
    );

final _vekaletlerProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>(
      (ref, yapiId) => _fetchItems(ref, 'vekaletlerListele', yapiId),
    );

final _hayatiBilgilerProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>(
      (ref, yapiId) => _fetchItems(ref, 'hayatiBilgilerListele', yapiId),
    );

final _tasinmaTalepleriProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>(
      (ref, yapiId) => _fetchItems(ref, 'tasinmaTalepleriListele', yapiId),
    );

final _ortakAlanKurallariProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>(
      (ref, yapiId) => _fetchItems(ref, 'ortakAlanKurallariListele', yapiId),
    );

/// 5 modül için canlı listeleme, durum güncelleme ve pasifleme/iptal ekranı.
class CrudYonetimPage extends ConsumerWidget {
  const CrudYonetimPage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _callAction(
    BuildContext context,
    WidgetRef ref,
    String rpc,
    Map<String, dynamic> body,
    VoidCallback onSuccess,
  ) async {
    try {
      await ref.read(apiClientProvider).callRpc(rpc, body: body);
      onSuccess();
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
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Yönetim Merkezi (CRUD)'),
          actions: [
            IconButton(
              tooltip: 'Tedarikçi Cari Ekstre',
              icon: const Icon(Icons.account_balance_wallet_outlined),
              onPressed: () async {
                try {
                  final res = await ref
                      .read(apiClientProvider)
                      .callRpc(
                        'tedarikciCariEkstre',
                        body: <String, dynamic>{
                          'yapiId': yapiId,
                          'firmaAdi': '',
                        },
                      );
                  if (!context.mounted) return;
                  showDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Tedarikçi Cari Özeti'),
                      content: Text(
                        'Toplam Hakediş: ${formatKurusTL((res['toplamHakedisKurus'] as num?)?.toInt() ?? 0)}\n'
                        'Ödenen: ${formatKurusTL((res['odenenKurus'] as num?)?.toInt() ?? 0)}\n'
                        'Kalan Alacak: ${formatKurusTL((res['kalanAlacakKurus'] as num?)?.toInt() ?? 0)}\n'
                        'Aktif Sözleşme: ${res['aktifSozlesmeSayisi'] ?? 0}',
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
              tooltip: 'Tedarikçi Ödeme Hatırlatması',
              icon: const Icon(Icons.notifications_active_outlined),
              onPressed: () async {
                try {
                  await ref
                      .read(apiClientProvider)
                      .callRpc(
                        'tedarikciHatirlatmaGonder',
                        body: <String, dynamic>{
                          'yapiId': yapiId,
                          'firmaAdi': 'Tedarikçi Firma',
                        },
                      );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Ödeme hatırlatması yönetime iletildi.'),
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
            PopupMenuButton<String>(
              tooltip: 'Tedarikçi Ek Araçlar',
              onSelected: (val) async {
                final api = ref.read(apiClientProvider);
                try {
                  if (val == 'coklu_site') {
                    final res = await api.callRpc(
                      'tedarikciCokluSitePaneli',
                      body: const <String, dynamic>{'firmaAdi': ''},
                    );
                    final items = (res['items'] as List?) ?? const [];
                    if (!context.mounted) return;
                    showDialog<void>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Çoklu Site Tedarikçi Paneli'),
                        content: SingleChildScrollView(
                          child: Text(
                            items.isEmpty
                                ? 'Bağlı yapı bulunamadı.'
                                : items
                                      .whereType<Map<String, dynamic>>()
                                      .map(
                                        (e) =>
                                            '${e['yapiAdi']}: ${e['acikIsEmriSayisi']} açık iş · '
                                            '30g sözleşme: ${e['yaklasanSozlesme30Gun']} · '
                                            'Alacak: ${formatKurusTL((e['kalanAlacakKurus'] as num?)?.toInt() ?? 0)}',
                                      )
                                      .join('\n'),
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
                  } else if (val == 'yenileme') {
                    final res = await api.callRpc(
                      'belgeYenilemeUyarilari',
                      body: <String, dynamic>{'yapiId': yapiId},
                    );
                    if (!context.mounted) return;
                    showDialog<void>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Sözleşme Yenileme Uyarıları'),
                        content: Text(
                          'Toplam Belge: ${res['toplamBelge'] ?? 0}\n'
                          '30 gün içinde biten: ${res['yaklasanSozlesme30Gun'] ?? 0}\n'
                          '7 gün içinde biten: ${res['yaklasanSozlesme7Gun'] ?? 0}',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Kapat'),
                          ),
                        ],
                      ),
                    );
                  } else if (val == 'gizlilik') {
                    final res = await api.callRpc(
                      'tedarikciGizlilikKontrol',
                      body: <String, dynamic>{'yapiId': yapiId},
                    );
                    if (!context.mounted) return;
                    showDialog<void>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Gizlilik & RLS Doğrulama'),
                        content: Text(
                          'RLS Koruma: ${res['rlsKorumaAktifMi'] == true ? 'Aktif' : 'Pasif'}\n'
                          'Aktif Yönetici Erişimi: ${res['aktifYoneticiMi'] == true ? 'Evet' : 'Hayır'}\n'
                          '${res['erisimPolitikasi'] ?? ''}',
                        ),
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
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'coklu_site',
                  child: Text('Çoklu Site Paneli'),
                ),
                PopupMenuItem(
                  value: 'yenileme',
                  child: Text('Sözleşme Yenileme Uyarıları'),
                ),
                PopupMenuItem(
                  value: 'gizlilik',
                  child: Text('Gizlilik & RLS Kontrolü'),
                ),
              ],
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Personel Görev'),
              Tab(text: 'Tedarikçi İş'),
              Tab(text: 'Duruşma'),
              Tab(text: 'Vekalet'),
              Tab(text: 'Bina / Taşınma / Alan'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              // 1. Personel Görev Listesi
              _ListTab(
                asyncItems: ref.watch(_personelGorevlerProvider(yapiId)),
                emptyText: 'Kayıtlı personel görevi yok.',
                padding: pad,
                onRetry: () =>
                    ref.invalidate(_personelGorevlerProvider(yapiId)),
                itemBuilder: (item) => Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: AppSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${item['baslik'] ?? ''}',
                              style: AppTypography.body(
                                c.brandText,
                                weight: FontWeight.w600,
                              ),
                            ),
                            AppStatusChip(
                              label: '${item['durum'] ?? 'bekliyor'}',
                              tone: item['durum'] == 'tamamlandi'
                                  ? AppStatusTone.success
                                  : AppStatusTone.info,
                            ),
                          ],
                        ),
                        Text(
                          'Alan: ${item['gorevAlani']} · Öncelik: ${item['oncelik']}',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                        Wrap(
                          spacing: AppSpacing.xs,
                          children: [
                            TextButton(
                              onPressed: () => _callAction(
                                context,
                                ref,
                                'personelGorevDurumGuncelle',
                                {
                                  'yapiId': yapiId,
                                  'gorevId': item['id'],
                                  'durum': 'islemde',
                                },
                                () => ref.invalidate(
                                  _personelGorevlerProvider(yapiId),
                                ),
                              ),
                              child: const Text('İşleme Al'),
                            ),
                            TextButton(
                              onPressed: () => _callAction(
                                context,
                                ref,
                                'personelGorevDurumGuncelle',
                                {
                                  'yapiId': yapiId,
                                  'gorevId': item['id'],
                                  'durum': 'tamamlandi',
                                },
                                () => ref.invalidate(
                                  _personelGorevlerProvider(yapiId),
                                ),
                              ),
                              child: const Text('Tamamlandı'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // 2. Tedarikçi İş Emirleri
              _ListTab(
                asyncItems: ref.watch(_tedarikciIslerProvider(yapiId)),
                emptyText: 'Kayıtlı tedarikçi iş emri yok.',
                padding: pad,
                onRetry: () => ref.invalidate(_tedarikciIslerProvider(yapiId)),
                itemBuilder: (item) => Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: AppSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${item['baslik'] ?? ''}',
                              style: AppTypography.body(
                                c.brandText,
                                weight: FontWeight.w600,
                              ),
                            ),
                            AppStatusChip(
                              label: '${item['durum'] ?? 'atandi'}',
                              tone: item['durum'] == 'onaylandi'
                                  ? AppStatusTone.success
                                  : AppStatusTone.warning,
                            ),
                          ],
                        ),
                        Text(
                          'Firma: ${item['tedarikciAdi']}',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                        if ((item['konumDetay'] as String?)?.isNotEmpty == true)
                          Text(
                            'Konum: ${item['konumDetay']}',
                            style: AppTypography.meta(c.secondaryText),
                          ),
                        if ((item['iletisimKisi'] as String?)?.isNotEmpty ==
                            true)
                          Text(
                            'İletişim: ${item['iletisimKisi']}',
                            style: AppTypography.meta(c.secondaryText),
                          ),
                        if ((item['fotografUrl'] as String?)?.isNotEmpty ==
                            true)
                          Text(
                            'Fotoğraf eki mevcut',
                            style: AppTypography.meta(c.brandText),
                          ),
                        Wrap(
                          spacing: AppSpacing.xs,
                          children: [
                            TextButton(
                              onPressed: () async {
                                final konumCtrl = TextEditingController(
                                  text: '${item['konumDetay'] ?? ''}',
                                );
                                final iletCtrl = TextEditingController(
                                  text: '${item['iletisimKisi'] ?? ''}',
                                );
                                final fotoCtrl = TextEditingController(
                                  text: '${item['fotografUrl'] ?? ''}',
                                );
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('İş Emri Saha Detayı'),
                                    content: SingleChildScrollView(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          TextField(
                                            controller: konumCtrl,
                                            decoration: const InputDecoration(
                                              labelText:
                                                  'Adres / Blok / Ortak Alan',
                                            ),
                                          ),
                                          const SizedBox(height: AppSpacing.xs),
                                          TextField(
                                            controller: iletCtrl,
                                            decoration: const InputDecoration(
                                              labelText: 'Saha İletişim Kişisi',
                                            ),
                                          ),
                                          const SizedBox(height: AppSpacing.xs),
                                          TextField(
                                            controller: fotoCtrl,
                                            decoration: const InputDecoration(
                                              labelText:
                                                  'Fotoğraf URL (isteğe bağlı)',
                                            ),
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
                                );
                                if (ok == true && context.mounted) {
                                  await _callAction(
                                    context,
                                    ref,
                                    'tedarikciIsEmriDetayGuncelle',
                                    {
                                      'yapiId': yapiId,
                                      'isEmriId': item['id'],
                                      'konumDetay': konumCtrl.text.trim(),
                                      'iletisimKisi': iletCtrl.text.trim(),
                                      'fotografUrl': fotoCtrl.text.trim(),
                                    },
                                    () => ref.invalidate(
                                      _tedarikciIslerProvider(yapiId),
                                    ),
                                  );
                                }
                                konumCtrl.dispose();
                                iletCtrl.dispose();
                                fotoCtrl.dispose();
                              },
                              child: const Text('Saha Detayı'),
                            ),
                            TextButton(
                              onPressed: () => _callAction(
                                context,
                                ref,
                                'tedarikciIsEmriDurumGuncelle',
                                {
                                  'yapiId': yapiId,
                                  'isEmriId': item['id'],
                                  'durum': 'kabulEdildi',
                                },
                                () => ref.invalidate(
                                  _tedarikciIslerProvider(yapiId),
                                ),
                              ),
                              child: const Text('Kabul Et'),
                            ),
                            TextButton(
                              onPressed: () => _callAction(
                                context,
                                ref,
                                'tedarikciIsEmriDurumGuncelle',
                                {
                                  'yapiId': yapiId,
                                  'isEmriId': item['id'],
                                  'durum': 'tamamlandi',
                                },
                                () => ref.invalidate(
                                  _tedarikciIslerProvider(yapiId),
                                ),
                              ),
                              child: const Text('Tamamlandı'),
                            ),
                            TextButton(
                              onPressed: () => _callAction(
                                context,
                                ref,
                                'tedarikciIsEmriDurumGuncelle',
                                {
                                  'yapiId': yapiId,
                                  'isEmriId': item['id'],
                                  'durum': 'onaylandi',
                                },
                                () => ref.invalidate(
                                  _tedarikciIslerProvider(yapiId),
                                ),
                              ),
                              child: const Text('Onayla'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // 3. Duruşma Takvimi
              _ListTab(
                asyncItems: ref.watch(_durusmalarProvider(yapiId)),
                emptyText: 'Kayıtlı duruşma / süre notu yok.',
                padding: pad,
                onRetry: () => ref.invalidate(_durusmalarProvider(yapiId)),
                itemBuilder: (item) => Card(
                  child: ListTile(
                    title: Text('${item['baslik'] ?? ''}'),
                    subtitle: Text(
                      'Tarih: ${item['tarih'] ?? ''} ${item['notMetni'] ?? ''}',
                    ),
                  ),
                ),
              ),
              // 4. Genel Kurul Vekaletleri
              _ListTab(
                asyncItems: ref.watch(_vekaletlerProvider(yapiId)),
                emptyText: 'Kayıtlı vekaletname yok.',
                padding: pad,
                onRetry: () => ref.invalidate(_vekaletlerProvider(yapiId)),
                itemBuilder: (item) {
                  final aktif = item['durum'] == 'aktif';
                  return Card(
                    child: Padding(
                      padding: AppSpacing.cardPadding,
                      child: Wrap(
                        spacing: AppSpacing.xs,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${item['malikAdi']} → ${item['vekilAdi']}',
                                style: AppTypography.body(
                                  c.brandText,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'Durum: ${item['durum']} ${item['oyTalimati'] ?? ''}',
                                style: AppTypography.meta(c.secondaryText),
                              ),
                            ],
                          ),
                          if (aktif)
                            TextButton(
                              onPressed: () => _callAction(
                                context,
                                ref,
                                'vekaletIptalEt',
                                {'yapiId': yapiId, 'vekaletId': item['id']},
                                () =>
                                    ref.invalidate(_vekaletlerProvider(yapiId)),
                              ),
                              child: const Text('İptal Et'),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              // 5. Hayati Bilgiler, Taşınma ve Ortak Alan Kuralları
              ListView(
                padding: EdgeInsets.all(pad),
                children: [
                  Text(
                    'Ortak Alan Kuralları & Bakım',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  ref
                      .watch(_ortakAlanKurallariProvider(yapiId))
                      .when(
                        loading: () => const LinearProgressIndicator(),
                        error: (e, _) => Text('$e'),
                        data: (items) => items.isEmpty
                            ? const Text('Kayıtlı ortak alan kuralı yok.')
                            : Column(
                                children: items
                                    .map(
                                      (it) => Card(
                                        child: SwitchListTile(
                                          title: Text('${it['alanAdi']}'),
                                          subtitle: Text(
                                            'Saat: ${it['kullanimSaatleri']} · Kişi: ${it['kisiSiniri']}',
                                          ),
                                          value: it['bakimdaKapaliMi'] == true,
                                          onChanged: (v) => _callAction(
                                            context,
                                            ref,
                                            'ortakAlanBakimDegistir',
                                            {
                                              'yapiId': yapiId,
                                              'kuralId': it['id'],
                                              'bakimdaKapaliMi': v,
                                            },
                                            () => ref.invalidate(
                                              _ortakAlanKurallariProvider(
                                                yapiId,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                      ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Taşınma Talepleri',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  ref
                      .watch(_tasinmaTalepleriProvider(yapiId))
                      .when(
                        loading: () => const LinearProgressIndicator(),
                        error: (e, _) => Text('$e'),
                        data: (items) => items.isEmpty
                            ? const Text('Kayıtlı taşınma talebi yok.')
                            : Column(
                                children: items
                                    .map(
                                      (it) => Card(
                                        child: Padding(
                                          padding: AppSpacing.cardPadding,
                                          child: Wrap(
                                            spacing: AppSpacing.xs,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Text(
                                                '${it['kisiAdi']} · ${it['tasinmaTarihi']} · ${it['durum']} · '
                                                '${formatKurusTL((it['depozitoKurus'] as num?)?.toInt() ?? 0)}',
                                              ),
                                              TextButton(
                                                onPressed: () => _callAction(
                                                  context,
                                                  ref,
                                                  'tasinmaDurumGuncelle',
                                                  {
                                                    'yapiId': yapiId,
                                                    'talepId': it['id'],
                                                    'durum': 'onaylandi',
                                                  },
                                                  () => ref.invalidate(
                                                    _tasinmaTalepleriProvider(
                                                      yapiId,
                                                    ),
                                                  ),
                                                ),
                                                child: const Text('Onayla'),
                                              ),
                                              TextButton(
                                                onPressed: () => _callAction(
                                                  context,
                                                  ref,
                                                  'tasinmaDurumGuncelle',
                                                  {
                                                    'yapiId': yapiId,
                                                    'talepId': it['id'],
                                                    'durum': 'tamamlandi',
                                                  },
                                                  () => ref.invalidate(
                                                    _tasinmaTalepleriProvider(
                                                      yapiId,
                                                    ),
                                                  ),
                                                ),
                                                child: const Text('Tamamlandı'),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                      ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Hayati Bina Bilgileri',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  ref
                      .watch(_hayatiBilgilerProvider(yapiId))
                      .when(
                        loading: () => const LinearProgressIndicator(),
                        error: (e, _) => Text('$e'),
                        data: (items) => items.isEmpty
                            ? const Text('Kayıtlı hayati bilgi yok.')
                            : Column(
                                children: items
                                    .map(
                                      (it) => Card(
                                        child: ListTile(
                                          title: Text('${it['deger']}'),
                                          subtitle: Text('${it['bilgiTipi']}'),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                      ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ListTab extends StatelessWidget {
  const _ListTab({
    required this.asyncItems,
    required this.emptyText,
    required this.padding,
    required this.onRetry,
    required this.itemBuilder,
  });

  final AsyncValue<List<Map<String, dynamic>>> asyncItems;
  final String emptyText;
  final double padding;
  final VoidCallback onRetry;
  final Widget Function(Map<String, dynamic>) itemBuilder;

  @override
  Widget build(BuildContext context) {
    return asyncItems.when(
      loading: () => const AppLoadingSkeleton(itemCount: 3),
      error: (err, _) => AppErrorState(error: err, onRetry: onRetry),
      data: (items) {
        if (items.isEmpty) {
          return Center(child: Text(emptyText));
        }
        return ListView.separated(
          padding: EdgeInsets.all(padding),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
          itemBuilder: (_, i) => itemBuilder(items[i]),
        );
      },
    );
  }
}
