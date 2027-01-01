import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_state_views.dart';
import '../../core/widgets/global_top_bar_actions.dart';

final sakinPanelProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) async {
  return ref.read(apiClientProvider).callRpc('sakinPanelOzeti');
});

/// `/panel/sakin` — Malik, Kiracı ve Hane Halkı (`sakin`) için izole panel.
/// `sakin` (hane halkı) rolünde finans/borç/ödeme sekmeleri tamamen gizlenir.
class SakinPanelPage extends ConsumerWidget {
  const SakinPanelPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(sakinPanelProvider);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);
    final c = context.appColors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sakin Panelim'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(sakinPanelProvider),
          ),
          const GlobalTopBarActions(),
        ],
      ),
      body: SafeArea(
        child: asyncData.when(
          loading: () => const AppLoadingSkeleton(itemCount: 4),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(sakinPanelProvider),
          ),
          data: (data) {
            final finansYetkili = data['finansYetkiliMi'] == true;
            final bolumler = _listOfMaps(data['bolumler']);
            final tahakkuklar = _listOfMaps(data['tahakkuklar']);
            final tahsilatlar = _listOfMaps(data['tahsilatlar']);
            final duyurular = _listOfMaps(data['duyurular']);
            final talepler = _listOfMaps(data['talepler']);
            final hane = _listOfMaps(data['haneBilgileri']);
            final anketler = _listOfMaps(data['anketler']);

            final tabs = <Tab>[
              const Tab(text: 'Dairelerim'),
              if (finansYetkili) const Tab(text: 'Borç & Ödeme'),
              const Tab(text: 'Duyuru'),
              const Tab(text: 'Talep'),
              const Tab(text: 'Hanem'),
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
                  Expanded(
                    child: TabBarView(
                      children: [
                        // 1. Dairelerim
                        ListView(
                          padding: EdgeInsets.all(pad),
                          children: [
                            if (bolumler.isEmpty)
                              const _EmptyCard(
                                text: 'Henüz atanmış bölümünüz bulunmuyor.',
                              ),
                            for (final b in bolumler)
                              _PanelCard(
                                icon: Icons.home_outlined,
                                title:
                                    '${_str(b['ustYapiAdi']).isNotEmpty ? '${_str(b['ustYapiAdi'])} - ' : ''}${_str(b['yapiAdi'])} - ${_str(b['kapiNumarasi'])}',
                                subtitle:
                                    'Durum: ${_str(b['dolulukDurumu'])} · Tip: ${_str(b['tip'])}',
                                trailing: finansYetkili
                                    ? _AmountPill(
                                        label: formatKurusTL(
                                          _int(b['gecikmisBakiyeKurus']),
                                        ),
                                        highlight:
                                            _int(b['gecikmisBakiyeKurus']) > 0,
                                      )
                                    : null,
                                extra: finansYetkili
                                    ? Wrap(
                                        spacing: AppSpacing.xs,
                                        runSpacing: AppSpacing.xs,
                                        children: [
                                          FilledButton.tonalIcon(
                                            onPressed: () => context.push(
                                              '/yapi/${_str(b['yapiId'])}/sakin-bakiye',
                                            ),
                                            icon: const Icon(
                                              Icons
                                                  .account_balance_wallet_outlined,
                                              size: 16,
                                            ),
                                            label: const Text(
                                              'Bakiye & Dekont',
                                            ),
                                          ),
                                        ],
                                      )
                                    : null,
                              ),
                            if (anketler.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                'Aktif Anketler',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              for (final a in anketler)
                                _PanelCard(
                                  icon: Icons.poll_outlined,
                                  title: _str(a['baslik']),
                                  subtitle:
                                      '${((a['secenekler'] as List?) ?? const []).length} seçenek',
                                ),
                            ],
                          ],
                        ),
                        // 2. Borç & Ödeme (sadece malik / kiracı)
                        if (finansYetkili)
                          ListView(
                            padding: EdgeInsets.all(pad),
                            children: [
                              Text(
                                'Tahakkuklarım',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              if (tahakkuklar.isEmpty)
                                const _EmptyCard(
                                  text: 'Kayıtlı tahakkuk bulunmuyor.',
                                ),
                              for (final t in tahakkuklar)
                                _PanelCard(
                                  icon: t['gecikmeyeDustuMu'] == true
                                      ? Icons.warning_amber_outlined
                                      : Icons.receipt_outlined,
                                  iconColor: t['gecikmeyeDustuMu'] == true
                                      ? c.dangerText
                                      : null,
                                  title: _str(t['aciklama']),
                                  subtitle:
                                      '${_str(t['bolumAdi'])} · Son Ödeme: ${_str(t['sonOdeme']).isEmpty ? '-' : _str(t['sonOdeme'])}',
                                  trailing: _AmountPill(
                                    label: formatKurusTL(
                                      _int(t['guncelBakiyeKurus']),
                                    ),
                                    highlight: _int(t['guncelBakiyeKurus']) > 0,
                                  ),
                                ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                'Ödeme Geçmişim',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              if (tahsilatlar.isEmpty)
                                const _EmptyCard(
                                  text: 'Henüz ödeme kaydı bulunmuyor.',
                                ),
                              for (final ts in tahsilatlar)
                                _PanelCard(
                                  icon: Icons.check_circle_outline,
                                  title: _str(ts['aciklama']).isEmpty
                                      ? 'Ödeme (${_str(ts['yontem'])})'
                                      : _str(ts['aciklama']),
                                  subtitle:
                                      'Yöntem: ${_str(ts['yontem'])} · ${_str(ts['zamani']).split('T').first}',
                                  trailing: _AmountPill(
                                    label: formatKurusTL(
                                      _int(ts['tutarKurus']),
                                    ),
                                    highlight: false,
                                  ),
                                ),
                            ],
                          ),
                        // 3. Duyurular
                        ListView(
                          padding: EdgeInsets.all(pad),
                          children: [
                            if (duyurular.isEmpty)
                              const _EmptyCard(
                                text: 'Henüz yayınlanmış duyuru yok.',
                              ),
                            for (final d in duyurular)
                              _PanelCard(
                                icon: Icons.campaign_outlined,
                                title: _str(d['baslik']),
                                subtitle: _str(d['icerik']),
                              ),
                          ],
                        ),
                        // 4. Taleplerim
                        ListView(
                          padding: EdgeInsets.all(pad),
                          children: [
                            if (talepler.isEmpty)
                              const _EmptyCard(
                                text: 'Henüz talep kaydınız bulunmuyor.',
                              ),
                            for (final tl in talepler)
                              _PanelCard(
                                icon: Icons.support_agent_outlined,
                                title: _str(tl['baslik']),
                                subtitle:
                                    'Durum: ${_str(tl['durum'])} · Öncelik: ${_str(tl['oncelik'])}\n${_str(tl['aciklama'])}${_str(tl['yanitMetni']).isNotEmpty ? '\nYanıt: ${_str(tl['yanitMetni'])}' : ''}',
                              ),
                          ],
                        ),
                        // 5. Hanem
                        ListView(
                          padding: EdgeInsets.all(pad),
                          children: [
                            if (hane.isEmpty)
                              const _EmptyCard(
                                text:
                                    'Hane bilginiz (araç plakası, evcil hayvan, acil yakın) eklenmemiş.',
                              ),
                            for (final h in hane)
                              _PanelCard(
                                icon: Icons.family_restroom_outlined,
                                title:
                                    '${_str(h['bilgiTipi'])}: ${_str(h['deger'])}',
                                subtitle: _str(h['aciklama']),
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

class _PanelCard extends StatelessWidget {
  const _PanelCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.extra,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final Widget? extra;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: iconColor ?? c.brandText),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: c.secondaryText,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  trailing!,
                ],
              ],
            ),
            if (extra != null) ...[
              const SizedBox(height: AppSpacing.xs),
              extra!,
            ],
          ],
        ),
      ),
    );
  }
}

class _AmountPill extends StatelessWidget {
  const _AmountPill({required this.label, required this.highlight});

  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: highlight ? c.dangerContainer : c.successContainer,
        borderRadius: AppRadius.controlBorder,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: highlight ? c.dangerText : c.successText,
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Text(
          text,
          style: TextStyle(color: context.appColors.secondaryText),
        ),
      ),
    );
  }
}

List<Map<String, dynamic>> _listOfMaps(dynamic raw) {
  if (raw is! List) return const [];
  return raw.whereType<Map<String, dynamic>>().toList(growable: false);
}

String _str(dynamic v) => v == null ? '' : v.toString();

int _int(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
