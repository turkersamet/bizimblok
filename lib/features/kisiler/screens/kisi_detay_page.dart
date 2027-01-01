import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';
import '../../../core/widgets/app_state_views.dart';

final kisiDetayProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, ({String kisiId, String yapiId})>((
      ref,
      arg,
    ) async {
      return ref
          .read(apiClientProvider)
          .callRpc(
            'kisiDetayGetir',
            body: <String, dynamic>{
              'kisiId': arg.kisiId,
              if (arg.yapiId.isNotEmpty) 'yapiId': arg.yapiId,
            },
          );
    });

/// `/kisi/:kisiId` — Kişi detay, roller ve düzenleme ekranı.
class KisiDetayPage extends ConsumerWidget {
  const KisiDetayPage({super.key, required this.kisiId, this.yapiId});

  final String kisiId;
  final String? yapiId;

  String _rolEtiketi(String rol) => switch (rol) {
    'yonetici' => 'Yönetici',
    'denetci' => 'Denetçi',
    'temsilci' => 'Temsilci',
    'malik' => 'Malik',
    'kiraci' => 'Kiracı',
    'sakin' => 'Sakin',
    'personel' => 'Personel',
    'tedarikci' => 'Tedarikçi',
    'avukat' => 'Avukat',
    _ => rol,
  };

  String _birimEtiketi(String birimTipi) => switch (birimTipi) {
    'topluYapi' => 'Site',
    'anaYapi' => 'Apartman',
    'blok' => 'Blok',
    'bolum' => 'Bölüm',
    _ => birimTipi,
  };

