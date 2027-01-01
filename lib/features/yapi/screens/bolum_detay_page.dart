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
import '../../kisiler/widgets/kisi_karti.dart';
import '../models/yapi_models.dart';
import 'yapi_detay_page.dart';

final bolumSakinleriProvider = FutureProvider.autoDispose
    .family<List<KisiOzet>, ({String yapiId, String bolumId})>((
      ref,
      args,
    ) async {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'bolumSakinleriListele',
            body: <String, dynamic>{
              'yapiId': args.yapiId,
              'bolumId': args.bolumId,
            },
          );
      final raw = res['items'];
      if (raw is! List) return const <KisiOzet>[];
      return raw
          .whereType<Map<String, dynamic>>()
          .map((j) {
            final rol = (j['rolTipi'] as String?) ?? '';
            final rolEtiketi = switch (rol) {
              'malik' => 'Malik',
              'kiraci' => 'Kiracı',
              'sakin' => 'Sakin',
              _ => rol,
            };
            return KisiOzet(
              id: (j['id'] as String?) ?? '',
              adi: (j['adi'] as String?) ?? '',
              tipi: (j['tipi'] as String?) ?? 'gercek',
              birincilIletisim: j['birincilIletisim'] as String?,
              roller: rolEtiketi.isNotEmpty
                  ? <String>[rolEtiketi]
                  : const <String>[],
            );
          })
          .toList(growable: false);
    });

/// `/yapi/:yapiId/bolum/:bolumId` — Canlı bölüm sakinleri + `Sakin Ekle` formu.
class BolumDetayPage extends ConsumerWidget {
  const BolumDetayPage({
    super.key,
    required this.yapiId,
    required this.bolumId,
    this.baslik,
  });

  final String yapiId;
  final String bolumId;
  final String? baslik;

