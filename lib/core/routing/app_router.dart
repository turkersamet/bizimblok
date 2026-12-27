import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/screens/baslangic_page.dart';
import '../../features/auth/screens/davet_sahiplen_page.dart';
import '../../features/auth/screens/giris_page.dart';
import '../../features/auth/screens/kayit_page.dart';
import '../../features/auth/screens/sifre_sifirla_page.dart';
import '../../features/finans/screens/avans_transfer_page.dart';
import '../../features/finans/screens/banka_eslestirme_page.dart';
import '../../features/finans/screens/finans_detay_sayfalari.dart';
import '../../features/finans/screens/finans_ozet_page.dart';
import '../../features/finans/screens/periyodik_sablonlar_page.dart';
import '../../features/hesap/screens/hesap_ek_sayfalar.dart';
import '../../features/hesap/screens/kvkk_page.dart';
import '../../features/hesap/screens/profil_page.dart';
import '../../features/kisiler/screens/kisi_detay_page.dart';
import '../../features/kisiler/screens/kisiler_page.dart';
import '../../features/odeme/screens/odeme_bildirimleri_page.dart';
import '../../features/odeme/screens/sakin_bakiye_page.dart';
import '../../features/operasyon/screens/davalar_page.dart';
import '../../features/operasyon/screens/devir_teslim_page.dart';
import '../../features/operasyon/screens/faz4_ek_sayfalar.dart';
import '../../features/operasyon/screens/faz4_moduller_page.dart';
import '../../features/operasyon/screens/operasyon_page.dart';
import '../../features/operasyon/screens/ozet_rapor_page.dart';
import '../../features/operasyon/screens/raporlar_page.dart';
import '../../features/operasyon/screens/yasal_metin_page.dart';
import '../../features/sistem/screens/bildirim_kuyrugu_page.dart';
import '../../features/sistem/screens/organizasyon_panel_page.dart';
import '../../features/sistem/screens/sistem_izleme_page.dart';
import '../../features/yapi/screens/bolum_detay_page.dart';
import '../../features/yapi/screens/hizli_kurulum_page.dart';
import '../../features/yapi/screens/onboarding_import_page.dart';
import '../../features/yapi/screens/sanal_pos_ayar_page.dart';
import '../../features/yapi/screens/yapi_ayarlar_page.dart';
import '../../features/yapi/screens/yapi_davetler_page.dart';
import '../../features/yapi/screens/yapi_detay_page.dart';
import '../../features/yapi/screens/yapi_kurulum_checklist_page.dart';
import '../../features/yapi/screens/yapilar_page.dart';
import '../screens/status_pages.dart';
import '../state/app_providers.dart';
import '../widgets/app_shell.dart';
import 'route_paths.dart';

/// `GoRouter`'ı yeniden oluşturmadan (initialLocation sıfırlamadan)
/// yalnızca `redirect` kontrolünü yeniden tetikleyen `ChangeNotifier`.
class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen<bool>(updateRequiredProvider, (_, _) => notifyListeners());
    ref.listen<bool>(maintenanceModeProvider, (_, _) => notifyListeners());
    ref.listen<AuthSessionState>(
      authSessionProvider,
      (_, _) => notifyListeners(),
    );
  }
}

/// Uygulama içi tüm ana ekranları saran kalıcı sol navigasyon çubuğu.
class _WorkspaceShell extends StatelessWidget {
  const _WorkspaceShell({required this.location, required this.child});

  final String location;
  final Widget child;

  String? _extractYapiId() {
    final segments = Uri.parse(location).pathSegments;
    if (segments.length >= 2 && segments[0] == 'yapi') {
      return segments[1];
    }
    return Uri.parse(location).queryParameters['yapiId'];
  }

