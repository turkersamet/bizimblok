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
import 'finans_ozet_page.dart';

final avansBakiyeleriProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'avansBakiyeleriListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

final cuzdanTransferleriProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'cuzdanTransferleriListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/yapi/:yapiId/avans-havuzu` — Faz 2.3 Avans Havuzu & Cüzdan/Fon Transferleri.
class AvansTransferPage extends ConsumerWidget {
  const AvansTransferPage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _yeniTransfer(BuildContext context, WidgetRef ref) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _TransferSheet(yapiId: yapiId),
    );
    if (ok == true) {
      ref.invalidate(cuzdanTransferleriProvider(yapiId));
      ref.invalidate(finansOzetProvider(yapiId));
    }
  }

  Future<void> _avansMahsup(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> avans,
  ) async {
    final finans = await ref.read(finansOzetProvider(yapiId).future);
    if (!context.mounted) return;
    final acikBorclar = finans.tahakkuklar
        .where((t) => t.aktifMi && !t.tersKayitMi && t.guncelBakiyeKurus > 0)
        .toList();
    if (acikBorclar.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Mahsup edilecek açık borç bulunamadı.'),
          ),
        );
      }
      return;
    }
    String seciliTahakkukId = acikBorclar.first.id;
    final tutarCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          title: const Text('Borca Mahsup Et'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: seciliTahakkukId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Açık Borç'),
                  items: acikBorclar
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
                    if (v != null) setStateDlg(() => seciliTahakkukId = v);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: tutarCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Mahsup Tutarı (₺)',
                    hintText: '500,00',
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
              child: const Text('Mahsup Et'),
            ),
          ],
        ),
      ),
    );
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    tutarCtrl.dispose();
    if (ok != true || kurus <= 0) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'avansMahsupUygula',
            mutasyonMu: true,
            body: <String, dynamic>{
              'yapiId': yapiId,
              'avansBakiyeId': avans['id'],
              'tahakkukId': seciliTahakkukId,
              'tutarKurus': kurus,
              'aciklama': 'Avanstan borca mahsup',
            },
          );
      ref.invalidate(avansBakiyeleriProvider(yapiId));
      ref.invalidate(finansOzetProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _avansIade(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> avans,
  ) async {
    final tutarCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Avans İade Et'),
        content: TextField(
          controller: tutarCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'İade Tutarı (₺)',
            hintText: '500,00',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('İade Et'),
          ),
        ],
      ),
    );
    final kurus = parseTLToKurus(tutarCtrl.text.trim()) ?? 0;
    tutarCtrl.dispose();
    if (ok != true || kurus <= 0) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'avansIadeEt',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'avansBakiyeId': avans['id'],
              'tutarKurus': kurus,
              'aciklama': 'Manuel avans iadesi',
            },
          );
      ref.invalidate(avansBakiyeleriProvider(yapiId));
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
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Avans & Transferler'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Cüzdan Transferleri'),
              Tab(text: 'Avans Havuzu'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              ref
                  .watch(cuzdanTransferleriProvider(yapiId))
                  .when(
                    loading: () => const AppLoadingSkeleton(itemCount: 3),
                    error: (err, _) => AppErrorState(
                      error: err,
                      onRetry: () =>
                          ref.invalidate(cuzdanTransferleriProvider(yapiId)),
                    ),
                    data: (list) {
                      if (list.isEmpty) {
                        return AppEmptyState(
                          title: 'Henüz transfer kaydı yok.',
                          description:
                              'Cüzdanlar ve fonlar arası aktarımlar burada listelenir.',
                          icon: Icons.swap_horiz_outlined,
                          actionLabel: 'Yeni Transfer',
                          onAction: () => _yeniTransfer(context, ref),
                        );
                      }
                      return ListView.separated(
                        padding: EdgeInsets.all(pad),
                        itemCount: list.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (_, i) {
                          final item = list[i];
                          final tutar =
                              (item['tutar_kurus'] as num?)?.toInt() ?? 0;
                          final dt = DateTime.tryParse(
                            (item['olusturulma_tarihi'] as String?) ?? '',
                          );
                          return Card(
                            child: Padding(
                              padding: AppSpacing.cardPadding,
                              child: Wrap(
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.xs,
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        (item['aciklama'] as String?)
                                                    ?.isNotEmpty ==
                                                true
                                            ? item['aciklama'] as String
                                            : (item['transfer_tipi'] ==
                                                      'fonTransferi'
                                                  ? 'Fon Transferi'
                                                  : 'Hesaplar Arası Aktarım'),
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
                                  Text(
                                    formatKurusTL(tutar),
                                    style: AppTypography.money(c.brandText),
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
                  .watch(avansBakiyeleriProvider(yapiId))
                  .when(
                    loading: () => const AppLoadingSkeleton(itemCount: 3),
                    error: (err, _) => AppErrorState(
                      error: err,
                      onRetry: () =>
                          ref.invalidate(avansBakiyeleriProvider(yapiId)),
                    ),
                    data: (list) {
                      if (list.isEmpty) {
                        return const AppEmptyState(
                          title: 'Avans bakiyesi bulunmuyor.',
                          description:
                              'Fazla ödemelerden oluşan avans havuzu burada listelenir.',
                          icon: Icons.savings_outlined,
                        );
                      }
                      return ListView.separated(
                        padding: EdgeInsets.all(pad),
                        itemCount: list.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (_, i) {
                          final a = list[i];
                          final bakiye =
                              (a['bakiye_kurus'] as num?)?.toInt() ?? 0;
                          return Card(
                            child: Padding(
                              padding: AppSpacing.cardPadding,
                              child: Wrap(
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.xs,
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'Aktör: ${a['aktor_id']}',
                                        style: AppTypography.body(
                                          c.brandText,
                                          weight: FontWeight.w600,
                                        ),
                                      ),
                                      AppStatusChip(
                                        label: formatKurusTL(bakiye),
                                        tone: AppStatusTone.success,
                                      ),
                                    ],
                                  ),
                                  if (bakiye > 0)
                                    Wrap(
                                      spacing: AppSpacing.xs,
                                      runSpacing: AppSpacing.xxs,
                                      children: [
                                        FilledButton.tonal(
                                          onPressed: () =>
                                              _avansMahsup(context, ref, a),
                                          child: const Text('Borca Mahsup Et'),
                                        ),
                                        OutlinedButton(
                                          onPressed: () =>
                                              _avansIade(context, ref, a),
                                          child: const Text('İade Et'),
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
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _yeniTransfer(context, ref),
          icon: const Icon(Icons.swap_horiz),
          label: const Text('Yeni Transfer'),
        ),
      ),
    );
  }
}

class _TransferSheet extends ConsumerStatefulWidget {
  const _TransferSheet({required this.yapiId});

  final String yapiId;

  @override
  ConsumerState<_TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends ConsumerState<_TransferSheet> {
  final _tutarCtrl = TextEditingController();
  final _aciklamaCtrl = TextEditingController();
  String? _kaynakId;
  String? _hedefId;
  String _tip = 'virman';
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _tutarCtrl.dispose();
    _aciklamaCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final kurus = parseTLToKurus(_tutarCtrl.text.trim()) ?? 0;
    if (_kaynakId == null || _hedefId == null || _kaynakId == _hedefId) {
      setState(() => _error = 'Farklı kaynak ve hedef cüzdan seçin.');
      return;
    }
    if (kurus <= 0) {
      setState(() => _error = 'Pozitif tutar girin.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'cuzdanTransferOlustur',
            mutasyonMu: true,
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'kaynakCuzdanId': _kaynakId,
              'hedefCuzdanId': _hedefId,
              'tutarKurus': kurus,
              'transferTipi': _tip,
              'aciklama': _aciklamaCtrl.text.trim(),
            },
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } catch (e) {
      if (mounted) setState(() => _error = 'Transfer yapılamadı: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final cuzdanlar =
        (ref.watch(finansOzetProvider(widget.yapiId)).value?.cuzdanlar ??
                const [])
            .where((w) => w.aktifMi && (w.tip == 'banka' || w.tip == 'nakit'))
            .toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Cüzdan / Fon Transferi',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _kaynakId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Kaynak Cüzdan'),
              items: cuzdanlar
                  .map(
                    (w) => DropdownMenuItem(
                      value: w.id,
                      child: Text(
                        '${w.gorunenAd} (${formatKurusTL(w.guncelBakiyeKurus)})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _kaynakId = v),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _hedefId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Hedef Cüzdan'),
              items: cuzdanlar
                  .map(
                    (w) => DropdownMenuItem(
                      value: w.id,
                      child: Text(
                        '${w.gorunenAd} (${formatKurusTL(w.guncelBakiyeKurus)})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _hedefId = v),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _tip,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Transfer Türü'),
              items: const [
                DropdownMenuItem(
                  value: 'virman',
                  child: Text('Hesaplar Arası Aktarım (Virman)'),
                ),
                DropdownMenuItem(
                  value: 'fonTransferi',
                  child: Text('Fon Transferi'),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _tip = v);
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _tutarCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Tutar (₺)'),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _aciklamaCtrl,
              decoration: const InputDecoration(
                labelText: 'Açıklama (Opsiyonel)',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(_error!, style: TextStyle(color: c.dangerText)),
            ],
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: Text(_submitting ? 'Aktarılıyor...' : 'Transfer Yap'),
            ),
          ],
        ),
      ),
    );
  }
}
