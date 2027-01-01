import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../config/feature_flags.dart';
import '../network/api_client.dart';
import '../routing/route_paths.dart';

/// Uygulama geneli tema tercihi (`Sistem` / `Açık` / `Koyu`).
final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.system;

  void setThemeMode(ThemeMode mode) => state = mode;

  void cycle() {
    state = switch (state) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
  }
}

/// Çevrimdışı / zayıf sinyal durumu (AppShell üst ince bant için).
final offlineModeProvider = NotifierProvider<OfflineModeNotifier, bool>(
  OfflineModeNotifier.new,
);

class OfflineModeNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setOffline(bool value) => state = value;
}

/// Kullanıcının erişebildiği tek bir yapı ve rol bağlam özeti.
class YapiBaglamOzet {
  const YapiBaglamOzet({
    required this.yapiId,
    required this.ad,
    required this.tur,
    required this.tip,
    this.ustYapiId,
    this.hariciYonetimMi = false,
    this.yoneticiAktifMi = false,
    this.aktifRoller = const [],
    this.gecmisRoller = const [],
    this.bolumIdleri = const [],
    this.blokIdleri = const [],
    this.gorevAlanlari = const [],
  });

  final String yapiId;
  final String ad;
  final String tur;
  final String tip;
  final String? ustYapiId;
  final bool hariciYonetimMi;
  final bool yoneticiAktifMi;
  final List<String> aktifRoller;
  final List<String> gecmisRoller;
  final List<String> bolumIdleri;
  final List<String> blokIdleri;
  final List<String> gorevAlanlari;

  bool hasRole(String rol) => aktifRoller.contains(rol);
  bool get isYonetici => yoneticiAktifMi || hasRole('yonetici');
  bool get isDenetci => hasRole('denetci');
  bool get isTemsilci => hasRole('temsilci');
  bool get isMalikOrKiraci => hasRole('malik') || hasRole('kiraci');
  bool get isSakinOnly =>
      hasRole('sakin') && !isYonetici && !isMalikOrKiraci && !isDenetci;
  bool get isPersonel => hasRole('personel');
  bool get isGuvenlikOrDanisma =>
      gorevAlanlari.contains('guvenlik') || gorevAlanlari.contains('danisma');
  bool get isTedarikci => hasRole('tedarikci');
  bool get isAvukat => hasRole('avukat');

