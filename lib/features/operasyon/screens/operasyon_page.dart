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

final taleplerProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'taleplerListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

final duyurularProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'duyurularListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

final kararlarProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'kararlarListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

final belgelerProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'belgelerListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

final denetimKayitlariProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'denetimKayitlariListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/yapi/:yapiId/operasyon` — Faz 1.6 birleşik operasyon ve denetim ekranı
/// (`Talepler`, `Duyurular`, `Kararlar`, `Belgeler`, `Denetim`).
class OperasyonPage extends ConsumerWidget {
  const OperasyonPage({super.key, required this.yapiId, this.initialTab = 0});

  final String yapiId;
  final int initialTab;

  Future<void> _talepDurumGuncelle(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> talep,
  ) async {
    String seciliDurum = (talep['durum'] as String?) ?? 'inceleniyor';
    final yanitCtrl = TextEditingController(
      text: (talep['yanit_metni'] as String?) ?? '',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          title: const Text('Talep Durumunu Güncelle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: seciliDurum,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Yeni Durum'),
                  items: const [
                    DropdownMenuItem(value: 'acik', child: Text('Açık')),
                    DropdownMenuItem(
                      value: 'inceleniyor',
                      child: Text('İnceleniyor'),
                    ),
                    DropdownMenuItem(value: 'islemde', child: Text('İşlemde')),
                    DropdownMenuItem(value: 'cozuldu', child: Text('Çözüldü')),
                    DropdownMenuItem(
                      value: 'kapatildi',
                      child: Text('Kapatıldı'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setStateDlg(() => seciliDurum = v);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: yanitCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Yanıt / Not (Opsiyonel)',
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
              child: const Text('Güncelle'),
            ),
          ],
        ),
      ),
    );
    final yanit = yanitCtrl.text.trim();
    yanitCtrl.dispose();
    if (ok != true) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'talepDurumGuncelle',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'talepId': talep['id'],
              'durum': seciliDurum,
              if (yanit.isNotEmpty) 'yanitMetni': yanit,
            },
          );
      ref.invalidate(taleplerProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _yeniTalep(BuildContext context, WidgetRef ref) async {
    final baslikCtrl = TextEditingController();
    final aciklamaCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Talep'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: baslikCtrl,
                decoration: const InputDecoration(labelText: 'Başlık'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: aciklamaCtrl,
                maxLines: 3,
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
    final baslik = baslikCtrl.text.trim();
    final aciklama = aciklamaCtrl.text.trim();
    baslikCtrl.dispose();
    aciklamaCtrl.dispose();
    if (ok != true || baslik.length < 3 || aciklama.length < 5) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'talepOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'baslik': baslik,
              'aciklama': aciklama,
            },
          );
      ref.invalidate(taleplerProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _yeniDuyuru(BuildContext context, WidgetRef ref) async {
    final baslikCtrl = TextEditingController();
    final icerikCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Duyuru'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: baslikCtrl,
                decoration: const InputDecoration(labelText: 'Başlık'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: icerikCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'İçerik'),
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
            child: const Text('Yayınla'),
          ),
        ],
      ),
    );
    final baslik = baslikCtrl.text.trim();
    final icerik = icerikCtrl.text.trim();
    baslikCtrl.dispose();
    icerikCtrl.dispose();
    if (ok != true || baslik.length < 3 || icerik.length < 5) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'duyuruOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'baslik': baslik,
              'icerik': icerik,
            },
          );
      ref.invalidate(duyurularProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _yeniKarar(BuildContext context, WidgetRef ref) async {
    final noCtrl = TextEditingController();
    final baslikCtrl = TextEditingController();
    final ozetCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Karar'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: noCtrl,
                decoration: const InputDecoration(
                  labelText: 'Karar No',
                  hintText: '2026/01',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: baslikCtrl,
                decoration: const InputDecoration(labelText: 'Başlık'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: ozetCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Özet'),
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
    final kararNo = noCtrl.text.trim();
    final baslik = baslikCtrl.text.trim();
    final ozet = ozetCtrl.text.trim();
    noCtrl.dispose();
    baslikCtrl.dispose();
    ozetCtrl.dispose();
    if (ok != true || kararNo.isEmpty || baslik.isEmpty || ozet.isEmpty) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'kararOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tur': 'yonetimKurulu',
              'kararNo': kararNo,
              'baslik': baslik,
              'ozet': ozet,
            },
          );
      ref.invalidate(kararlarProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _yeniBelge(BuildContext context, WidgetRef ref) async {
    final baslikCtrl = TextEditingController();
    final yolCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Belge Kaydı'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: baslikCtrl,
                decoration: const InputDecoration(labelText: 'Belge Başlığı'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: yolCtrl,
                decoration: const InputDecoration(
                  labelText: 'Dosya Referansı / Bağlantı',
                  hintText: 'belgeler/yonetim-plani.pdf',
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
    final baslik = baslikCtrl.text.trim();
    final yol = yolCtrl.text.trim();
    baslikCtrl.dispose();
    yolCtrl.dispose();
    if (ok != true || baslik.isEmpty || yol.isEmpty) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'belgeOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tur': 'diger',
              'baslik': baslik,
              'dosyaPath': yol,
            },
          );
      ref.invalidate(belgelerProvider(yapiId));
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
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Operasyon & Denetim'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Talepler'),
              Tab(text: 'Duyurular'),
              Tab(text: 'Kararlar'),
              Tab(text: 'Belgeler'),
              Tab(text: 'Denetim İzi'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              _SimpleListTab(
                asyncItems: ref.watch(taleplerProvider(yapiId)),
                emptyTitle: 'Henüz talep yok.',
                emptyAction: 'Talep Ekle',
                onEmptyAction: () => _yeniTalep(context, ref),
                onRetry: () => ref.invalidate(taleplerProvider(yapiId)),
                padding: pad,
                itemBuilder: (item) => Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xxs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              (item['baslik'] as String?) ?? '',
                              style: AppTypography.body(
                                c.brandText,
                                weight: FontWeight.w600,
                              ),
                            ),
                            AppStatusChip(
                              label: (item['durum'] as String?) ?? 'acik',
                              tone: AppStatusTone.info,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          (item['aciklama'] as String?) ?? '',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () =>
                                _talepDurumGuncelle(context, ref, item),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('Durum Güncelle'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _SimpleListTab(
                asyncItems: ref.watch(duyurularProvider(yapiId)),
                emptyTitle: 'Henüz duyuru yok.',
                emptyAction: 'Duyuru Yayınla',
                onEmptyAction: () => _yeniDuyuru(context, ref),
                onRetry: () => ref.invalidate(duyurularProvider(yapiId)),
                padding: pad,
                itemBuilder: (item) => Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (item['baslik'] as String?) ?? '',
                          style: AppTypography.body(
                            c.brandText,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          (item['icerik'] as String?) ?? '',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _SimpleListTab(
                asyncItems: ref.watch(kararlarProvider(yapiId)),
                emptyTitle: 'Henüz karar kaydı yok.',
                emptyAction: 'Karar Ekle',
                onEmptyAction: () => _yeniKarar(context, ref),
                onRetry: () => ref.invalidate(kararlarProvider(yapiId)),
                padding: pad,
                itemBuilder: (item) => Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xxs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            AppStatusChip(
                              label: (item['karar_no'] as String?) ?? '',
                              tone: AppStatusTone.neutral,
                            ),
                            Text(
                              (item['baslik'] as String?) ?? '',
                              style: AppTypography.body(
                                c.brandText,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          (item['ozet'] as String?) ?? '',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _SimpleListTab(
                asyncItems: ref.watch(belgelerProvider(yapiId)),
                emptyTitle: 'Henüz belge kaydı yok.',
                emptyAction: 'Belge Ekle',
                onEmptyAction: () => _yeniBelge(context, ref),
                onRetry: () => ref.invalidate(belgelerProvider(yapiId)),
                padding: pad,
                itemBuilder: (item) => Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Wrap(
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
                              (item['baslik'] as String?) ?? 'Belge',
                              style: AppTypography.body(
                                c.brandText,
                                weight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              (item['dosya_path'] as String?) ?? '',
                              style: AppTypography.meta(c.secondaryText),
                            ),
                          ],
                        ),
                        AppStatusChip(
                          label: (item['tur'] as String?) ?? 'diger',
                          tone: AppStatusTone.neutral,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _SimpleListTab(
                asyncItems: ref.watch(denetimKayitlariProvider(yapiId)),
                emptyTitle: 'Denetim kaydı bulunamadı.',
                onRetry: () => ref.invalidate(denetimKayitlariProvider(yapiId)),
                padding: pad,
                itemBuilder: (item) {
                  final dt = DateTime.tryParse(
                    (item['olusturulma_tarihi'] as String?) ?? '',
                  );
                  return Card(
                    child: Padding(
                      padding: AppSpacing.cardPadding,
                      child: Wrap(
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
                                '${item['koleksiyon']} · ${item['islem_tipi']}',
                                style: AppTypography.body(
                                  c.brandText,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              if (dt != null)
                                Text(
                                  formatTarihSaatTR(dt),
                                  style: AppTypography.meta(c.secondaryText),
                                ),
                            ],
                          ),
                          const AppStatusChip(
                            label: 'Maskeli',
                            tone: AppStatusTone.neutral,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            final idx = DefaultTabController.maybeOf(context)?.index ?? 0;
            if (idx == 1) {
              _yeniDuyuru(context, ref);
            } else if (idx == 2) {
              _yeniKarar(context, ref);
            } else if (idx == 3) {
              _yeniBelge(context, ref);
            } else {
              _yeniTalep(context, ref);
            }
          },
          icon: const Icon(Icons.add),
          label: const Text('Yeni Kayıt'),
        ),
      ),
    );
  }
}

class _SimpleListTab extends StatelessWidget {
  const _SimpleListTab({
    required this.asyncItems,
    required this.emptyTitle,
    required this.onRetry,
    required this.padding,
    required this.itemBuilder,
    this.emptyAction,
    this.onEmptyAction,
  });

  final AsyncValue<List<Map<String, dynamic>>> asyncItems;
  final String emptyTitle;
  final VoidCallback onRetry;
  final double padding;
  final Widget Function(Map<String, dynamic>) itemBuilder;
  final String? emptyAction;
  final VoidCallback? onEmptyAction;

  @override
  Widget build(BuildContext context) {
    return asyncItems.when(
      loading: () => const AppLoadingSkeleton(itemCount: 3),
      error: (err, _) => AppErrorState(error: err, onRetry: onRetry),
      data: (list) {
        if (list.isEmpty) {
          return AppEmptyState(
            title: emptyTitle,
            description: 'Kayıtlar burada kronolojik olarak listelenir.',
            icon: Icons.inbox_outlined,
            actionLabel: emptyAction,
            onAction: onEmptyAction,
          );
        }
        return ListView.separated(
          padding: EdgeInsets.all(padding),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (_, i) => itemBuilder(list[i]),
        );
      },
    );
  }
}
