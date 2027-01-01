import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_state_views.dart';
import '../../core/widgets/global_top_bar_actions.dart';

final arsivPanelProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) async {
  return ref.read(apiClientProvider).callRpc('arsivPanelOzeti');
});

/// `/panel/arsiv` — Eski yönetici için %100 salt okunur dönem arşivi paneli.
class ArsivPanelPage extends ConsumerWidget {
  const ArsivPanelPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(arsivPanelProvider);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Eski Dönem Arşivi (Salt Okunur)'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(arsivPanelProvider),
          ),
          const GlobalTopBarActions(),
        ],
      ),
      body: SafeArea(
        child: asyncData.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(arsivPanelProvider),
          ),
          data: (data) {
            final yapilar = _aMaps(data['yapilar']);
            final tutanaklar = _aMaps(data['tutanaklar']);
            final eskiButceler = _aMaps(data['eskiButceler']);

            return ListView(
              padding: EdgeInsets.all(pad),
              children: [
                Text(
                  'Görev Yaptığım Yapılar',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                if (yapilar.isEmpty)
                  const _ArsEmpty('Geçmiş yöneticilik kaydınız bulunmuyor.'),
                for (final y in yapilar)
                  Card(
                    margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: ListTile(
                      leading: const Icon(Icons.history_outlined),
                      title: Text('${y['ad']}'),
                      subtitle: Text(
                        'Dönem: ${'${y['gorevBaslangic'] ?? '-'}'.split('T').first} → ${'${y['gorevBitis'] ?? '-'}'.split('T').first}',
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Devir-Teslim Tutanakları',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                for (final t in tutanaklar)
                  Card(
                    margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: ListTile(
                      leading: const Icon(Icons.assignment_turned_in_outlined),
                      title: Text('Durum: ${t['durum']}'),
                      subtitle: Text(
                        '${t['notMetni']}${'${t['itirazNedeni']}'.isNotEmpty ? '\nİtiraz: ${t['itirazNedeni']}' : ''}',
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Arşivlenmiş Bütçeler',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                for (final eb in eskiButceler)
                  Card(
                    margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: ListTile(
                      leading: const Icon(Icons.archive_outlined),
                      title: Text('Dönem ${eb['donemId']}'),
                      subtitle: Text('${eb['butce']}'),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ArsEmpty extends StatelessWidget {
  const _ArsEmpty(this.text);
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

List<Map<String, dynamic>> _aMaps(dynamic raw) => raw is List
    ? raw.whereType<Map<String, dynamic>>().toList(growable: false)
    : const [];