  @override
  Widget build(BuildContext context) {
    final activeYapiId = _extractYapiId();

    final items = <AppNavItem>[
      const AppNavItem(
        label: 'Yapılarım',
        icon: Icons.apartment_outlined,
        selectedIcon: Icons.apartment,
        route: RoutePaths.yapilar,
      ),
      if (activeYapiId != null)
        AppNavItem(
          label: 'Finans & Kasa',
          icon: Icons.account_balance_wallet_outlined,
          selectedIcon: Icons.account_balance_wallet,
          route: '/yapi/$activeYapiId/finans',
        ),
      if (activeYapiId != null)
        AppNavItem(
          label: 'Periyodik',
          icon: Icons.autorenew_outlined,
          selectedIcon: Icons.autorenew,
          route: '/yapi/$activeYapiId/periyodik-sablonlar',
        ),
      if (activeYapiId != null)
        AppNavItem(
          label: 'Transfer',
          icon: Icons.swap_horiz_outlined,
          selectedIcon: Icons.swap_horiz,
          route: '/yapi/$activeYapiId/avans-havuzu',
        ),
      if (activeYapiId != null)
        AppNavItem(
          label: 'Banka',
          icon: Icons.account_balance_outlined,
          selectedIcon: Icons.account_balance,
          route: '/yapi/$activeYapiId/banka-eslestirme',
        ),
      AppNavItem(
        label: 'Kişiler',
        icon: Icons.people_outline,
        selectedIcon: Icons.people,
        route: activeYapiId != null
            ? '/kisiler?yapiId=$activeYapiId'
            : RoutePaths.kisiler,
      ),
      if (activeYapiId != null)
        AppNavItem(
          label: 'Ödemeler',
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long,
          route: '/yapi/$activeYapiId/odeme-bildirimleri',
        ),
      if (activeYapiId != null)
        AppNavItem(
          label: 'Operasyon',
          icon: Icons.assignment_outlined,
          selectedIcon: Icons.assignment,
          route: '/yapi/$activeYapiId/operasyon',
        ),
      if (activeYapiId != null)
        AppNavItem(
          label: 'Davalar',
          icon: Icons.gavel_outlined,
          selectedIcon: Icons.gavel,
          route: '/yapi/$activeYapiId/davalar',
        ),
      if (activeYapiId != null)
        AppNavItem(
          label: 'Raporlar',
          icon: Icons.description_outlined,
          selectedIcon: Icons.description,
          route: '/yapi/$activeYapiId/raporlar',
        ),
      if (activeYapiId != null)
        AppNavItem(
          label: 'Davetler',
          icon: Icons.person_add_outlined,
          selectedIcon: Icons.person_add,
          route: '/yapi/$activeYapiId/davetler',
        ),
      if (activeYapiId != null)
        AppNavItem(
          label: 'Ayarlar',
          icon: Icons.settings_outlined,
          selectedIcon: Icons.settings,
          route: '/yapi/$activeYapiId/ayarlar',
        ),
      const AppNavItem(
        label: 'Profil',
        icon: Icons.person_outline,
        selectedIcon: Icons.person,
        route: '/hesap/profil',
      ),
    ];

    var selectedIndex = 0;
    for (var i = 0; i < items.length; i++) {
      final routePath = Uri.parse(items[i].route).path;
      if (location == routePath ||
          (routePath != RoutePaths.yapilar && location.startsWith(routePath))) {
        selectedIndex = i;
        break;
      }
    }

    return AppShell(
      items: items,
      selectedIndex: selectedIndex,
      onSelect: (index) {
        if (index >= 0 && index < items.length) {
          context.go(items[index].route);
        }
      },
      body: child,
    );
  }
}

