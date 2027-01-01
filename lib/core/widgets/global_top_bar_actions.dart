import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_repository.dart';
import '../routing/route_paths.dart';
import '../state/app_providers.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import '../theme/app_typography.dart';
import '../utils/formatters.dart';
import 'app_badges.dart';
import 'app_state_views.dart';

/// Top Bar global hızlı arama modalını (`Ctrl+K` / büyüteç) açar.
Future<void> showGlobalSearchDialog(
  BuildContext context, {
  String? activeYapiId,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _GlobalSearchDialog(activeYapiId: activeYapiId),
  );
}

class _GlobalSearchDialog extends ConsumerStatefulWidget {
  const _GlobalSearchDialog({this.activeYapiId});

  final String? activeYapiId;

  @override
  ConsumerState<_GlobalSearchDialog> createState() =>
      _GlobalSearchDialogState();
}

class _GlobalSearchDialogState extends ConsumerState<_GlobalSearchDialog> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _items = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(() {
        _items = const [];
        _error = null;
        _loading = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 280), () {
      _search(value.trim());
    });
  }

  Future<void> _search(String query) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final data = await api.callRpc(
        'globalArama',
        body: {
          'sorgu': query,
          if (widget.activeYapiId != null) 'yapiId': widget.activeYapiId,
        },
      );
      final raw = (data['items'] as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _items = raw.whereType<Map<String, dynamic>>().toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Arama yapılamadı: $e';
        _loading = false;
      });
    }
  }

  IconData _iconFor(String tur) => switch (tur) {
    'yapi' => Icons.apartment_outlined,
    'bolum' => Icons.door_front_door_outlined,
    'kisi' => Icons.person_outline,
    'tahakkuk' => Icons.receipt_long_outlined,
    'talep' => Icons.support_agent_outlined,
    'belge' => Icons.description_outlined,
    'plaka' => Icons.directions_car_outlined,
    _ => Icons.search,
  };

  String _labelFor(String tur) => switch (tur) {
    'yapi' => 'Yapı',
    'bolum' => 'Bölüm',
    'kisi' => 'Kişi',
    'tahakkuk' => 'Tahakkuk',
    'talep' => 'Talep',
    'belge' => 'Belge',
    'plaka' => 'Plaka',
    _ => 'Sonuç',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Dialog(
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: AppSpacing.cardPadding,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        autofocus: true,
                        onChanged: _onChanged,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText:
                              'Daire, kişi, tahakkuk, talep, belge, plaka...',
                          suffixIcon: _ctrl.text.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Temizle',
                                  icon: const Icon(Icons.close),
                                  onPressed: () {
                                    _ctrl.clear();
                                    _onChanged('');
                                  },
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    IconButton(
                      tooltip: 'Kapat',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Türkçe karakter duyarsız arama (örn: "sisli" → "Şişli", "34abc123" → "34 ABC 123"). Plaka sorguları denetim izine kaydedilir.',
                  style: AppTypography.meta(c.secondaryText),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (_loading)
                  const AppLoadingSkeleton(
                    itemCount: 2,
                    padding: EdgeInsets.zero,
                  )
                else if (_error != null)
                  AppErrorState(
                    message: _error,
                    onRetry: () => _search(_ctrl.text.trim()),
                  )
                else if (_ctrl.text.trim().length < 2)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.lg,
                    ),
                    child: Text(
                      'Aramaya başlamak için en az 2 karakter yazın.',
                      textAlign: TextAlign.center,
                      style: AppTypography.body(c.secondaryText),
                    ),
                  )
                else if (_items.isEmpty)
                  const AppEmptyState(
                    title: 'Eşleşen sonuç yok',
                    description: 'Farklı bir kelime veya numara deneyin.',
                    icon: Icons.search_off,
                  )
                else
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final item in _items)
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                          ),
                          leading: Icon(_iconFor('${item['tur'] ?? ''}')),
                          title: Text(
                            '${item['baslik'] ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${item['altBaslik'] ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: AppStatusChip(
                            label: _labelFor('${item['tur'] ?? ''}'),
                            tone: item['tur'] == 'plaka'
                                ? AppStatusTone.warning
                                : AppStatusTone.neutral,
                          ),
                          onTap: () {
                            final route = '${item['route'] ?? ''}';
                            Navigator.of(context).pop();
                            if (route.isNotEmpty) {
                              context.go(route);
                            }
                          },
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bildirim Merkezi alt sheet / dialog (kategori filtreli + okundu işaretleme).
Future<void> showNotificationCenterSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _NotificationCenterSheet(),
  );
}

class _NotificationCenterSheet extends ConsumerStatefulWidget {
  const _NotificationCenterSheet();

  @override
  ConsumerState<_NotificationCenterSheet> createState() =>
      _NotificationCenterSheetState();
}

