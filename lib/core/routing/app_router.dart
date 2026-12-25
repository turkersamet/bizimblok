import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../screens/status_pages.dart';
import '../state/app_providers.dart';
import 'route_paths.dart';

/// `go_router` temel rota ve guard yapılandırması (`docs/06-ui-screens-ux.md` §2).
final goRouterProvider = Provider<GoRouter>((ref) {
  final updateRequired = ref.watch(updateRequiredProvider);
  final maintenanceMode = ref.watch(maintenanceModeProvider);
  final session = ref.watch(authSessionProvider);
  final flags = ref.watch(featureFlagsProvider);

  return GoRouter(
    initialLocation: RoutePaths.giris,
    debugLogDiagnostics: false,
    redirect: (context, state) {
      final location = state.matchedLocation;

      // 1. Zorunlu güncelleme her zaman en yüksek önceliklidir (kapatılamaz).
      if (updateRequired) {
        return location == RoutePaths.guncellemeGerekli
            ? null
            : RoutePaths.guncellemeGerekli;
      }

      // 2. Bakım modu (sistemYoneticisi bypass edebilir).
      if (maintenanceMode && !session.isSistemYoneticisi) {
        return location == RoutePaths.bakim ? null : RoutePaths.bakim;
      }

      // 3. Açık rotalara her zaman izin verilir.
      if (RoutePaths.isPublicPath(location)) {
        return null;
      }

      // 4. Oturum yoksa hedef rotayı sakla ve `/giris`e yönlendir.
      if (!session.isAuthenticated) {
        ref.read(authSessionProvider.notifier).saveRedirect(location);
        return RoutePaths.giris;
      }

      return null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: RoutePaths.giris,
        builder: (context, state) => const FoundationShellPage(),
      ),
      GoRoute(
        path: RoutePaths.devTasarimSistemi,
        builder: (context, state) => const FoundationShellPage(),
      ),
      GoRoute(
        path: RoutePaths.guncellemeGerekli,
        builder: (context, state) => const ForceUpdatePage(),
      ),
      GoRoute(
        path: RoutePaths.bakim,
        builder: (context, state) => MaintenancePage(
          onRetry: () {
            ref.read(maintenanceModeProvider.notifier).setMaintenance(false);
            context.go(RoutePaths.giris);
          },
        ),
      ),
      GoRoute(
        path: RoutePaths.hata403,
        builder: (context, state) => const SimpleErrorRoutePage(
          title: '403 — Erişim Yok',
          message: 'Bu içeriği görüntüleme yetkiniz yok.',
          icon: Icons.lock_outline,
        ),
      ),
      GoRoute(
        path: RoutePaths.hata404,
        builder: (context, state) => const SimpleErrorRoutePage(
          title: '404 — Kayıt Bulunamadı',
          message: 'Aradığınız sayfa veya kayıt bulunamadı.',
          icon: Icons.search_off_rounded,
        ),
      ),
      // Faz flag guard örnekleri (deep-link güvenliği)
      GoRoute(
        path: RoutePaths.yapiSayacOkuma,
        builder: (context, state) => flags.sayacAktif
            ? const FoundationShellPage()
            : const ModuleInactivePage(moduleName: 'Sayaç Okuma'),
      ),
      GoRoute(
        path: RoutePaths.yapiGenelKurul,
        builder: (context, state) => flags.genelKurulAktif
            ? const FoundationShellPage()
            : const ModuleInactivePage(moduleName: 'Genel Kurul'),
      ),
      GoRoute(
        path: RoutePaths.yapiAnketler,
        builder: (context, state) => flags.anketAktif
            ? const FoundationShellPage()
            : const ModuleInactivePage(moduleName: 'Anketler'),
      ),
      GoRoute(
        path: RoutePaths.yapiGuvenlik,
        builder: (context, state) => flags.guvenlikAktif
            ? const FoundationShellPage()
            : const ModuleInactivePage(moduleName: 'Güvenlik'),
      ),
      GoRoute(
        path: RoutePaths.yapiRezervasyon,
        builder: (context, state) => flags.rezervasyonAktif
            ? const FoundationShellPage()
            : const ModuleInactivePage(moduleName: 'Rezervasyon'),
      ),
    ],
    errorBuilder: (context, state) => const SimpleErrorRoutePage(
      title: '404 — Kayıt Bulunamadı',
      message: 'Aradığınız sayfa veya kayıt bulunamadı.',
      icon: Icons.search_off_rounded,
    ),
  );
});
