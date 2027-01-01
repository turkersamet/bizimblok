import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_state_views.dart';
import '../../core/widgets/global_top_bar_actions.dart';

final denetciPanelProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) async {
  return ref.read(apiClientProvider).callRpc('denetciPanelOzeti');
});

/// `/panel/denetci` — Denetçi için salt okunur finans/mutabakat/belge ve şerh paneli.
class DenetciPanelPage extends ConsumerWidget {
  const DenetciPanelPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(denetciPanelProvider);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Denetim Paneli'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(denetciPanelProvider),
          ),
          const GlobalTopBarActions(),
        ],
      ),
      body: SafeArea(
        child: asyncData.when(
          loading: () => const AppLoadingSkeleton(itemCount: 4),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(denetciPanelProvider),
          ),
          data: (data) {
            final cuzdanlar = _dMaps(data['cuzdanlar']);
            final uyarilar = _dMaps(data['mutabakatUyarilari']);
            final serhler = _dMaps(data['serhler']);
            final kararlar = _dMaps(data['kararlar']);
            final belgeler = _dMaps(data['belgeler']);

            return DefaultTabController(
              length: 4,
              child: Column(
                children: [
                  const TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: [
                      Tab(text: 'Kasa & Mutabakat'),
                      Tab(text: 'Şerhlerim'),
                      Tab(text: 'Kararlar'),
                      Tab(text: 'Belgeler'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        ListView(
                          padding: EdgeInsets.all(pad),
                          children: [
                            Text(
                              'Cüzdan Bakiyeleri (Salt Okunur)',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            for (final cz in cuzdanlar)
                              Card(
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: ListTile(
                                  leading: const Icon(
                                    Icons.account_balance_outlined,
                                  ),
                                  title: Text('${cz['gorunenAd']}'),
                                  subtitle: Text(
                                    '${cz['tip']} · ${cz['fonTuru']}',
                                  ),
                                  trailing: Text(
                                    formatKurusTL(
                                      (cz['guncelBakiyeKurus'] as num?)
                                              ?.toInt() ??
                                          0,
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Mutabakat Uyarıları',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            if (uyarilar.isEmpty)
                              const _DenEmpty('Açık mutabakat uyarısı yok.'),
                            for (final u in uyarilar)
                              Card(
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: ListTile(
                                  leading: const Icon(Icons.warning_amber),
                                  title: Text(
                                    '${u['kontrolTipi']} (${u['durum']})',
                                  ),
                                  subtitle: Text('${u['cozumNotu']}'),
                                  trailing: Text(
                                    formatKurusTL(
                                      (u['farkKurus'] as num?)?.toInt() ?? 0,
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
                            if (serhler.isEmpty)
                              const _DenEmpty('Denetim şerhi bulunmuyor.'),
                            for (final s in serhler)
                              Card(
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: ListTile(
                                  leading: const Icon(
                                    Icons.fact_check_outlined,
                                  ),
                                  title: Text('${s['notMetni']}'),
                                  subtitle: Text(
                                    '${s['hedefKoleksiyon']} · ${s['hedefId']}',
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
                        ListView(
                          padding: EdgeInsets.all(pad),
                          children: [
                            for (final b in belgeler)
                              Card(
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: ListTile(
                                  leading: const Icon(
                                    Icons.description_outlined,
                                  ),
                                  title: Text('${b['baslik']}'),
                                  subtitle: Text(
                                    '${b['tur']} · Bitiş: ${b['sonGecerlilikTarihi'] ?? '-'}',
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

class _DenEmpty extends StatelessWidget {
  const _DenEmpty(this.text);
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

List<Map<String, dynamic>> _dMaps(dynamic raw) => raw is List
    ? raw.whereType<Map<String, dynamic>>().toList(growable: false)
    : const [];