  factory YapiBaglamOzet.fromJson(Map<String, dynamic> j) => YapiBaglamOzet(
    yapiId: (j['yapiId'] as String?) ?? '',
    ad: (j['ad'] as String?) ?? '',
    tur: (j['tur'] as String?) ?? 'apartman',
    tip: (j['tip'] as String?) ?? 'ana',
    ustYapiId: j['ustYapiId'] as String?,
    hariciYonetimMi: (j['hariciYonetimMi'] as bool?) ?? false,
    yoneticiAktifMi: (j['yoneticiAktifMi'] as bool?) ?? false,
    aktifRoller: ((j['aktifRoller'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList(),
    gecmisRoller: ((j['gecmisRoller'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList(),
    bolumIdleri: ((j['bolumIdleri'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList(),
    blokIdleri: ((j['blokIdleri'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList(),
    gorevAlanlari: ((j['gorevAlanlari'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList(),
  );
}

class KullaniciBaglamOzeti {
  const KullaniciBaglamOzeti({
    this.kisiId,
    this.kisiAdi = '',
    this.isSistemYoneticisi = false,
    this.organizasyonSayisi = 0,
    this.okunmamisBildirimSayisi = 0,
    this.yapilar = const [],
  });

  final String? kisiId;
  final String kisiAdi;
  final bool isSistemYoneticisi;
  final int organizasyonSayisi;
  final int okunmamisBildirimSayisi;
  final List<YapiBaglamOzet> yapilar;

  YapiBaglamOzet? yapiBul(String? yapiId) {
    if (yapiId == null || yapiId.isEmpty) return null;
    for (final y in yapilar) {
      if (y.yapiId == yapiId) return y;
    }
    return null;
  }

  bool get hasAnyYonetici =>
      isSistemYoneticisi || yapilar.any((y) => y.isYonetici);

  bool get hasAnyDenetci => yapilar.any((y) => y.isDenetci);

  bool get hasAnyTemsilci => yapilar.any((y) => y.isTemsilci);

  bool get hasAnyAvukat => yapilar.any((y) => y.isAvukat);

  bool get hasAnyTedarikci => yapilar.any((y) => y.isTedarikci);

  bool get hasAnyPersonel => yapilar.any((y) => y.isPersonel);

  bool get hasAnySakinRol =>
      yapilar.any((y) => y.isMalikOrKiraci || y.isSakinOnly);

  bool get isSakinFinansYetkili => yapilar.any((y) => y.isMalikOrKiraci);

  bool get hasAnyGecmisYonetici =>
      yapilar.any((y) => y.gecmisRoller.contains('yonetici'));

  /// Çoklu rolü olan kullanıcılar için Top Bar `Panel Değiştir` seçenekleri.
  List<({String label, String route})> get availablePanels {
    final list = <({String label, String route})>[];
    if (isSistemYoneticisi) {
      list.add((label: 'Sistem Paneli', route: '/sistem/mutabakat-uyarilari'));
    }
    if (yapilar.any((y) => y.isYonetici) || isSistemYoneticisi) {
      list.add((label: 'Yönetici Paneli', route: '/yapilar'));
    }
    if (hasAnyDenetci) {
      list.add((label: 'Denetçi Paneli', route: '/panel/denetci'));
    }
    if (hasAnyTemsilci) {
      list.add((label: 'Temsilci Paneli', route: '/panel/temsilci'));
    }
    if (hasAnyAvukat) {
      list.add((label: 'Avukat Paneli', route: '/panel/avukat'));
    }
    if (hasAnyTedarikci) {
      list.add((label: 'Tedarikçi Paneli', route: '/panel/tedarikci'));
    }
    if (hasAnyPersonel) {
      list.add((label: 'Personel Paneli', route: '/panel/personel'));
    }
    if (hasAnySakinRol) {
      list.add((label: 'Sakin Panelim', route: '/panel/sakin'));
    }
    if (hasAnyGecmisYonetici && !hasAnyYonetici) {
      list.add((label: 'Arşiv Paneli', route: '/panel/arsiv'));
    }
    return list;
  }

  /// Kullanıcının birincil rolüne göre giriş sonrası doğrudan ineceği ana panel.
  String get homeRoute {
    if (isSistemYoneticisi) return '/sistem/mutabakat-uyarilari';
    if (yapilar.any((y) => y.isYonetici)) return '/yapilar';
    if (hasAnyDenetci) return '/panel/denetci';
    if (hasAnyTemsilci) return '/panel/temsilci';
    if (hasAnyAvukat) return '/panel/avukat';
    if (hasAnyTedarikci) return '/panel/tedarikci';
    if (hasAnyPersonel) return '/panel/personel';
    if (hasAnySakinRol) return '/panel/sakin';
    if (hasAnyGecmisYonetici) return '/panel/arsiv';
    return '/baslangic';
  }

  factory KullaniciBaglamOzeti.fromJson(Map<String, dynamic> j) =>
      KullaniciBaglamOzeti(
        kisiId: j['kisiId'] as String?,
        kisiAdi: (j['kisiAdi'] as String?) ?? '',
        isSistemYoneticisi: (j['isSistemYoneticisi'] as bool?) ?? false,
        organizasyonSayisi: (j['organizasyonSayisi'] as num?)?.toInt() ?? 0,
        okunmamisBildirimSayisi:
            (j['okunmamisBildirimSayisi'] as num?)?.toInt() ?? 0,
        yapilar: ((j['yapilar'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(YapiBaglamOzet.fromJson)
            .toList(),
      );
}

/// Top Bar bağlam değiştirici, okunmamış bildirim rozeti ve rol bazlı menü için.
final kullaniciBaglamProvider = FutureProvider<KullaniciBaglamOzeti>((
  ref,
) async {
  final session = ref.watch(authSessionProvider);
  if (!session.isAuthenticated) {
    return const KullaniciBaglamOzeti();
  }
  final api = ref.watch(apiClientProvider);
  try {
    final data = await api.callRpc('kullaniciBaglamOzeti');
    return KullaniciBaglamOzeti.fromJson(data);
  } catch (e) {
    debugPrint('kullaniciBaglamOzeti yüklenemedi: $e');
    return const KullaniciBaglamOzeti();
  }
}, retry: (retryCount, error) => null);

/// Yönetici kayıt sırasında seçilen hesap tipi (`bireysel` / `profesyonel`).
final kayitHesapTipiProvider = NotifierProvider<KayitHesapTipiNotifier, String>(
  KayitHesapTipiNotifier.new,
);

class KayitHesapTipiNotifier extends Notifier<String> {
  @override
  String build() => 'bireysel';

  void setTip(String tip) =>
      state = tip == 'profesyonel' ? 'profesyonel' : 'bireysel';
}

/// Uygulama geneli yapılandırma sağlayıcısı.
final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.fromEnvironment();
});

/// `sistem_ayarlar` feature flag / kill-switch durumu (Faz 1 varsayılanı).
final featureFlagsProvider =
    NotifierProvider<FeatureFlagsNotifier, FeatureFlags>(
      FeatureFlagsNotifier.new,
    );

class FeatureFlagsNotifier extends Notifier<FeatureFlags> {
  @override
  FeatureFlags build() => FeatureFlags.faz1Defaults;

  void updateFlags(FeatureFlags next) => state = next;
}

/// Zorunlu güncelleme durumu (`426 GUNCELLEME_GEREKLI` veya `X-App-Version < MIN_SUPPORTED_VERSION`).
final updateRequiredProvider = NotifierProvider<UpdateRequiredNotifier, bool>(
  UpdateRequiredNotifier.new,
);

class UpdateRequiredNotifier extends Notifier<bool> {
  @override
  bool build() => ref.watch(appConfigProvider).isUpdateRequired;

  void markRequired() => state = true;
}

/// Bakım modu durumu (`503 BAKIM_MODU` veya `sistem_ayarlar.bakimModu`).
final maintenanceModeProvider = NotifierProvider<MaintenanceModeNotifier, bool>(
  MaintenanceModeNotifier.new,
);

class MaintenanceModeNotifier extends Notifier<bool> {
  @override
  bool build() => ref.watch(featureFlagsProvider).bakimModu;

  void setMaintenance(bool value) => state = value;
}

/// Oturum durumu (Faz 1.2 Firebase Auth entegrasyonuna kadar temel iskelet).
class AuthSessionState {
  const AuthSessionState({
    this.isAuthenticated = false,
    this.hasKisiClaim = false,
    this.isSistemYoneticisi = false,
    this.redirectAfterLogin,
  });

  final bool isAuthenticated;
  final bool hasKisiClaim;
  final bool isSistemYoneticisi;
  final String? redirectAfterLogin;

  AuthSessionState copyWith({
    bool? isAuthenticated,
    bool? hasKisiClaim,
    bool? isSistemYoneticisi,
    String? redirectAfterLogin,
    bool clearRedirect = false,
  }) {
    return AuthSessionState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      hasKisiClaim: hasKisiClaim ?? this.hasKisiClaim,
      isSistemYoneticisi: isSistemYoneticisi ?? this.isSistemYoneticisi,
      redirectAfterLogin: clearRedirect
          ? null
          : (redirectAfterLogin ?? this.redirectAfterLogin),
    );
  }
}

final authSessionProvider =
    NotifierProvider<AuthSessionNotifier, AuthSessionState>(
      AuthSessionNotifier.new,
    );

class AuthSessionNotifier extends Notifier<AuthSessionState> {
  StreamSubscription<User?>? _authSub;

  @override
  AuthSessionState build() {
    if (Firebase.apps.isNotEmpty) {
      final auth = FirebaseAuth.instance;
      final currentUser = auth.currentUser;

      // Firebase oturum değişimlerini dinle (refresh / hot restart sonrası
      // tekrar giriş istemeden mevcut oturumu otomatik korur).
      _authSub = auth.authStateChanges().listen((user) async {
        if (user == null) {
          state = const AuthSessionState();
          return;
        }
        final tokenResult = await user.getIdTokenResult();
        final kisiId = tokenResult.claims?['kisiId'];
        state = state.copyWith(
          isAuthenticated: true,
          hasKisiClaim: kisiId is String && kisiId.isNotEmpty,
        );
      });
      ref.onDispose(() => _authSub?.cancel());

      if (currentUser != null) {
        return const AuthSessionState(isAuthenticated: true);
      }
    }
    return const AuthSessionState();
  }

  void saveRedirect(String location) {
    if (location == RoutePaths.giris || location == RoutePaths.kayit) return;
    state = state.copyWith(redirectAfterLogin: location);
  }

  void setSession(AuthSessionState next) => state = next;

  void signOut() => state = const AuthSessionState();
}

/// Standart `/v1/` API istemcisi sağlayıcısı.
final apiClientProvider = Provider<ApiClient>((ref) {
  final config = ref.watch(appConfigProvider);
  final client = ApiClient(
    baseUrl: config.functionsBaseUrl.isEmpty
        ? 'https://placeholder.local/functions/v1'
        : config.functionsBaseUrl,
    appVersion: config.appVersion,
    tokenProvider: () async {
      if (Firebase.apps.isEmpty) return null;
      return FirebaseAuth.instance.currentUser?.getIdToken();
    },
    onUpdateRequired: () {
      ref.read(updateRequiredProvider.notifier).markRequired();
    },
    onMaintenanceMode: () {
      ref.read(maintenanceModeProvider.notifier).setMaintenance(true);
    },
  );
  ref.onDispose(client.dispose);
  return client;
});