/// `go_router` temel rota ve guard yapılandırması (`docs/06-ui-screens-ux.md` §2).
final goRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: RoutePaths.giris,
    refreshListenable: refreshNotifier,
    debugLogDiagnostics: false,
    redirect: (context, state) {
      final location = state.matchedLocation;
      final updateRequired = ref.read(updateRequiredProvider);
      final maintenanceMode = ref.read(maintenanceModeProvider);
      final session = ref.read(authSessionProvider);

      if (updateRequired) {
        return location == RoutePaths.guncellemeGerekli
            ? null
            : RoutePaths.guncellemeGerekli;
      }

      if (maintenanceMode && !session.isSistemYoneticisi) {
        return location == RoutePaths.bakim ? null : RoutePaths.bakim;
      }

      if (session.isAuthenticated &&
          (location == RoutePaths.giris || location == RoutePaths.kayit)) {
        final target = session.redirectAfterLogin;
        return (target != null && target.isNotEmpty)
            ? target
            : RoutePaths.yapilar;
      }

      if (RoutePaths.isPublicPath(location)) {
        return null;
      }

      if (!session.isAuthenticated) {
        ref.read(authSessionProvider.notifier).saveRedirect(location);
        return RoutePaths.giris;
      }

      return null;
    },
    routes: <RouteBase>[
      // Tam ekran (navigasyon çubuğu olmayan) auth, kurulum & sistem ekranları
      GoRoute(
        path: RoutePaths.giris,
        builder: (context, state) => const GirisPage(),
      ),
      GoRoute(
        path: RoutePaths.kayit,
        builder: (context, state) => const KayitPage(),
      ),
      GoRoute(
        path: RoutePaths.sifreSifirla,
        builder: (context, state) => const SifreSifirlaPage(),
      ),
      GoRoute(
        path: RoutePaths.baslangic,
        builder: (context, state) => const BaslangicPage(),
      ),
      GoRoute(
        path: RoutePaths.davetSahiplen,
        builder: (context, state) => const DavetSahiplenPage(),
      ),
      GoRoute(
        path: RoutePaths.yapiYeni,
        builder: (context, state) => const HizliKurulumPage(),
      ),
      GoRoute(
        path: RoutePaths.yapiKurulum,
        builder: (context, state) => YapiKurulumChecklistPage(
          yapiId: state.pathParameters['yapiId'] ?? '',
        ),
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
      GoRoute(
        path: '/destek',
        builder: (context, state) => const SimpleErrorRoutePage(
          title: 'Destek',
          message:
              'Destek talepleri için destek@bizimblok.app adresinden ulaşabilirsiniz.',
          icon: Icons.support_agent_outlined,
        ),
      ),
      GoRoute(
        path: '/yasal/:sayfa',
        builder: (context, state) =>
            YasalMetinPage(sayfa: state.pathParameters['sayfa']),
      ),

      // Kalıcı sol navigasyon çubuğuna sahip uygulama ekranları
      ShellRoute(
        builder: (context, state, child) =>
            _WorkspaceShell(location: state.uri.toString(), child: child),
        routes: <RouteBase>[
          GoRoute(
            path: RoutePaths.yapilar,
            builder: (context, state) => const YapilarPage(),
          ),
          GoRoute(
            path: RoutePaths.yapiDetay,
            builder: (context, state) => YapiDetayPage(
              yapiId: state.pathParameters['yapiId'] ?? '',
              yapiAdi: state.uri.queryParameters['ad'],
            ),
          ),
          GoRoute(
            path: RoutePaths.bolumDetay,
            builder: (context, state) => BolumDetayPage(
              yapiId: state.pathParameters['yapiId'] ?? '',
              bolumId: state.pathParameters['bolumId'] ?? '',
              baslik: state.uri.queryParameters['ad'],
            ),
          ),
          GoRoute(
            path: RoutePaths.yapiDavetler,
            builder: (context, state) =>
                YapiDavetlerPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: RoutePaths.yapiAyarlar,
            builder: (context, state) =>
                YapiAyarlarPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: '/yapi/:yapiId/ayarlar/sanal-pos',
            builder: (context, state) =>
                SanalPosAyarPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: '/onboarding-import',
            builder: (context, state) => OnboardingImportPage(
              yapiId: state.uri.queryParameters['yapiId'] ?? '',
            ),
          ),
          GoRoute(
            path: RoutePaths.yapiFinans,
            builder: (context, state) =>
                FinansOzetPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: '/yapi/:yapiId/periyodik-sablonlar',
            builder: (context, state) => PeriyodikSablonlarPage(
              yapiId: state.pathParameters['yapiId'] ?? '',
            ),
          ),
          GoRoute(
            path: '/yapi/:yapiId/avans-havuzu',
            builder: (context, state) =>
                AvansTransferPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: '/yapi/:yapiId/banka-eslestirme',
            builder: (context, state) => BankaEslestirmePage(
              yapiId: state.pathParameters['yapiId'] ?? '',
            ),
          ),
          GoRoute(
            path: '/sistem/mutabakat-uyarilari',
            builder: (context, state) => const SistemIzlemePage(initialTab: 0),
          ),
          GoRoute(
            path: '/sistem/cron-log',
            builder: (context, state) => const SistemIzlemePage(initialTab: 1),
          ),
          GoRoute(
            path: '/sistem/bildirim-kuyrugu',
            builder: (context, state) => const BildirimKuyruguPage(),
          ),
          GoRoute(
            path: '/sistem/dlq',
            builder: (context, state) => const BildirimKuyruguPage(),
          ),
          GoRoute(
            path: '/sistem/organizasyonlar',
            builder: (context, state) => const OrganizasyonPanelPage(),
          ),
          GoRoute(
            path: '/org/:orgId/panel',
            builder: (context, state) =>
                OrganizasyonPanelPage(orgId: state.pathParameters['orgId']),
          ),
          GoRoute(
            path: RoutePaths.yapiOdemeBildirimleri,
            builder: (context, state) => OdemeBildirimleriPage(
              yapiId: state.pathParameters['yapiId'] ?? '',
            ),
          ),
          GoRoute(
            path: '/yapi/:yapiId/operasyon',
            builder: (context, state) =>
                OperasyonPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: '/yapi/:yapiId/davalar',
            builder: (context, state) =>
                DavalarPage(yapiId: state.pathParameters['yapiId']),
          ),
          GoRoute(
            path: '/avukat',
            builder: (context, state) => const DavalarPage(),
          ),
          GoRoute(
            path: '/yapi/:yapiId/denetim-kayitlari',
            builder: (context, state) =>
                OperasyonPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: '/yapi/:yapiId/raporlar',
            builder: (context, state) =>
                RaporlarPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: '/yapi/:yapiId/devir-teslim',
            builder: (context, state) =>
                DevirTeslimPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: '/yapi/:yapiId/ozet-rapor',
            builder: (context, state) =>
                OzetRaporPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: '/tedarikci',
            builder: (context, state) => const TedarikciPortalPage(),
          ),
          GoRoute(
            path: '/hesap/profil',
            builder: (context, state) => const ProfilPage(),
          ),
          GoRoute(
            path: '/hesap/kvkk',
            builder: (context, state) => const KvkkPage(),
          ),
          GoRoute(
            path: '/hesap/ibanlar',
            builder: (context, state) => const HesapIbanlarPage(),
          ),
          GoRoute(
            path: '/hesap/guvenlik',
            builder: (context, state) => const HesapGuvenlikPage(),
          ),
          GoRoute(
            path: '/bildirimler',
            builder: (context, state) => const BildirimlerPage(),
          ),
          GoRoute(
            path: '/yapi/:yapiId/bildirimler',
            builder: (context, state) =>
                BildirimlerPage(yapiId: state.pathParameters['yapiId']),
          ),
          GoRoute(
            path: '/sakin/talepler',
            builder: (context, state) => OperasyonPage(
              yapiId: state.uri.queryParameters['yapiId'] ?? '',
              initialTab: 0,
            ),
          ),
          GoRoute(
            path: '/sakin/duyurular',
            builder: (context, state) => OperasyonPage(
              yapiId: state.uri.queryParameters['yapiId'] ?? '',
              initialTab: 1,
            ),
          ),
          GoRoute(
            path: '/sakin/kararlar',
            builder: (context, state) => OperasyonPage(
              yapiId: state.uri.queryParameters['yapiId'] ?? '',
              initialTab: 2,
            ),
          ),
          GoRoute(
            path: '/sakin/belgeler',
            builder: (context, state) => OperasyonPage(
              yapiId: state.uri.queryParameters['yapiId'] ?? '',
              initialTab: 3,
            ),
          ),
          GoRoute(
            path: RoutePaths.sakinBakiye,
            builder: (context, state) => const SakinBakiyePage(),
          ),
          GoRoute(
            path: RoutePaths.kisiler,
            builder: (context, state) =>
                KisilerPage(yapiId: state.uri.queryParameters['yapiId']),
          ),
          GoRoute(
            path: RoutePaths.kisiDetay,
            builder: (context, state) => KisiDetayPage(
              kisiId: state.pathParameters['kisiId'] ?? '',
              yapiId: state.uri.queryParameters['yapiId'],
            ),
          ),
          GoRoute(
            path: RoutePaths.devTasarimSistemi,
            builder: (context, state) => const FoundationShellPage(),
          ),
          GoRoute(
            path: RoutePaths.yapiSayacOkuma,
            builder: (context, state) =>
                SayacOkumaPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: RoutePaths.yapiGenelKurul,
            builder: (context, state) =>
                GenelKurulPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: RoutePaths.yapiAnketler,
            builder: (context, state) =>
                AnketlerPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: RoutePaths.yapiGuvenlik,
            builder: (context, state) =>
                GuvenlikPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: RoutePaths.yapiRezervasyon,
            builder: (context, state) =>
                RezervasyonPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          // Kanonik alt-rota alias'ları (404 önleme — ilgili birleşik ekranlara yönlendirir)
          GoRoute(
            path: RoutePaths.yapiKvkk,
            builder: (context, state) => const KvkkPage(),
          ),
          GoRoute(
            path: RoutePaths.hesapKvkkSilme,
            builder: (context, state) => const KvkkPage(),
          ),
          GoRoute(
            path: RoutePaths.hesapKvkkDisaAktar,
            builder: (context, state) => const KvkkPage(),
          ),
          GoRoute(
            path: RoutePaths.yapiTahakkukDetay,
            builder: (context, state) => TahakkukDetayPage(
              yapiId: state.pathParameters['yapiId'] ?? '',
              tahakkukId: state.pathParameters['tahakkukId'] ?? '',
            ),
          ),
          GoRoute(
            path: RoutePaths.yapiTahsilatlar,
            builder: (context, state) => TahsilatlarListePage(
              yapiId: state.pathParameters['yapiId'] ?? '',
            ),
          ),
          GoRoute(
            path: RoutePaths.yapiTahsilatDetay,
            builder: (context, state) => TahsilatlarListePage(
              yapiId: state.pathParameters['yapiId'] ?? '',
              tahsilatId: state.pathParameters['tahsilatId'],
            ),
          ),
          GoRoute(
            path: RoutePaths.yapiButce,
            builder: (context, state) =>
                ButceYonetimPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: RoutePaths.yapiGecikmisGelirler,
            builder: (context, state) => FiltreliTahakkukListPage(
              yapiId: state.pathParameters['yapiId'] ?? '',
              baslik: 'Gecikmiş Gelirler',
              filtreTipi: 'gecikmisGelir',
            ),
          ),
          GoRoute(
            path: RoutePaths.yapiGecikmisGiderler,
            builder: (context, state) => FiltreliTahakkukListPage(
              yapiId: state.pathParameters['yapiId'] ?? '',
              baslik: 'Gecikmiş Giderler',
              filtreTipi: 'gecikmisGider',
            ),
          ),
          GoRoute(
            path: RoutePaths.yapiBeklenen,
            builder: (context, state) => FiltreliTahakkukListPage(
              yapiId: state.pathParameters['yapiId'] ?? '',
              baslik: 'Beklenen Tahsilatlar',
              filtreTipi: 'beklenen',
            ),
          ),
          GoRoute(
            path: RoutePaths.yapiIcTahakkuklar,
            builder: (context, state) => FiltreliTahakkukListPage(
              yapiId: state.pathParameters['yapiId'] ?? '',
              baslik: 'İç Tahakkuklar (Site ↔ Blok)',
              filtreTipi: 'icTahakkuk',
            ),
          ),
          GoRoute(
            path: RoutePaths.yapiCuzdanlar,
            builder: (context, state) => CuzdanlarListePage(
              yapiId: state.pathParameters['yapiId'] ?? '',
            ),
          ),
          GoRoute(
            path: RoutePaths.yapiCuzdanDetay,
            builder: (context, state) => CuzdanDetayPage(
              yapiId: state.pathParameters['yapiId'] ?? '',
              cuzdanId: state.pathParameters['cuzdanId'] ?? '',
            ),
          ),
          GoRoute(
            path: RoutePaths.yapiIsletmeProjeleri,
            builder: (context, state) =>
                ButceYonetimPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: RoutePaths.yapiRaporlarAsenkron,
            builder: (context, state) =>
                RaporlarPage(yapiId: state.pathParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: RoutePaths.yapiTalepler,
            builder: (context, state) => OperasyonPage(
              yapiId: state.pathParameters['yapiId'] ?? '',
              initialTab: 0,
            ),
          ),
          GoRoute(
            path: RoutePaths.yapiDuyurular,
            builder: (context, state) => OperasyonPage(
              yapiId: state.pathParameters['yapiId'] ?? '',
              initialTab: 1,
            ),
          ),
          GoRoute(
            path: RoutePaths.yapiKararlar,
            builder: (context, state) => OperasyonPage(
              yapiId: state.pathParameters['yapiId'] ?? '',
              initialTab: 2,
            ),
          ),
          GoRoute(
            path: RoutePaths.yapiBelgeler,
            builder: (context, state) => OperasyonPage(
              yapiId: state.pathParameters['yapiId'] ?? '',
              initialTab: 3,
            ),
          ),
          GoRoute(
            path: RoutePaths.yapiBildirimSablonlari,
            builder: (context, state) =>
                BildirimlerPage(yapiId: state.pathParameters['yapiId']),
          ),
          GoRoute(
            path: RoutePaths.sakinOdeme,
            builder: (context, state) => const SakinBakiyePage(),
          ),
          GoRoute(
            path: RoutePaths.sakinOdemeSonuc,
            builder: (context, state) => const SakinBakiyePage(),
          ),
          GoRoute(
            path: RoutePaths.sakinAnketler,
            builder: (context, state) =>
                AnketlerPage(yapiId: state.uri.queryParameters['yapiId'] ?? ''),
          ),
          GoRoute(
            path: RoutePaths.sakinRezervasyon,
            builder: (context, state) => RezervasyonPage(
              yapiId: state.uri.queryParameters['yapiId'] ?? '',
            ),
          ),
          GoRoute(
            path: RoutePaths.yasal,
            builder: (context, state) => const YasalMetinPage(),
          ),
          GoRoute(
            path: RoutePaths.sistemPosOnaylari,
            builder: (context, state) => const SistemIzlemePage(initialTab: 0),
          ),
          GoRoute(
            path: RoutePaths.sistemAbonelikler,
            builder: (context, state) => const OrganizasyonPanelPage(),
          ),
          GoRoute(
            path: RoutePaths.sistemKvkk,
            builder: (context, state) => const KvkkPage(),
          ),
          GoRoute(
            path: RoutePaths.sistemAyarlar,
            builder: (context, state) => const SistemIzlemePage(initialTab: 0),
          ),
          GoRoute(
            path: RoutePaths.sistemYoneticiler,
            builder: (context, state) => const OrganizasyonPanelPage(),
          ),
          GoRoute(
            path: RoutePaths.sistemDestek,
            builder: (context, state) => const SimpleErrorRoutePage(
              title: 'Sistem Destek',
              message:
                  'Destek talepleri için destek@bizimblok.app adresinden ulaşabilirsiniz.',
              icon: Icons.support_agent_outlined,
            ),
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => const SimpleErrorRoutePage(
      title: '404 — Kayıt Bulunamadı',
      message: 'Aradığınız sayfa veya kayıt bulunamadı.',
      icon: Icons.search_off_rounded,
    ),
  );
});
