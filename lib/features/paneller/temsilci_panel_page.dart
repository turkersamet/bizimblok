import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_state_views.dart';
import '../../core/widgets/global_top_bar_actions.dart';

final temsilciPanelProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) async {
  return ref.read(apiClientProvider).callRpc('temsilciPanelOzeti');
});

/// `/panel/temsilci` — Blok temsilcisi için sadece kendi bloğuna özel panel.
class TemsilciPanelPage extends ConsumerWidget {
  const TemsilciPanelPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(temsilciPanelProvider);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Blok Temsilcisi Paneli'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(temsilciPanelProvider),
          ),
          const GlobalTopBarActions(),
        ],
      ),
      body: SafeArea(
        child: asyncData.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(temsilciPanelProvider),
          ),
          data: (data) {
            final bloklar = _tmMaps(data['bloklar']);
            final notlar = _tmMaps(data['blokNotlari']);
            final kararlar = _tmMaps(data['kararlar']);

            return DefaultTabController(
              length: 3,
              child: Column(
                children: [
                  const TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: [
                      Tab(text: 'Blok Özeti'),
                      Tab(text: 'Notlar & Talepler'),
                      Tab(text: 'Kurul Kararları'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        ListView(
                          padding: EdgeInsets.all(pad),
                          children: [
                            if (bloklar.isEmpty)
                              const _TemEmpty('Atanmış blok bulunmuyor.'),
                            for (final b in bloklar)
                              Card(
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: ListTile(
                                  leading: const Icon(Icons.apartment_outlined),
                                  title: Text('${b['ad']}'),
                                  subtitle: Text(
                                    'Bölüm: ${b['toplamBolum']} · Açık Talep: ${b['acikTalep']}',
                                  ),
                                  trailing: Text(
                                    formatKurusTL(
                                      (b['gecikmisToplamKurus'] as num?)
                                              ?.toInt() ??
                                          0,
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        ListView(
                          padding: EdgeInsets.all(pad),
                          children: [
                            if (notlar.isEmpty)
                              const _TemEmpty('Blok notu veya talep yok.'),
                            for (final n in notlar)
                              Card(
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: ListTile(
                                  leading: const Icon(Icons.note_alt_outlined),
                                  title: Text('${n['baslik']}'),
                                  subtitle: Text(
                                    '${n['kategori']} · ${n['durum']}\n${n['aciklama']}',
                                  ),
                                ),
                              ),
                          ],
                        ),
                        ListView(
                          padding: EdgeInsets.all(pad),
                          children: [
                            for (final k in kararlar)
                              Card(
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: ListTile(
                                  leading: const Icon(Icons.gavel_outlined),
                                  title: Text(
                                    '${k['kararNo']} — ${k['baslik']}',
                                  ),
                                  subtitle: Text(
                                    '${k['tur']} · ${k['kararTarihi']}',
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TemEmpty extends StatelessWidget {
  const _TemEmpty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Text(
        text,
        style: TextStyle(color: context.appColors.secondaryText),
      ),
    ),
  );
}

List<Map<String, dynamic>> _tmMaps(dynamic raw) => raw is List
    ? raw.whereType<Map<String, dynamic>>().toList(growable: false)
    : const [];
