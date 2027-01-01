import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_state_views.dart';
import '../../core/widgets/global_top_bar_actions.dart';

final tedarikciPanelProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) async {
    return ref.read(apiClientProvider).callRpc('tedarikciIslerimGetir');
  },
);

/// `/panel/tedarikci` — Tedarikçi için yapı listesi içermeyen izole iş paneli.
class TedarikciPanelPage extends ConsumerWidget {
  const TedarikciPanelPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(tedarikciPanelProvider);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);
    final c = context.appColors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tedarikçi İşlerim'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(tedarikciPanelProvider),
          ),
          const GlobalTopBarActions(),
        ],
      ),
      body: SafeArea(
        child: asyncData.when(
          loading: () => const AppLoadingSkeleton(itemCount: 4),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(tedarikciPanelProvider),
          ),
          data: (data) {
            final isEmirleri = _tMaps(data['isEmirleri']);
            final teklifler = _tMaps(data['teklifler']);
            final sozlesmeler = _tMaps(data['sozlesmeler']);
            final ibanlar = _tMaps(data['ibanlar']);

            return DefaultTabController(
              length: 4,
              child: Column(
                children: [
                  const TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: [
                      Tab(text: 'İş Emirlerim'),
                      Tab(text: 'Tekliflerim'),
                      Tab(text: 'Sözleşmelerim'),
                      Tab(text: 'IBAN'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        ListView(
                          padding: EdgeInsets.all(pad),
                          children: [
                            if (isEmirleri.isEmpty)
                              const _TedEmpty(
                                'Size atanmış iş emri bulunmuyor.',
                              ),
                            for (final e in isEmirleri)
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
                                            Icons.handyman_outlined,
                                            size: 18,
                                            color: c.brandText,
                                          ),
                                          Text(
                                            '${e['baslik']}',
                                            style: Theme.of(
                                              context,
                                            ).textTheme.titleSmall,
                                          ),
                                          Chip(
                                            label: Text('${e['durum']}'),
                                            visualDensity:
                                                VisualDensity.compact,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Konum: ${e['konumDetay']} · İletişim: ${e['iletisimKisi']}',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: c.secondaryText,
                                        ),
                                      ),
                                      Text(
                                        'Tutar: ${formatKurusTL((e['tutarKurus'] as num?)?.toInt() ?? 0)}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if ('${e['servisNotu'] ?? ''}'.isNotEmpty)
                                        Text('Not: ${e['servisNotu']}'),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        ListView(
                          padding: EdgeInsets.all(pad),
                          children: [
                            if (teklifler.isEmpty)
                              const _TedEmpty('Teklif kaydınız bulunmuyor.'),
                            for (final tk in teklifler)
                              Card(
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: ListTile(
                                  leading: Icon(
                                    tk['secildiMi'] == true
                                        ? Icons.check_circle
                                        : Icons.request_quote_outlined,
                                    color: tk['secildiMi'] == true
                                        ? c.successText
                                        : c.brandText,
                                  ),
                                  title: Text('${tk['isBasligi']}'),
                                  subtitle: Text('${tk['gerekce']}'),
                                  trailing: Text(
                                    formatKurusTL(
                                      (tk['tutarKurus'] as num?)?.toInt() ?? 0,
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
                            if (sozlesmeler.isEmpty)
                              const _TedEmpty('Sözleşme kaydınız bulunmuyor.'),
                            for (final s in sozlesmeler)
                              Card(
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: ListTile(
                                  leading: const Icon(
                                    Icons.description_outlined,
                                  ),
                                  title: Text('${s['isTanimi']}'),
                                  subtitle: Text(
                                    'Bitiş: ${s['bitisTarihi'] ?? '-'} · Stopaj: %${s['stopajOrani']}',
                                  ),
                                  trailing: Text(
                                    formatKurusTL(
                                      (s['toplamTutarKurus'] as num?)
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
                            if (ibanlar.isEmpty)
                              const _TedEmpty('Kayıtlı IBAN bulunmuyor.'),
                            for (final i in ibanlar)
                              Card(
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: ListTile(
                                  leading: const Icon(Icons.account_balance),
                                  title: Text('${i['bankaAdi']}'),
                                  subtitle: Text('${i['ibanNo']}'),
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

class _TedEmpty extends StatelessWidget {
  const _TedEmpty(this.text);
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

List<Map<String, dynamic>> _tMaps(dynamic raw) => raw is List
    ? raw.whereType<Map<String, dynamic>>().toList(growable: false)
    : const [];
