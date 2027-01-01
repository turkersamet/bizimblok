import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_state_views.dart';
import '../../core/widgets/global_top_bar_actions.dart';

final personelPanelProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) async {
  return ref.read(apiClientProvider).callRpc('personelPanelOzeti');
});

/// `/panel/personel` — Personelin görev alanına (`guvenlik`, `teknik`,
/// `temizlik`, `danisma`) göre dinamik olarak şekillenen izole panel.
class PersonelPanelPage extends ConsumerWidget {
  const PersonelPanelPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(personelPanelProvider);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Personel Panelim'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(personelPanelProvider),
          ),
          const GlobalTopBarActions(),
        ],
      ),
      body: SafeArea(
        child: asyncData.when(
          loading: () => const AppLoadingSkeleton(itemCount: 4),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(personelPanelProvider),
          ),
          data: (data) {
            final alanlar = ((data['gorevAlanlari'] as List?) ?? const [])
                .map((e) => e.toString())
                .toSet();
            final isGuv = alanlar.contains('guvenlik');
            final isGuvOrDan = isGuv || alanlar.contains('danisma');
            final isTek = alanlar.contains('teknik');
            final isTem = alanlar.contains('temizlik');

            final gorevler = _pMaps(data['gorevler']);
            final ziyaretciler = _pMaps(data['ziyaretciler']);
            final kargolar = _pMaps(data['kargolar']);
            final vardiyalar = _pMaps(data['vardiyalar']);
            final olcumler = _pMaps(data['olcumler']);
            final stoklar = _pMaps(data['stoklar']);
            final izinler = _pMaps(data['izinler']);

            final tabs = <Tab>[
              const Tab(text: 'Görevlerim'),
              if (isGuv) const Tab(text: 'Kapı & Ziyaretçi'),
              if (isGuvOrDan) const Tab(text: 'Kargo & Emanet'),
              if (isGuv) const Tab(text: 'Vardiya Devri'),
              if (isTek) const Tab(text: 'Teknik Ölçümler'),
              if (isTem) const Tab(text: 'Stok'),
              const Tab(text: 'İzinlerim'),
            ];

            final views = <Widget>[
              ListView(
                padding: EdgeInsets.all(pad),
                children: [
                  if (gorevler.isEmpty)
                    const _PerEmpty('Aktif görev kaydınız bulunmuyor.'),
                  for (final g in gorevler)
                    Card(
                      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: ListTile(
                        leading: const Icon(Icons.task_alt_outlined),
                        title: Text('${g['baslik']}'),
                        subtitle: Text(
                          '${g['gorevAlani']} · ${g['oncelik']} · ${g['durum']}\n${g['aciklama']}',
                        ),
                      ),
                    ),
                ],
              ),
              if (isGuv)
                ListView(
                  padding: EdgeInsets.all(pad),
                  children: [
                    if (ziyaretciler.isEmpty)
                      const _PerEmpty('Ziyaretçi kaydı bulunmuyor.'),
                    for (final z in ziyaretciler)
                      Card(
                        margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: ListTile(
                          leading: const Icon(Icons.directions_car_outlined),
                          title: Text('${z['ziyaretciAdi']}'),
                          subtitle: Text(
                            'Plaka: ${z['plaka'] == '' ? '-' : z['plaka']} · Giriş: ${'${z['girisZamani']}'.split('T').first}',
                          ),
                          trailing: Chip(
                            label: Text(
                              z['cikisZamani'] == null ? 'İçeride' : 'Çıktı',
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ),
                  ],
                ),
              if (isGuvOrDan)
                ListView(
                  padding: EdgeInsets.all(pad),
                  children: [
                    if (kargolar.isEmpty)
                      const _PerEmpty('Kargo / emanet kaydı bulunmuyor.'),
                    for (final k in kargolar)
                      Card(
                        margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: ListTile(
                          leading: const Icon(Icons.inventory_2_outlined),
                          title: Text('${k['hedefDaire']} · ${k['tur']}'),
                          subtitle: Text('${k['aciklama']}'),
                          trailing: Chip(
                            label: Text(
                              k['teslimEdildiMi'] == true
                                  ? 'Teslim'
                                  : 'Bekliyor',
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ),
                  ],
                ),
              if (isGuv)
                ListView(
                  padding: EdgeInsets.all(pad),
                  children: [
                    if (vardiyalar.isEmpty)
                      const _PerEmpty('Vardiya devir kaydı bulunmuyor.'),
                    for (final v in vardiyalar)
                      Card(
                        margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: ListTile(
                          leading: const Icon(Icons.swap_horiz_outlined),
                          title: Text(
                            '${v['devredenAdi']} → ${v['devralanAdi']}',
                          ),
                          subtitle: Text(
                            'Olay: ${v['acikOlaylar']}\nEmanet: ${v['emanetOzeti']}\nEkipman: ${v['arizaliEkipman']}',
                          ),
                        ),
                      ),
                  ],
                ),
              if (isTek)
                ListView(
                  padding: EdgeInsets.all(pad),
                  children: [
                    if (olcumler.isEmpty)
                      const _PerEmpty('Teknik ölçüm kaydı bulunmuyor.'),
                    for (final o in olcumler)
                      Card(
                        margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: ListTile(
                          leading: const Icon(Icons.speed_outlined),
                          title: Text('${o['alan']} · ${o['olcumTipi']}'),
                          subtitle: Text('${o['notMetni']}'),
                          trailing: Text(
                            '${o['deger']}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                  ],
                ),
              if (isTem)
                ListView(
                  padding: EdgeInsets.all(pad),
                  children: [
                    if (stoklar.isEmpty)
                      const _PerEmpty('Stok bildirimi bulunmuyor.'),
                    for (final s in stoklar)
                      Card(
                        margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: ListTile(
                          leading: const Icon(Icons.cleaning_services_outlined),
                          title: Text('${s['malzemeAdi']}'),
                          subtitle: Text('${s['miktarNotu']}'),
                          trailing: Chip(
                            label: Text('${s['durum']}'),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ),
                  ],
                ),
              ListView(
                padding: EdgeInsets.all(pad),
                children: [
                  if (izinler.isEmpty)
                    const _PerEmpty('Kayıtlı izin bilginiz bulunmuyor.'),
                  for (final i in izinler)
                    Card(
                      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: ListTile(
                        leading: const Icon(Icons.event_available_outlined),
                        title: Text('${i['tur']}'),
                        subtitle: Text(
                          '${i['baslangicTarihi']} – ${i['bitisTarihi'] ?? '-'}\n${i['aciklama']}',
                        ),
                      ),
                    ),
                ],
              ),
            ];

            return DefaultTabController(
              length: tabs.length,
              child: Column(
                children: [
                  TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: tabs,
                  ),
                  Expanded(child: TabBarView(children: views)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PerEmpty extends StatelessWidget {
  const _PerEmpty(this.text);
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

List<Map<String, dynamic>> _pMaps(dynamic raw) => raw is List
    ? raw.whereType<Map<String, dynamic>>().toList(growable: false)
    : const [];