class _NotificationCenterSheetState
    extends ConsumerState<_NotificationCenterSheet> {
  String _kategori = 'tumu';
  bool _loading = true;
  String? _error;
  int _okunmamis = 0;
  List<Map<String, dynamic>> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final data = await api.callRpc(
        'bildirimMerkeziListele',
        body: {'kategori': _kategori == 'tumu' ? null : _kategori, 'limit': 40},
      );
      if (!mounted) return;
      setState(() {
        _okunmamis = (data['okunmamisSayisi'] as num?)?.toInt() ?? 0;
        _items = ((data['items'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Bildirimler yüklenemedi: $e';
        _loading = false;
      });
    }
  }

  Future<void> _markRead({String? bildirimId}) async {
    try {
      final api = ref.read(apiClientProvider);
      await api.callRpc(
        'bildirimOkunduIsaretle',
        body: {'bildirimId': ?bildirimId},
        mutasyonMu: true,
      );
      ref.invalidate(kullaniciBaglamProvider);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Bildirim güncellenemedi: $e')));
    }
  }

  AppStatusTone _toneFor(String kat) => switch (kat) {
    'acil' => AppStatusTone.danger,
    'finans' => AppStatusTone.info,
    'talep' => AppStatusTone.warning,
    _ => AppStatusTone.neutral,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    const kategoriler = <(String, String)>[
      ('tumu', 'Tümü'),
      ('acil', 'Acil'),
      ('finans', 'Finans'),
      ('talep', 'Talep'),
      ('sistem', 'Sistem'),
    ];

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.md,
        right: AppSpacing.md,
        top: AppSpacing.md,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.md,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                Text(
                  _okunmamis > 0
                      ? 'Bildirim Merkezi ($_okunmamis yeni)'
                      : 'Bildirim Merkezi',
                  style: AppTypography.cardTitle(c.brandText),
                ),
                if (_okunmamis > 0)
                  TextButton.icon(
                    onPressed: () => _markRead(),
                    icon: const Icon(Icons.done_all, size: 18),
                    label: const Text('Tümünü Okundu Yap'),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              children: [
                for (final (key, label) in kategoriler)
                  ChoiceChip(
                    label: Text(label),
                    selected: _kategori == key,
                    onSelected: (_) {
                      setState(() => _kategori = key);
                      _load();
                    },
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (_loading)
              const AppLoadingSkeleton(itemCount: 3, padding: EdgeInsets.zero)
            else if (_error != null)
              AppErrorState(message: _error, onRetry: _load)
            else if (_items.isEmpty)
              const AppEmptyState(
                title: 'Bildirim bulunmuyor',
                description: 'Seçili kategoride yeni bildirim yok.',
                icon: Icons.notifications_none,
              )
            else
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final item in _items)
                    Card(
                      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: ListTile(
                        leading: Icon(
                          item['okunduMu'] == true
                              ? Icons.mark_email_read_outlined
                              : Icons.notifications_active_outlined,
                          color: item['okunduMu'] == true
                              ? c.secondaryText
                              : Theme.of(context).colorScheme.primary,
                        ),
                        title: Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xxs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${item['baslik'] ?? ''}',
                              style: AppTypography.body(
                                c.brandText,
                                weight: item['okunduMu'] == true
                                    ? FontWeight.w500
                                    : FontWeight.w700,
                              ),
                            ),
                            AppStatusChip(
                              label: '${item['kategori'] ?? 'sistem'}',
                              tone: _toneFor('${item['kategori'] ?? 'sistem'}'),
                            ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(height: 2),
                            Text('${item['icerik'] ?? ''}'),
                            if (item['zaman'] is String)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  formatTarihTR(
                                    DateTime.tryParse(
                                          item['zaman'] as String,
                                        ) ??
                                        DateTime.now(),
                                  ),
                                  style: AppTypography.meta(c.secondaryText),
                                ),
                              ),
                          ],
                        ),
                        onTap: item['okunduMu'] == true
                            ? null
                            : () => _markRead(bildirimId: '${item['id']}'),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Top Bar sağ aksiyonları: Arama, Bildirim Merkezi (rozetli) ve Tema/Profil menüsü.
class GlobalTopBarActions extends ConsumerWidget {
  const GlobalTopBarActions({super.key, this.activeYapiId});

  final String? activeYapiId;

  Future<void> _setTheme(WidgetRef ref, ThemeMode mode) async {
    ref.read(themeModeProvider.notifier).setThemeMode(mode);
    final temaStr = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'temaTercihiKaydet',
            body: {'tema': temaStr},
            mutasyonMu: true,
          );
    } catch (e) {
      debugPrint('temaTercihiKaydet başarısız (yerel korundu): $e');
      // Yerel tema değişimi uygulanmış kalır.
    }
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    // Önce yerel oturumu kapat ki arayüz ve GoRouter anında /giris'e geçsin.
    ref.read(authSessionProvider.notifier).signOut();
    try {
      await ref
          .read(authRepositoryProvider)
          .signOut()
          .timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('Çıkış hatası (yerel oturum kapatıldı): $e');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final baglamAsync = ref.watch(kullaniciBaglamProvider);
    final okunmamis = baglamAsync.value?.okunmamisBildirimSayisi ?? 0;
    final themeMode = ref.watch(themeModeProvider);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Hızlı Arama (Ctrl+K)',
          icon: const Icon(Icons.search),
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.all(6),
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          onPressed: () =>
              showGlobalSearchDialog(context, activeYapiId: activeYapiId),
        ),
        IconButton(
          tooltip: 'Bildirim Merkezi',
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.all(6),
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          onPressed: () => showNotificationCenterSheet(context),
          icon: okunmamis > 0
              ? Badge(
                  label: Text(okunmamis > 99 ? '99+' : '$okunmamis'),
                  child: const Icon(Icons.notifications_outlined),
                )
              : const Icon(Icons.notifications_outlined),
        ),
        PopupMenuButton<String>(
          tooltip: 'Tema & Profil',
          padding: const EdgeInsets.all(6),
          icon: const Icon(Icons.account_circle_outlined),
          onSelected: (value) {
            switch (value) {
              case 'theme_system':
                _setTheme(ref, ThemeMode.system);
              case 'theme_light':
                _setTheme(ref, ThemeMode.light);
              case 'theme_dark':
                _setTheme(ref, ThemeMode.dark);
              case 'profil':
                context.go('/hesap/profil');
              case 'guvenlik':
                context.go('/hesap/guvenlik');
              case 'kvkk':
                context.go('/hesap/kvkk');
              case 'yapilar':
                context.go(RoutePaths.yapilar);
            }
          },
          itemBuilder: (_) => [
            CheckedPopupMenuItem(
              value: 'theme_system',
              checked: themeMode == ThemeMode.system,
              child: const Text('Tema: Sistem'),
            ),
            CheckedPopupMenuItem(
              value: 'theme_light',
              checked: themeMode == ThemeMode.light,
              child: const Text('Tema: Açık'),
            ),
            CheckedPopupMenuItem(
              value: 'theme_dark',
              checked: themeMode == ThemeMode.dark,
              child: const Text('Tema: Koyu'),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem(
              value: 'profil',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.person_outline),
                title: Text('Profil & Tercihler'),
              ),
            ),
            const PopupMenuItem(
              value: 'guvenlik',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.security_outlined),
                title: Text('Güvenlik & Cihazlar'),
              ),
            ),
            const PopupMenuItem(
              value: 'kvkk',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.privacy_tip_outlined),
                title: Text('KVKK & Gizlilik'),
              ),
            ),
          ],
        ),
        IconButton(
          tooltip: 'Çıkış Yap',
          icon: const Icon(Icons.logout),
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.all(6),
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          onPressed: () => _signOut(context, ref),
        ),
      ],
    );
  }
}

