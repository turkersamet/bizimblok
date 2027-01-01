import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_paths.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../auth_repository.dart';
import 'auth_card_scaffold.dart';

/// `/baslangic` — Henüz rolü/yapısı olmayan kullanıcılar için başlangıç ekranı.
class BaslangicPage extends ConsumerWidget {
  const BaslangicPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hesapTipi = ref.watch(kayitHesapTipiProvider);
    final c = context.appColors;

    return AuthCardScaffold(
      title: 'Hoş Geldiniz',
      subtitle: hesapTipi == 'profesyonel'
          ? 'Profesyonel yönetim firmanız için ilk yapıyı kurun veya davetle katılın.'
          : 'Devam etmek için bir yapı oluşturun veya davet koduyla katılın.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: AppRadius.controlBorder,
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Text(
              'Kurulum tamamlandığında yapınız, varsayılan cüzdanlarınız '
              '(teknik muhasebe + banka/nakit), dönem iskeletiniz ve otomatik '
              'periyodik işler ekstra ayar gerektirmeden hazır olur.',
              style: TextStyle(fontSize: 12.5, color: c.secondaryText),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: () => context.push(RoutePaths.yapiYeni),
            icon: const Icon(Icons.add_home_work_outlined),
            label: const Text('Yeni Yapı Oluştur (5 dk)'),
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: () => context.push(RoutePaths.davetSahiplen),
            icon: const Icon(Icons.qr_code_2_outlined),
            label: const Text('Davet Kodu ile Katıl'),
          ),
          if (kDebugMode) ...[
            const SizedBox(height: AppSpacing.md),
            const Divider(),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Geliştirme Önizleme (yalnızca debug mod)',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              alignment: WrapAlignment.center,
              children: [
                ActionChip(
                  label: const Text('Tasarım Sistemi'),
                  onPressed: () => context.push(RoutePaths.devTasarimSistemi),
                ),
                ActionChip(
                  label: const Text('Yapılarım'),
                  onPressed: () => context.push(RoutePaths.yapilar),
                ),
                ActionChip(
                  label: const Text('Yapı Özeti'),
                  onPressed: () => context.push('/yapi/demo'),
                ),
                ActionChip(
                  label: const Text('Kurulum Listesi'),
                  onPressed: () => context.push('/yapi/demo/kurulum'),
                ),
                ActionChip(
                  label: const Text('Kişiler'),
                  onPressed: () => context.push(RoutePaths.kisiler),
                ),
                ActionChip(
                  label: const Text('Yapı Ayarları'),
                  onPressed: () => context.push('/yapi/demo/ayarlar'),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                onPressed: () => context.push(RoutePaths.hesapKvkkSilme),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Hesabımı Sil (KVKK)'),
              ),
              TextButton.icon(
                onPressed: () async {
                  await ref.read(authRepositoryProvider).signOut();
                  if (context.mounted) context.go(RoutePaths.giris);
                },
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Çıkış Yap'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
