import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_tokens.dart';
import '../auth_repository.dart';
import 'auth_card_scaffold.dart';

/// `/baslangic` — Henüz rolü/yapısı olmayan kullanıcılar için başlangıç ekranı.
class BaslangicPage extends ConsumerWidget {
  const BaslangicPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AuthCardScaffold(
      title: 'Hoş Geldiniz',
      subtitle:
          'Devam etmek için bir yapı oluşturun veya davet koduyla katılın.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
          TextButton.icon(
            onPressed: () async {
              await ref.read(authRepositoryProvider).signOut();
              if (context.mounted) context.go(RoutePaths.giris);
            },
            icon: const Icon(Icons.logout),
            label: const Text('Çıkış Yap'),
          ),
        ],
      ),
    );
  }
}
