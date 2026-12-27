import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../config/feature_flags.dart';
import '../network/api_client.dart';
import '../routing/route_paths.dart';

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
