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
import '../models/finans_models.dart';
import 'finans_ozet_page.dart';

final bankaSablonlariProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'bankaSablonlariListele',
            itemParser: (j) => j,
          );
      return page.items;
    });

final bankaHareketleriProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'bankaHareketleriListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/yapi/:yapiId/banka-eslestirme` — Faz 2.4 Banka Ekstresi İçe Aktarma &
/// Akıllı Eşleştirme ekranı (`< 600 px` ve `2.0x` yazı ölçeğinde taşmasız).
class BankaEslestirmePage extends ConsumerWidget {
  const BankaEslestirmePage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _iceAktarDialog(BuildContext context, WidgetRef ref) async {
    FinansOzet finans;
    try {
      finans = await ref.read(finansOzetProvider(yapiId).future);
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
      return;
    }
    final bankaCuzdanlari = finans.cuzdanlar
        .where((w) => w.aktifMi && w.tip == 'banka')
        .toList();
    if (!context.mounted) return;
    if (bankaCuzdanlari.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Önce aktif bir Banka cüzdanı eklemelisiniz.'),
          ),
        );
      }
      return;
    }
    final sablonlar = await ref.read(bankaSablonlariProvider.future);
    if (!context.mounted) return;
    String seciliCuzdan = bankaCuzdanlari.first.id;
    String? seciliSablon = sablonlar.isNotEmpty
        ? sablonlar.first['id'] as String?
        : null;
    final csvCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          title: const Text('Ekstre İçe Aktar'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: seciliCuzdan,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Banka Cüzdanı'),
                  items: bankaCuzdanlari
                      .map(
                        (w) => DropdownMenuItem(
                          value: w.id,
                          child: Text(w.gorunenAd),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setStateDlg(() => seciliCuzdan = v);
                  },
                ),
                if (sablonlar.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  DropdownButtonFormField<String>(
                    initialValue: seciliSablon,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Banka Şablonu',
                    ),
                    items: sablonlar
                        .map(
                          (s) => DropdownMenuItem(
                            value: s['id'] as String,
                            child: Text(
                              '${s['banka_adi']} (${s['kodlama']})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setStateDlg(() => seciliSablon = v),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: csvCtrl,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Satırlar (tarih;tutar;açıklama)',
                    hintText: '2026-12-26;1500,00;Daire 5 Aidat',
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
              child: const Text('İçe Aktar'),
            ),
          ],
        ),
      ),
    );
    final raw = csvCtrl.text.trim();
    csvCtrl.dispose();
    if (ok != true || raw.isEmpty) return;

    final satirlar = <Map<String, dynamic>>[];
    for (final line in raw.split(RegExp(r'\r?\n'))) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      final parts = trimmed.split(';');
      if (parts.length < 3) continue;
      final tutarKurus = parseTLToKurus(parts[1].trim()) ?? 0;
      if (tutarKurus == 0) continue;
      satirlar.add(<String, dynamic>{
        'islemTarihi': parts[0].trim(),
        'tutarKurus': tutarKurus,
        'aciklama': parts.sublist(2).join(';').trim(),
      });
    }
    if (satirlar.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Geçerli ekstre satırı ayrıştırılamadı.'),
          ),
        );
      }
      return;
    }

    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'bankaEkstresiIceAktar',
            mutasyonMu: true,
            body: <String, dynamic>{
              'yapiId': yapiId,
              'cuzdanId': seciliCuzdan,
              'satirlar': satirlar,
            },
          );
      ref.invalidate(bankaHareketleriProvider(yapiId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${res['eklenenAdet'] ?? 0} satır eklendi, '
              '${res['atlananAdet'] ?? 0} mükerrer/geçersiz atlandı.',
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

  Future<void> _eslestir(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> hareket,
  ) async {
    final finans = await ref.read(finansOzetProvider(yapiId).future);
    if (!context.mounted) return;
    final acik = finans.tahakkuklar
        .where((t) => t.aktifMi && !t.tersKayitMi && t.guncelBakiyeKurus > 0)
        .toList();
    if (acik.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Eşleştirilecek açık borç bulunamadı.')),
        );
      }
      return;
    }
    String seciliId = acik.first.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          title: const Text('Borç ile Eşleştir'),
          content: DropdownButtonFormField<String>(
            initialValue: seciliId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Açık Borç'),
            items: acik
                .map(
                  (t) => DropdownMenuItem(
                    value: t.id,
                    child: Text(
                      '${t.hedefAdi} · ${formatKurusTL(t.guncelBakiyeKurus)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setStateDlg(() => seciliId = v);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eşleştir'),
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
            'bankaEslestirmeOnayla',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'hareketId': hareket['id'],
              'tahakkukId': seciliId,
            },
          );
      ref.invalidate(bankaHareketleriProvider(yapiId));
      ref.invalidate(finansOzetProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _yokSay(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> hareket,
  ) async {
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'bankaHareketiYokSay',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'hareketId': hareket['id'],
            },
          );
      ref.invalidate(bankaHareketleriProvider(yapiId));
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
    final asyncList = ref.watch(bankaHareketleriProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Banka Eşleştirme')),
      body: SafeArea(
        child: asyncList.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(bankaHareketleriProvider(yapiId)),
          ),
          data: (list) {
            if (list.isEmpty) {
              return AppEmptyState(
                title: 'Henüz banka hareketi yok.',
                description:
                    '6 hazır Türk bankası şablonuyla CSV ekstrenizi içe aktarabilirsiniz.',
                icon: Icons.account_balance_outlined,
                actionLabel: 'Ekstre İçe Aktar',
                onAction: () => _iceAktarDialog(context, ref),
              );
            }
            return ListView.separated(
              padding: EdgeInsets.all(pad),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (_, i) => BankaHareketKarti(
                hareket: list[i],
                onEslestir: () => _eslestir(context, ref, list[i]),
                onYokSay: () => _yokSay(context, ref, list[i]),
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _iceAktarDialog(context, ref),
        icon: const Icon(Icons.upload_file),
        label: const Text('Ekstre İçe Aktar'),
      ),
    );
  }
}

/// Esnek, taşmasız banka hareket kartı (`2.0x` güvenli).
class BankaHareketKarti extends StatelessWidget {
  const BankaHareketKarti({
    super.key,
    required this.hareket,
    this.onEslestir,
    this.onYokSay,
  });

  final Map<String, dynamic> hareket;
  final VoidCallback? onEslestir;
  final VoidCallback? onYokSay;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final durum = (hareket['durum'] as String?) ?? 'beklemede';
    final tutar = (hareket['tutar_kurus'] as num?)?.toInt() ?? 0;
    final (String label, AppStatusTone tone) = switch (durum) {
      'eslesti' => ('Eşleşti', AppStatusTone.success),
      'yokSayildi' => ('Yok Sayıldı', AppStatusTone.neutral),
      _ => ('Beklemede', AppStatusTone.warning),
    };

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
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      (hareket['aciklama'] as String?) ?? 'Hareket',
                      style: AppTypography.body(
                        c.brandText,
                        weight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      (hareket['islem_tarihi'] as String?) ?? '',
                      style: AppTypography.meta(c.secondaryText),
                    ),
                  ],
                ),
                Text(
                  formatKurusTL(tutar),
                  style: AppTypography.money(c.brandText),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppStatusChip(label: label, tone: tone),
                if (durum == 'beklemede' || durum == 'onerildi')
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xxs,
                    children: [
                      if (onYokSay != null)
                        TextButton(
                          onPressed: onYokSay,
                          child: const Text('Yok Say'),
                        ),
                      if (onEslestir != null)
                        FilledButton(
                          onPressed: onEslestir,
                          child: const Text('Eşleştir'),
                        ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
