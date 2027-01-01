import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_state_views.dart';
import '../../core/widgets/global_top_bar_actions.dart';

final avukatPanelProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) async {
  return ref.read(apiClientProvider).callRpc('avukatDosyalarimGetir');
});

/// `/panel/avukat` — Avukat / Vekil için yapı listesi içermeyen izole dava paneli.
class AvukatPanelPage extends ConsumerWidget {
  const AvukatPanelPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(avukatPanelProvider);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);
    final c = context.appColors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dava & İcra Dosyalarım'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(avukatPanelProvider),
          ),
          const GlobalTopBarActions(),
        ],
      ),
      body: SafeArea(
        child: asyncData.when(
          loading: () => const AppLoadingSkeleton(itemCount: 4),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(avukatPanelProvider),
          ),
          data: (data) {
            final davalar = _maps(data['davalar']);
            final masraflar = _maps(data['masraflar']);
            final notlar = _maps(data['durusmaNotlari']);
            final ozelHukuk = _maps(data['ozelHukukKayitlari']);

            return DefaultTabController(
              length: 4,
              child: Column(
                children: [
                  const TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: [
                      Tab(text: 'Dosyalarım'),
                      Tab(text: 'Duruşma Notları'),
                      Tab(text: 'Masraflar'),
                      Tab(text: 'Özel Hukuk'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        ListView(
                          padding: EdgeInsets.all(pad),
                          children: [
                            if (davalar.isEmpty)
                              const _AvukatEmpty('Atanmış dava dosyası yok.'),
                            for (final d in davalar)
                              Card(
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpacing.sm),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: AppSpacing.xs,
                                        runSpacing: AppSpacing.xxs,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.gavel_outlined,
                                            size: 18,
                                            color: c.brandText,
                                          ),
                                          Text(
                                            '${d['dosyaNo']}',
                                            style: Theme.of(
                                              context,
                                            ).textTheme.titleSmall,
                                          ),
                                          Chip(
                                            label: Text('${d['durum']}'),
                                            visualDensity:
                                                VisualDensity.compact,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${d['mahkemeAdi']}',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: c.secondaryText,
                                        ),
                                      ),
                                      if ('${d['hukukiAsama'] ?? ''}'
                                          .isNotEmpty)
                                        Text(
                                          'Aşama: ${d['hukukiAsama']} · Kategori: ${d['davaKategorisi']}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: c.secondaryText,
                                          ),
                                        ),
                                      if ('${d['aciklama'] ?? ''}'.isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 4,
                                          ),
                                          child: Text('${d['aciklama']}'),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        ListView(
                          padding: EdgeInsets.all(pad),
                          children: [
                            if (notlar.isEmpty)
                              const _AvukatEmpty('Duruşma notu bulunmuyor.'),
                            for (final n in notlar)
                              Card(
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: ListTile(
                                  leading: const Icon(Icons.event_note),
                                  title: Text('${n['baslik']}'),
                                  subtitle: Text(
                                    '${n['tarih']} · ${n['notMetni']}',
                                  ),
                                ),
                              ),
                          ],
                        ),
                        ListView(
                          padding: EdgeInsets.all(pad),
                          children: [
                            if (masraflar.isEmpty)
                              const _AvukatEmpty('Masraf kaydı bulunmuyor.'),
                            for (final m in masraflar)
                              Card(
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: ListTile(
                                  leading: const Icon(Icons.receipt_long),
                                  title: Text('${m['aciklama']}'),
                                  subtitle: Text('Durum: ${m['durum']}'),
                                  trailing: Text(
                                    formatKurusTL(
                                      (m['tutarKurus'] as num?)?.toInt() ?? 0,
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
                            if (ozelHukuk.isEmpty)
                              const _AvukatEmpty(
                                'Özel hukuk kaydı bulunmuyor.',
                              ),
                            for (final o in ozelHukuk)
                              Card(
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: ListTile(
                                  leading: const Icon(Icons.folder_special),
                                  title: Text(
                                    '${o['tur']}${'${o['bolumBilgisi']}'.isNotEmpty ? ' · ${o['bolumBilgisi']}' : ''}',
                                  ),
                                  subtitle: Text('${o['aciklama']}'),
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

class _AvukatEmpty extends StatelessWidget {
  const _AvukatEmpty(this.text);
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

List<Map<String, dynamic>> _maps(dynamic raw) => raw is List
    ? raw.whereType<Map<String, dynamic>>().toList(growable: false)
    : const [];