/// Top Bar yapı / panel bağlam değiştirici menüsü.
class ContextSwitcherButton extends ConsumerWidget {
  const ContextSwitcherButton({super.key, this.activeYapiId});

  final String? activeYapiId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final baglam = ref.watch(kullaniciBaglamProvider).value;
    if (baglam == null) {
      return const SizedBox.shrink();
    }

    final panels = baglam.availablePanels;
    final showYapiList = baglam.hasAnyYonetici && baglam.yapilar.isNotEmpty;

    // Tek rollü Avukat / Tedarikçi için yapı/panel seçici tamamen gizlenir.
    if (!showYapiList && panels.length <= 1) {
      return const SizedBox.shrink();
    }

    final active = baglam.yapiBul(activeYapiId);
    final label = showYapiList ? (active?.ad ?? 'Yapı Seç') : 'Panel Değiştir';

    return PopupMenuButton<String>(
      tooltip: showYapiList ? 'Yapı / Panel Değiştir' : 'Panel Değiştir',
      onSelected: (value) {
        if (value == '__all__') {
          context.go(RoutePaths.yapilar);
        } else if (value.startsWith('panel:')) {
          context.go(value.substring('panel:'.length));
        } else {
          context.go('/yapi/$value');
        }
      },
      itemBuilder: (_) => [
        if (panels.length > 1) ...[
          for (final p in panels)
            PopupMenuItem(
              value: 'panel:${p.route}',
              child: Row(
                children: [
                  const Icon(Icons.switch_account_outlined, size: 18),
                  const SizedBox(width: 8),
                  Flexible(child: Text(p.label)),
                ],
              ),
            ),
          if (showYapiList) const PopupMenuDivider(),
        ],
        if (showYapiList) ...[
          const PopupMenuItem(value: '__all__', child: Text('Tüm Yapılarım')),
          const PopupMenuDivider(),
          for (final y in baglam.yapilar)
            PopupMenuItem(
              value: y.yapiId,
              child: Row(
                children: [
                  Icon(
                    y.hariciYonetimMi
                        ? Icons.shield_outlined
                        : (y.tur == 'site'
                              ? Icons.location_city_outlined
                              : Icons.apartment_outlined),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      y.ad,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 220, minHeight: 40),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body(
                  context.appColors.brandText,
                  weight: FontWeight.w700,
                ),
              ),
            ),
            const Icon(Icons.arrow_drop_down, size: 20),
          ],
        ),
      ),
    );
  }
}