  Future<void> _openSakinEkleSheet(BuildContext context, WidgetRef ref) async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _SakinEkleSheet(yapiId: yapiId, bolumId: bolumId),
    );
    if (added == true) {
      ref.invalidate(
        bolumSakinleriProvider((yapiId: yapiId, bolumId: bolumId)),
      );
      ref.invalidate(bolumlerListProvider(yapiId));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final args = (yapiId: yapiId, bolumId: bolumId);
    final asyncSakinler = ref.watch(bolumSakinleriProvider(args));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    final title = (baslik != null && baslik!.trim().isNotEmpty)
        ? baslik!.trim()
        : 'Bölüm Detayı';

    return Scaffold(
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Sorumluluk & Sızıntı Kontrolü',
            icon: const Icon(Icons.verified_user_outlined),
            onPressed: () async {
              try {
                final res = await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'bolumSorumlulukVeSizintiKontrol',
                      body: <String, dynamic>{
                        'yapiId': yapiId,
                        'bolumId': bolumId,
                      },
                    );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Doluluk: ${res['doluluk']} · Sorumlu: ${res['varsayilanSorumlu']}',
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
            tooltip: 'Gecikmiş Borç Özeti',
            icon: const Icon(Icons.warning_amber_outlined),
            onPressed: () async {
              try {
                final res = await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'malikKiraciGecikmisOzetGetir',
                      body: <String, dynamic>{
                        'yapiId': yapiId,
                        'bolumId': bolumId,
                      },
                    );
                final top = (res['gecikmisToplamKurus'] as num?)?.toInt() ?? 0;
                final adet = (res['gecikmisAdet'] as num?)?.toInt() ?? 0;
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Gecikmiş: $adet kayıt · ${formatKurusTL(top)}',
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
            tooltip: 'Bölüm Özellikleri & Eklenti',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _openBolumDuzenleDialog(context, ref),
          ),
          IconButton(
            tooltip: 'Sakin Ekle',
            icon: const Icon(Icons.person_add_outlined),
            onPressed: () => _openSakinEkleSheet(context, ref),
          ),
        ],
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
                      avatar: const Icon(Icons.person_add_outlined, size: 16),
                      label: const Text('Sakin Ekle'),
                      onPressed: () => _openSakinEkleSheet(context, ref),
                    ),
                    ActionChip(
                      avatar: const Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 16,
                      ),
                      label: const Text('Finans'),
                      onPressed: () => context.push('/yapi/$yapiId/finans'),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.receipt_long_outlined, size: 16),
                      label: const Text('Tahsilat/Dekont'),
                      onPressed: () =>
                          context.push('/yapi/$yapiId/odeme-bildirimleri'),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.assignment_outlined, size: 16),
                      label: const Text('Talepler'),
                      onPressed: () => context.push('/yapi/$yapiId/operasyon'),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: asyncSakinler.when(
                loading: () => const AppLoadingSkeleton(itemCount: 3),
                error: (err, _) => AppErrorState(
                  error: err,
                  onRetry: () => ref.invalidate(bolumSakinleriProvider(args)),
                ),
                data: (sakinler) {
                  if (sakinler.isEmpty) {
                    return AppEmptyState(
                      title: 'Sakin atanmamış.',
                      description:
                          'Bu bölüme malik, kiracı veya hane halkı sakini ekleyerek başlayabilirsiniz.',
                      icon: Icons.people_outline,
                      actionLabel: 'Sakin Ekle',
                      onAction: () => _openSakinEkleSheet(context, ref),
                    );
                  }
                  return ListView.separated(
                    padding: EdgeInsets.all(pad),
                    itemCount: sakinler.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final s = sakinler[i];
                      final rolRaw = switch (s.roller.isNotEmpty
                          ? s.roller.first
                          : '') {
                        'Malik' => 'malik',
                        'Kiracı' => 'kiraci',
                        'Sakin' => 'sakin',
                        _ => s.roller.isNotEmpty ? s.roller.first : '',
                      };
                      return KisiKarti(
                        kisi: s,
                        onTap: () => context.push('/kisi/${s.id}'),
                        trailing: rolRaw.isNotEmpty
                            ? PopupMenuButton<String>(
                                tooltip: 'Diğer işlemler',
                                icon: const Icon(Icons.more_vert),
                                onSelected: (v) {
                                  if (v == 'cikar') {
                                    _confirmRolBitir(
                                      context,
                                      ref,
                                      s.id,
                                      s.adi,
                                      rolRaw,
                                    );
                                  } else if (v == 'devir') {
                                    _openBolumDevirDialog(
                                      context,
                                      ref,
                                      s.id,
                                      s.adi,
                                      rolRaw,
                                    );
                                  }
                                },
                                itemBuilder: (_) => [
                                  if (rolRaw == 'malik' || rolRaw == 'kiraci')
                                    const PopupMenuItem<String>(
                                      value: 'devir',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.swap_horiz_outlined,
                                            size: 18,
                                          ),
                                          SizedBox(width: AppSpacing.xs),
                                          Text('Malik / Kiracı Devri'),
                                        ],
                                      ),
                                    ),
                                  const PopupMenuItem<String>(
                                    value: 'cikar',
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.person_remove_outlined,
                                          size: 18,
                                        ),
                                        SizedBox(width: AppSpacing.xs),
                                        Text('Bölümden Çıkar'),
                                      ],
                                    ),
                                  ),
                                ],
                              )
                            : null,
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
        onPressed: () => _openSakinEkleSheet(context, ref),
        icon: const Icon(Icons.person_add),
        label: const Text('Sakin Ekle'),
      ),
    );
  }

  Future<void> _openBolumDevirDialog(
    BuildContext context,
    WidgetRef ref,
    String eskiKisiId,
    String eskiKisiAdi,
    String rolTipi,
  ) async {
    final yeniAdCtrl = TextEditingController();
    final yeniTelCtrl = TextEditingController();
    final tarihCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().split('T').first,
    );
    final hisseCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(rolTipi == 'malik' ? 'Tapu / Malik Devri' : 'Kiracı Devri'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Çıkacak kişi: $eskiKisiAdi'),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: tarihCtrl,
                decoration: const InputDecoration(
                  labelText: 'Devir / Çıkış Tarihi (YYYY-AA-GG)',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: yeniAdCtrl,
                decoration: const InputDecoration(
                  labelText: 'Yeni Kişi Ad Soyad',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: yeniTelCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Yeni Kişi Telefon (Opsiyonel)',
                  prefixText: '+90 ',
                ),
              ),
              if (rolTipi == 'malik') ...[
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: hisseCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Hisse Oranı % (Opsiyonel)',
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
            child: const Text('Devri Tamamla'),
          ),
        ],
      ),
    );
    final yeniAd = yeniAdCtrl.text.trim();
    final yeniTelRaw = yeniTelCtrl.text.trim();
    final tarih = tarihCtrl.text.trim();
    final hisse = double.tryParse(hisseCtrl.text.trim().replaceAll(',', '.'));
    yeniAdCtrl.dispose();
    yeniTelCtrl.dispose();
    tarihCtrl.dispose();
    hisseCtrl.dispose();
    if (ok != true || yeniAd.isEmpty || !context.mounted) return;
    final tel = yeniTelRaw.isEmpty
        ? null
        : normalizeTelefonE164('+90$yeniTelRaw');
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'bolumDevirTamamla',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'bolumId': bolumId,
              'eskiKisiId': eskiKisiId,
              'rolTipi': rolTipi,
              'devirTarihi': '${tarih}T00:00:00Z',
              'yeniAdi': yeniAd,
              'yeniIletisim': tel,
              'hisseOrani': hisse,
            },
          );
      ref.invalidate(
        bolumSakinleriProvider((yapiId: yapiId, bolumId: bolumId)),
      );
      final borcuYok = res['borcuYokturMu'] == true;
      final eskiBorc = (res['eskiAcikBorcKurus'] as num?)?.toInt() ?? 0;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              borcuYok
                  ? 'Devir tamamlandı. Eski kişinin açık borcu yok.'
                  : 'Devir tamamlandı. Eski kişinin kalan açık borcu: ${formatKurusTL(eskiBorc)}',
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

  Future<void> _confirmRolBitir(
    BuildContext context,
    WidgetRef ref,
    String kisiId,
    String kisiAdi,
    String rolTipi,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bölümden Çıkar'),
        content: Text(
          '$kisiAdi kişisinin bu bölümdeki "$rolTipi" rolünü bugünkü tarihle '
          'kapatmak istediğinize emin misiniz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Bölümden Çıkar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'rolBitir',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'kisiId': kisiId,
              'bolumId': bolumId,
              'rolTipi': rolTipi,
            },
          );
      ref.invalidate(
        bolumSakinleriProvider((yapiId: yapiId, bolumId: bolumId)),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rol sonlandırıldı ve kaydedildi.')),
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

  Future<void> _openBolumDuzenleDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    Map<String, dynamic> mevcut;
    try {
      mevcut = await ref
          .read(apiClientProvider)
          .callRpc(
            'bolumDetayGetir',
            body: <String, dynamic>{'yapiId': yapiId, 'bolumId': bolumId},
          );
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
      return;
    }
    if (!context.mounted) return;

    final ekl = (mevcut['eklentiler'] as Map?)?.cast<String, dynamic>() ?? {};
    final muaf = ((mevcut['muafiyetler'] as List?) ?? const [])
        .map((e) => e.toString())
        .toSet();
    final plakalar = ((mevcut['plakaBilgileri'] as List?) ?? const [])
        .map((e) => e.toString())
        .join(', ');

    var tip = '${mevcut['tip'] ?? 'daire'}';
    var doluluk = '${mevcut['dolulukDurumu'] ?? 'dolu'}';
    final kapiCtrl = TextEditingController(
      text: '${mevcut['kapiNumarasi'] ?? ''}',
    );
    final katCtrl = TextEditingController(text: '${mevcut['kat'] ?? ''}');
    final alanNetCtrl = TextEditingController(
      text: '${mevcut['alanNet'] ?? ''}',
    );
    final odaCtrl = TextEditingController(text: '${mevcut['odaSayisi'] ?? ''}');
    final arsaPayiCtrl = TextEditingController(
      text: '${mevcut['arsaPayi'] ?? 100}',
    );
    final arsaPaydaCtrl = TextEditingController(
      text: '${mevcut['arsaPayda'] ?? ''}',
    );
    final tapuCtrl = TextEditingController(
      text: '${mevcut['tasinmazNo'] ?? ''}',
    );
    final otoparkCtrl = TextEditingController(
      text: '${ekl['otoparkNo'] ?? ''}',
    );
    final depoCtrl = TextEditingController(text: '${ekl['depoNo'] ?? ''}');
    final sarjCtrl = TextEditingController(text: '${ekl['sarjSoketi'] ?? ''}');
    final plakaCtrl = TextEditingController(text: plakalar);
    var asansorMuaf = muaf.contains('asansor_muaf');
    var havuzMuaf = muaf.contains('havuz_muaf');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Bölüm Özellikleri & Eklenti'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (mevcut['arsaPayiUyarisi'] == true) ...[
                  Text(
                    'Uyarı: Toplam arsa payı (${mevcut['yapiArsaPayiToplam']}) '
                    'payda (${mevcut['yapiArsaPayda']}) ile uyuşmuyor.',
                    style: TextStyle(color: ctx.appColors.warningText),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                DropdownButtonFormField<String>(
                  initialValue: tip,
                  decoration: const InputDecoration(labelText: 'Bölüm Tipi'),
                  items: const [
                    DropdownMenuItem(value: 'daire', child: Text('Daire')),
                    DropdownMenuItem(
                      value: 'isYeri',
                      child: Text('Dükkan / Ofis'),
                    ),
                    DropdownMenuItem(
                      value: 'ticariOrtakAlan',
                      child: Text('Ticari Ortak Alan'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => tip = v);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<String>(
                  initialValue: doluluk,
                  decoration: const InputDecoration(labelText: 'Doluluk'),
                  items: const [
                    DropdownMenuItem(value: 'dolu', child: Text('Dolu')),
                    DropdownMenuItem(value: 'bos', child: Text('Boş')),
                    DropdownMenuItem(
                      value: 'tadilatta',
                      child: Text('Tadilatta'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => doluluk = v);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: kapiCtrl,
                  decoration: const InputDecoration(labelText: 'Kapı No'),
                ),
                TextField(
                  controller: katCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Kat'),
                ),
                TextField(
                  controller: alanNetCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Net Alan (m²)'),
                ),
                TextField(
                  controller: odaCtrl,
                  decoration: const InputDecoration(labelText: 'Oda Sayısı'),
                ),
                TextField(
                  controller: arsaPayiCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Arsa Payı'),
                ),
                TextField(
                  controller: arsaPaydaCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Arsa Payda'),
                ),
                TextField(
                  controller: tapuCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Taşınmaz / Tapu No',
                  ),
                ),
                TextField(
                  controller: otoparkCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tahsisli Otopark No',
                  ),
                ),
                TextField(
                  controller: depoCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Depo / Kömürlük No',
                  ),
                ),
                TextField(
                  controller: sarjCtrl,
                  decoration: const InputDecoration(
                    labelText: 'EV Şarj Soketi No',
                  ),
                ),
                TextField(
                  controller: plakaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Araç Plakaları (virgülle)',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: asansorMuaf,
                  onChanged: (v) =>
                      setDialogState(() => asansorMuaf = v ?? false),
                  title: const Text('Asansör giderinden muaf'),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: havuzMuaf,
                  onChanged: (v) =>
                      setDialogState(() => havuzMuaf = v ?? false),
                  title: const Text('Havuz giderinden muaf'),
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
    if (ok != true) {
      for (final ctrl in [
        kapiCtrl,
        katCtrl,
        alanNetCtrl,
        odaCtrl,
        arsaPayiCtrl,
        arsaPaydaCtrl,
        tapuCtrl,
        otoparkCtrl,
        depoCtrl,
        sarjCtrl,
        plakaCtrl,
      ]) {
        ctrl.dispose();
      }
      return;
    }

    final yeniPlakalar = plakaCtrl.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final yeniMuafiyetler = <String>[
      if (asansorMuaf) 'asansor_muaf',
      if (havuzMuaf) 'havuz_muaf',
    ];
    final body = <String, dynamic>{
      'yapiId': yapiId,
      'bolumId': bolumId,
      'tip': tip,
      'dolulukDurumu': doluluk,
      if (kapiCtrl.text.trim().isNotEmpty) 'kapiNumarasi': kapiCtrl.text.trim(),
      if (katCtrl.text.trim().isNotEmpty)
        'kat': int.tryParse(katCtrl.text.trim()),
      if (alanNetCtrl.text.trim().isNotEmpty)
        'alanNet': double.tryParse(
          alanNetCtrl.text.trim().replaceAll(',', '.'),
        ),
      if (odaCtrl.text.trim().isNotEmpty) 'odaSayisi': odaCtrl.text.trim(),
      if (arsaPayiCtrl.text.trim().isNotEmpty)
        'arsaPayi': int.tryParse(arsaPayiCtrl.text.trim()),
      if (arsaPaydaCtrl.text.trim().isNotEmpty)
        'arsaPayda': int.tryParse(arsaPaydaCtrl.text.trim()),
      if (tapuCtrl.text.trim().isNotEmpty) 'tasinmazNo': tapuCtrl.text.trim(),
      'plakaBilgileri': yeniPlakalar,
      'eklentiler': <String, dynamic>{
        if (otoparkCtrl.text.trim().isNotEmpty)
          'otoparkNo': otoparkCtrl.text.trim(),
        if (depoCtrl.text.trim().isNotEmpty) 'depoNo': depoCtrl.text.trim(),
        if (sarjCtrl.text.trim().isNotEmpty) 'sarjSoketi': sarjCtrl.text.trim(),
      },
      'muafiyetler': yeniMuafiyetler,
    };
    for (final ctrl in [
      kapiCtrl,
      katCtrl,
      alanNetCtrl,
      odaCtrl,
      arsaPayiCtrl,
      arsaPaydaCtrl,
      tapuCtrl,
      otoparkCtrl,
      depoCtrl,
      sarjCtrl,
      plakaCtrl,
    ]) {
      ctrl.dispose();
    }

    try {
      await ref.read(apiClientProvider).callRpc('bolumGuncelle', body: body);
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
}

class _SakinEkleSheet extends ConsumerStatefulWidget {
  const _SakinEkleSheet({required this.yapiId, required this.bolumId});

  final String yapiId;
  final String bolumId;

  @override
  ConsumerState<_SakinEkleSheet> createState() => _SakinEkleSheetState();
}

class _SakinEkleSheetState extends ConsumerState<_SakinEkleSheet> {
  final _formKey = GlobalKey<FormState>();
  final _adiCtrl = TextEditingController();
  final _iletisimCtrl = TextEditingController();
  final _tcknCtrl = TextEditingController();
  final _hisseCtrl = TextEditingController();
  final _baslangicCtrl = TextEditingController(
    text: DateTime.now().toIso8601String().split('T').first,
  );
  final _bitisCtrl = TextEditingController();

  String _rolTipi = 'malik';
  bool _iletisimSorumlusu = false;
  bool _submitting = false;
  String? _errorText;

  @override
  void dispose() {
    _adiCtrl.dispose();
    _iletisimCtrl.dispose();
    _tcknCtrl.dispose();
    _hisseCtrl.dispose();
    _baslangicCtrl.dispose();
    _bitisCtrl.dispose();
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
    final hisse = double.tryParse(_hisseCtrl.text.trim().replaceAll(',', '.'));
    final baslangic = _baslangicCtrl.text.trim();
    final bitis = _bitisCtrl.text.trim();
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'bolumSakinDetayliEkle',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'bolumId': widget.bolumId,
              'adi': _adiCtrl.text.trim(),
              'rolTipi': _rolTipi,
              'birincilIletisim': normalizedPhone,
              'tckn': _tcknCtrl.text.trim().isEmpty
                  ? null
                  : _tcknCtrl.text.trim(),
              'hisseOrani': _rolTipi == 'malik' ? hisse : null,
              'baslangicTarihi': baslangic.isEmpty
                  ? null
                  : '${baslangic}T00:00:00Z',
              'bitisTarihi': bitis.isEmpty ? null : '${bitis}T00:00:00Z',
              'iletisimSorumlusuMu': _iletisimSorumlusu,
            },
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorText = e.userMessage);
    } catch (e, st) {
      debugPrint('Sakin ekleme hatası: $e\n$st');
      if (mounted) setState(() => _errorText = 'Sakin eklenemedi: $e');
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
              Text('Sakin Ekle', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.md),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment<String>(value: 'malik', label: Text('Malik')),
                  ButtonSegment<String>(value: 'kiraci', label: Text('Kiracı')),
                  ButtonSegment<String>(value: 'sakin', label: Text('Sakin')),
                ],
                selected: <String>{_rolTipi},
                onSelectionChanged: (s) => setState(() => _rolTipi = s.first),
              ),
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
              if (_rolTipi == 'malik') ...[
                const SizedBox(height: AppSpacing.xs),
                TextFormField(
                  controller: _hisseCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Hisse Oranı % (Opsiyonel)',
                    hintText: 'Örn: 50',
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                controller: _baslangicCtrl,
                decoration: const InputDecoration(
                  labelText: 'Başlangıç Tarihi (YYYY-AA-GG)',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                controller: _bitisCtrl,
                decoration: const InputDecoration(
                  labelText: 'Bitiş Tarihi (Opsiyonel, YYYY-AA-GG)',
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Varsayılan iletişim sorumlusu'),
                value: _iletisimSorumlusu,
                onChanged: (v) =>
                    setState(() => _iletisimSorumlusu = v == true),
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
