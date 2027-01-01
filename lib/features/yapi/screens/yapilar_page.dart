import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_models.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../../../core/widgets/global_top_bar_actions.dart';
import '../models/yapi_models.dart';
import '../widgets/yapi_karti.dart';

final yapilarListProvider = FutureProvider.autoDispose<List<Yapi>>((ref) async {
  final page = await ref
      .read(apiClientProvider)
      .callListRpc<Yapi>('yapilarListele', itemParser: Yapi.fromSnakeJson);
  return page.items;
});

/// `/yapilar` — Canlı Supabase PostgreSQL yapı listesi.
class YapilarPage extends ConsumerWidget {
  const YapilarPage({super.key});

  Future<void> _bosYapiOlustur(BuildContext context, WidgetRef ref) async {
    final adCtrl = TextEditingController();
    final arsaCtrl = TextEditingController(text: '1000');
    final vnCtrl = TextEditingController();
    final vdCtrl = TextEditingController();
    String tur = 'apartman';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Boş Yapı Oluştur'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: adCtrl,
                  decoration: const InputDecoration(labelText: 'Yapı Adı'),
                ),
                const SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<String>(
                  initialValue: tur,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Yapı Türü'),
                  items: const [
                    DropdownMenuItem(
                      value: 'apartman',
                      child: Text('Apartman'),
                    ),
                    DropdownMenuItem(value: 'site', child: Text('Site')),
                  ],
                  onChanged: (v) {
                    if (v != null) setModalState(() => tur = v);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: arsaCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Arsa Alanı (m²)',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: vnCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Vergi No (Opsiyonel)',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: vdCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Vergi Dairesi (Opsiyonel)',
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
      ),
    );
    final ad = adCtrl.text.trim();
    final arsa =
        double.tryParse(arsaCtrl.text.trim().replaceAll(',', '.')) ?? 1000;
    final vn = vnCtrl.text.trim();
    final vd = vdCtrl.text.trim();
    adCtrl.dispose();
    arsaCtrl.dispose();
    vnCtrl.dispose();
    vdCtrl.dispose();
    if (ok != true || ad.isEmpty) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'yapiOlustur',
            body: <String, dynamic>{
              'ad': ad,
              'tip': 'ana',
              'tur': tur,
              'arsaAlani': arsa,
              if (vn.isNotEmpty) 'vergiNumarasi': vn,
              if (vd.isNotEmpty) 'vergiDairesi': vd,
            },
          );
      ref.invalidate(yapilarListProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('"$ad" oluşturuldu.')));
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
    final asyncYapilar = ref.watch(yapilarListProvider);
    final baglam = ref.watch(kullaniciBaglamProvider).value;
    final canCreateYapi = baglam?.hasAnyYonetici ?? false;
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yapılarım'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(yapilarListProvider),
          ),
          if (canCreateYapi) ...[
            IconButton(
              tooltip: 'Boş Yapı Ekle',
              icon: const Icon(Icons.domain_add_outlined),
              onPressed: () => _bosYapiOlustur(context, ref),
            ),
            IconButton(
              tooltip: 'Yeni Yapı (Hızlı Kurulum)',
              icon: const Icon(Icons.add),
              onPressed: () => context.push(RoutePaths.yapiYeni),
            ),
          ],
          const GlobalTopBarActions(),
        ],
      ),
      body: SafeArea(
        child: asyncYapilar.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(yapilarListProvider),
          ),
          data: (yapilar) {
            if (yapilar.isEmpty) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted) context.go(RoutePaths.baslangic);
              });
              return const AppLoadingSkeleton(itemCount: 2);
            }
            return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(yapilarListProvider);
                await ref.read(yapilarListProvider.future);
              },
              child: ListView.separated(
                padding: EdgeInsets.all(pad),
                itemCount: yapilar.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, i) => YapiKarti(
                  yapi: yapilar[i],
                  onTap: () => context.push(
                    '/yapi/${yapilar[i].id}?ad=${Uri.encodeComponent(yapilar[i].ad)}',
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
