import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';

/// Auth ve Onboarding ekranları için ortak, mobile-first, taşmasız kart kabuğu.
/// Sağ üstte/satır sonunda sistem-açık-koyu tema değiştirici barındırır.
class AuthCardScaffold extends ConsumerWidget {
  const AuthCardScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.showBack = false,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final bool showBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.appColors;
    final width = MediaQuery.sizeOf(context).width;
    final pad = AppSpacing.screenPadding(width);
    final themeMode = ref.watch(themeModeProvider);

    final (themeIcon, themeLabel) = switch (themeMode) {
      ThemeMode.light => (Icons.light_mode_outlined, 'Açık tema'),
      ThemeMode.dark => (Icons.dark_mode_outlined, 'Koyu tema'),
      ThemeMode.system => (Icons.brightness_auto_outlined, 'Sistem teması'),
    };

    return Scaffold(
      appBar: showBack
          ? AppBar(
              title: Text(title),
              actions: [
                IconButton(
                  tooltip: 'Tema: $themeLabel (değiştirmek için dokunun)',
                  onPressed: () => ref.read(themeModeProvider.notifier).cycle(),
                  icon: Icon(themeIcon),
                ),
              ],
            )
          : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(pad),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(
                    width < 420 ? AppSpacing.lg : AppSpacing.xl,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.primary.withValues(alpha: 0.12),
                              borderRadius: AppRadius.controlBorder,
                            ),
                            child: Icon(
                              Icons.apartment_rounded,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Bizim Blok',
                              style: AppTypography.cardTitle(c.brandText),
                            ),
                          ),
                          if (!showBack)
                            IconButton(
                              tooltip:
                                  'Tema: $themeLabel (değiştirmek için dokunun)',
                              onPressed: () =>
                                  ref.read(themeModeProvider.notifier).cycle(),
                              icon: Icon(themeIcon, color: c.secondaryText),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        title,
                        style: AppTypography.screenTitle(c.brandText),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        subtitle,
                        style: AppTypography.body(c.secondaryText),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      child,
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            size: 14,
                            color: c.secondaryText,
                          ),
                          const SizedBox(width: AppSpacing.xxs),
                          Flexible(
                            child: Text(
                              'Yalnızca resmi Bizim Blok bağlantıları üzerinden giriş yapın.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: c.secondaryText,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
