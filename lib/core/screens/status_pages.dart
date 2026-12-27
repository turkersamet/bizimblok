import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../routing/route_paths.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import '../theme/app_typography.dart';
import '../utils/formatters.dart';
import '../widgets/app_badges.dart';
import '../widgets/app_shell.dart';
import '../widgets/app_state_views.dart';

/// Kapatılamayan zorunlu güncelleme ekranı (`/guncelleme-gerekli`).
class ForceUpdatePage extends StatelessWidget {
  const ForceUpdatePage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.system_update, size: 56, color: c.brandText),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Güncelleme Gerekli',
                    textAlign: TextAlign.center,
                    style: AppTypography.screenTitle(c.brandText),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Devam etmek için uygulamayı güncelleyin.',
                    textAlign: TextAlign.center,
                    style: AppTypography.body(c.secondaryText),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    onPressed: () {},
                    child: const Text('Mağazaya Git'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sistem bakım modu ekranı (`/bakim`).
class MaintenancePage extends StatelessWidget {
  const MaintenancePage({super.key, this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.build_circle_outlined, size: 56, color: c.warning),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Planlı Bakım Çalışması',
                    textAlign: TextAlign.center,
                    style: AppTypography.screenTitle(c.brandText),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Sistem planlı bakım çalışması nedeniyle geçici olarak kapalıdır.',
                    textAlign: TextAlign.center,
                    style: AppTypography.body(c.secondaryText),
                  ),
                  if (onRetry != null) ...[
                    const SizedBox(height: AppSpacing.lg),
                    OutlinedButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Yeniden Dene'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Yetkisiz erişim (`/hata/403`) ve bulunamadı (`/hata/404`) ekranları.
class SimpleErrorRoutePage extends StatelessWidget {
  const SimpleErrorRoutePage({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.lock_outline,
  });

  final String title;
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: AppEmptyState(
          title: title,
          description: message,
          icon: icon,
          actionLabel: 'Ana Sayfaya Dön',
          onAction: () => context.go(RoutePaths.giris),
        ),
      ),
    );
  }
}

/// Faz flag kapalı olduğunda deep-link üzerinde gösterilen bilgi kartı.
class ModuleInactivePage extends StatelessWidget {
  const ModuleInactivePage({super.key, required this.moduleName});

  final String moduleName;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(moduleName)),
      body: const SafeArea(
        child: AppEmptyState(
          title: 'Bu modül henüz aktif değil.',
          description:
              'Bu özellik yol haritasındaki sonraki faz ile kademeli olarak açılacaktır.',
          icon: Icons.hourglass_top_rounded,
        ),
      ),
    );
  }
}

/// Aşama 0 iskelet doğrulama ekranı: Design System, responsive kabuk ve
/// zorunlu ekran durumlarını (`loading` / `empty` / `error` / `partialSuccess`)
/// gerçek zamanlı test etmek için kullanılır.
class FoundationShellPage extends StatefulWidget {
  const FoundationShellPage({super.key});

  @override
  State<FoundationShellPage> createState() => _FoundationShellPageState();
}

class _FoundationShellPageState extends State<FoundationShellPage> {
  int _selectedIndex = 0;

  static const List<AppNavItem> _navItems = <AppNavItem>[
    AppNavItem(
      label: 'Özet',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard,
      route: RoutePaths.giris,
    ),
    AppNavItem(
      label: 'Durumlar',
      icon: Icons.layers_outlined,
      selectedIcon: Icons.layers,
      route: RoutePaths.devTasarimSistemi,
    ),
    AppNavItem(
      label: 'Ayarlar',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings,
      route: RoutePaths.yapiAyarlar,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return AppShell(
      title: 'Bizim Blok',
      items: _navItems,
      selectedIndex: _selectedIndex,
      onSelect: (i) => setState(() => _selectedIndex = i),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(pad),
        child: switch (_selectedIndex) {
          0 => _OverviewTab(c: c),
          1 => _StatesShowcaseTab(),
          _ => const AppEmptyState(
            title: 'Ayarlar Faz 1.2–1.3 ile Eklenecek',
            description: 'Aşama 0 iskeleti ve Design System başarıyla kuruldu.',
            icon: Icons.tune,
          ),
        },
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.c});

  final AppSemanticColors c;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: AppSpacing.cardPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Aşama 0 İskelet & Design System',
                  style: AppTypography.cardTitle(c.brandText),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Kasadaki Gerçek Para Örneği (tabular-nums)',
                  style: AppTypography.meta(c.secondaryText),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  formatKurusTL(125050),
                  style: AppTypography.kpi(c.brandText),
                ),
                const SizedBox(height: AppSpacing.sm),
                const Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xxs,
                  children: [
                    AppStatusChip(label: 'Ödendi', tone: AppStatusTone.success),
                    AppStatusChip(
                      label: 'Yaklaşan',
                      tone: AppStatusTone.warning,
                    ),
                    AppStatusChip(
                      label: 'Geçici Bütçe',
                      tone: AppStatusTone.caution,
                    ),
                    AppStatusChip(
                      label: 'Gecikmiş',
                      tone: AppStatusTone.danger,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            FilledButton(onPressed: () {}, child: const Text('Ana Aksiyon')),
            OutlinedButton(
              onPressed: () {},
              child: const Text('İkincil Aksiyon'),
            ),
            TextButton(
              onPressed: () {},
              style: TextButton.styleFrom(foregroundColor: c.dangerText),
              child: const Text('İptal / Ters Kayıt'),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatesShowcaseTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppPartialSuccessBanner(
          successCount: 11,
          failureCount: 1,
          details: 'Satır 7: geçersiz TCKN doğrulaması.',
        ),
        const SizedBox(height: AppSpacing.md),
        const AppLoadingSkeleton(itemCount: 2, padding: EdgeInsets.zero),
        const SizedBox(height: AppSpacing.md),
        AppErrorState(errorCode: 'DONEM_KAPATILMADI', onRetry: () {}),
      ],
    );
  }
}