  Future<void> _duzenle(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> kisi,
    ({String kisiId, String yapiId}) key,
  ) async {
    final mevcutTel = (kisi['birincilIletisim'] as String?) ?? '';
    final cleanTel = mevcutTel.startsWith('+90')
        ? mevcutTel.substring(3).trim()
        : mevcutTel;
    final adCtrl = TextEditingController(text: (kisi['adi'] as String?) ?? '');
    final telCtrl = TextEditingController(text: cleanTel);
    final vdCtrl = TextEditingController(
      text: (kisi['vergiDairesi'] as String?) ?? '',
    );
    final vknCtrl = TextEditingController(
      text: (kisi['vergiNumarasi'] as String?) ?? '',
    );
    bool aktifMi = kisi['aktifMi'] != false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Kişi Bilgilerini Düzenle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: adCtrl,
                  decoration: const InputDecoration(labelText: 'Ad Soyad'),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: telCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Telefon (Opsiyonel)',
                    prefixText: '+90 ',
                    hintText: '505 555 44 55',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: vdCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Vergi Dairesi (Opsiyonel)',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: vknCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Vergi Numarası (10 hane)',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Aktif Kişi'),
                  value: aktifMi,
                  onChanged: (v) => setModalState(() => aktifMi = v),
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
    final ad = adCtrl.text.trim();
    final rawTel = telCtrl.text.trim();
    final vd = vdCtrl.text.trim();
    final vkn = vknCtrl.text.trim();
    adCtrl.dispose();
    telCtrl.dispose();
    vdCtrl.dispose();
    vknCtrl.dispose();
    if (ok != true || ad.length < 2) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'kisiGuncelle',
            body: <String, dynamic>{
              'kisiId': kisiId,
              'adi': ad,
              if (rawTel.isNotEmpty)
                'birincilIletisim': normalizeTelefonE164('+90$rawTel'),
              'vergiDairesi': vd,
              'vergiNumarasi': vkn,
              'aktifMi': aktifMi,
            },
          );
      ref.invalidate(kisiDetayProvider(key));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kişi bilgileri güncellendi.')),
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
    final c = context.appColors;
    final key = (kisiId: kisiId, yapiId: (yapiId ?? '').trim());
    final asyncData = ref.watch(kisiDetayProvider(key));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kişi Detayı'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(kisiDetayProvider(key)),
          ),
        ],
      ),
      body: SafeArea(
        child: asyncData.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(kisiDetayProvider(key)),
          ),
          data: (data) {
            final kisi = (data['kisi'] as Map<String, dynamic>?) ?? const {};
            final rawRoller = data['roller'];
            final roller = rawRoller is List
                ? rawRoller.whereType<Map<String, dynamic>>().toList()
                : const <Map<String, dynamic>>[];
            final duzenleyebilir = data['duzenleyebilirMi'] == true;
            final adi = (kisi['adi'] as String?) ?? 'Kişi';
            final tipi = kisi['tipi'] == 'tuzel' ? 'Tüzel Kişi' : 'Gerçek Kişi';
            final aktifMi = kisi['aktifMi'] != false;
            final iletisim = (kisi['birincilIletisim'] as String?) ?? '';
            final formattedTel = iletisim.isNotEmpty
                ? formatTelefonTR(iletisim)
                : 'Belirtilmemiş';
            final vd = (kisi['vergiDairesi'] as String?) ?? '';
            final vkn = (kisi['vergiNumarasi'] as String?) ?? '';
            final ibanSayisi = (kisi['ibanSayisi'] as num?)?.toInt() ?? 0;
            final initials = adi
                .trim()
                .split(RegExp(r'\s+'))
                .where((p) => p.isNotEmpty)
                .take(2)
                .map((p) => p[0].toUpperCase())
                .join();

            return ListView(
              padding: EdgeInsets.all(pad),
              children: [
                Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            CircleAvatar(
                              radius: 26,
                              backgroundColor: c.brandText.withValues(
                                alpha: 0.12,
                              ),
                              child: Text(
                                initials.isEmpty ? '?' : initials,
                                style: AppTypography.body(
                                  c.brandText,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  adi,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                Text(
                                  tipi,
                                  style: AppTypography.meta(c.secondaryText),
                                ),
                              ],
                            ),
                            AppStatusChip(
                              label: aktifMi ? 'Aktif' : 'Pasif',
                              tone: aktifMi
                                  ? AppStatusTone.success
                                  : AppStatusTone.warning,
                            ),
                          ],
                        ),
                        if (duzenleyebilir) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            alignment: WrapAlignment.end,
                            spacing: AppSpacing.xs,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () async {
                                  try {
                                    final res = await ref
                                        .read(apiClientProvider)
                                        .callRpc(
                                          'kisiYatirimciOzet',
                                          body: <String, dynamic>{
                                            'yapiId': yapiId,
                                            'kisiId': kisiId,
                                          },
                                        );
                                    final bSayi =
                                        (res['bolumSayisi'] as num?)?.toInt() ??
                                        0;
                                    final borc =
                                        (res['toplamAcikBorcKurus'] as num?)
                                            ?.toInt() ??
                                        0;
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Aktif bölüm: $bSayi · Toplam açık borç: ${formatKurusTL(borc)}',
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
                                  Icons.apartment_outlined,
                                  size: 18,
                                ),
                                label: const Text('Çoklu Bölüm Özeti'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final ctrl = TextEditingController();
                                  final ok = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: const Text(
                                        'Telefon Güncelle & Eski Davetleri İptal Et',
                                      ),
                                      content: TextField(
                                        controller: ctrl,
                                        keyboardType: TextInputType.phone,
                                        decoration: const InputDecoration(
                                          labelText: 'Yeni Telefon (+90...)',
                                          prefixText: '+90 ',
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
                                          child: const Text('Güncelle'),
                                        ),
                                      ],
                                    ),
                                  );
                                  final raw = ctrl.text.trim();
                                  ctrl.dispose();
                                  final e164 = normalizeTelefonE164('+90$raw');
                                  if (ok != true || e164 == null) return;
                                  try {
                                    final res = await ref
                                        .read(apiClientProvider)
                                        .callRpc(
                                          'telefonGuncelleDavetIptal',
                                          body: <String, dynamic>{
                                            'yapiId': yapiId,
                                            'kisiId': kisiId,
                                            'yeniTelefon': e164,
                                          },
                                        );
                                    ref.invalidate(kisiDetayProvider(key));
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Güncellendi. İptal edilen eski davet: ${res['iptalEdilenDavet'] ?? 0}',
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
                                  Icons.phonelink_erase_outlined,
                                  size: 18,
                                ),
                                label: const Text('Tel Değiştir'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _duzenle(context, ref, kisi, key),
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                label: const Text('Düzenle'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'İletişim ve Kimlik Bilgileri',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Telefon / İletişim: $formattedTel',
                          style: AppTypography.body(c.brandText),
                        ),
                        if (vd.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            'Vergi Dairesi: $vd',
                            style: AppTypography.meta(c.secondaryText),
                          ),
                        ],
                        if (vkn.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            'Vergi Numarası: $vkn',
                            style: AppTypography.meta(c.secondaryText),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          'Kayıtlı IBAN sayısı: $ibanSayisi',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                        if (duzenleyebilir) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () async {
                                final ctrl = TextEditingController(
                                  text: iletisim.startsWith('+90')
                                      ? iletisim.substring(3).trim()
                                      : iletisim,
                                );
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('İletişimi Güncelle'),
                                    content: TextField(
                                      controller: ctrl,
                                      keyboardType: TextInputType.phone,
                                      decoration: const InputDecoration(
                                        labelText: 'Telefon',
                                        prefixText: '+90 ',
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
                                final raw = ctrl.text.trim();
                                ctrl.dispose();
                                if (ok != true || raw.isEmpty) return;
                                try {
                                  await ref
                                      .read(apiClientProvider)
                                      .callRpc(
                                        'iletisimGuncelle',
                                        body: <String, dynamic>{
                                          'kisiId': kisiId,
                                          'birincilIletisim':
                                              normalizeTelefonE164('+90$raw'),
                                        },
                                      );
                                  ref.invalidate(kisiDetayProvider(key));
                                } on ApiException catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(e.userMessage)),
                                    );
                                  }
                                }
                              },
                              icon: const Icon(Icons.phone_outlined, size: 16),
                              label: const Text('İletişimi Güncelle'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Roller ve Bağlı Yapılar',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        if (roller.isEmpty)
                          Text(
                            'Bu kişiye atanmış aktif veya geçmiş rol bulunmuyor.',
                            style: AppTypography.meta(c.secondaryText),
                          )
                        else
                          for (final r in roller) ...[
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
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        (r['yapiAdi'] as String?) ?? '-',
                                        style: AppTypography.body(
                                          c.brandText,
                                          weight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        '${_rolEtiketi((r['rolTipi'] as String?) ?? '')} · ${_birimEtiketi((r['birimTipi'] as String?) ?? '')}${r['kurulUyesiMi'] == true ? ' · Kurul Üyesi' : ''}',
                                        style: AppTypography.meta(
                                          c.secondaryText,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AppStatusChip(
                                        label: r['aktifMi'] != false
                                            ? 'Aktif'
                                            : 'Pasif',
                                        tone: r['aktifMi'] != false
                                            ? AppStatusTone.success
                                            : AppStatusTone.warning,
                                      ),
                                      const SizedBox(width: AppSpacing.xxs),
                                      IconButton(
                                        tooltip: 'Yapıyı Aç',
                                        icon: const Icon(
                                          Icons.chevron_right,
                                          size: 20,
                                        ),
                                        onPressed: () {
                                          final id =
                                              (r['yapiId'] as String?) ?? '';
                                          final ad =
                                              (r['yapiAdi'] as String?) ?? '';
                                          if (id.isNotEmpty) {
                                            context.push(
                                              '/yapi/$id?ad=${Uri.encodeComponent(ad)}',
                                            );
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const Divider(height: 1),
                          ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
