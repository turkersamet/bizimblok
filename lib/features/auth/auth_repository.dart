import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/app_providers.dart';
import 'firebase_auth_repository.dart';

/// Auth ekranlarında kullanılan merkezi kimlik doğrulama sözleşmesi.
/// `flutterfire configure` tamamlandığında bu arayüzün FirebaseAuth uygulaması
/// tek bir yerden bağlanır; UI ekranları değişmez.
abstract class AuthRepository {
  Future<void> signInWithEmail({
    required String email,
    required String password,
  });

  Future<void> registerWithEmail({
    required String email,
    required String password,
    required String fullName,
    required String aydinlatmaVersiyonu,
    required String acikRizaVersiyonu,
  });

  Future<void> signInWithGoogle();

  Future<void> signInWithApple();

  Future<void> sendPasswordResetEmail(String email);

  Future<void> requestPhoneOtp(String phoneE164);

  Future<void> verifyPhoneOtp({
    required String phoneE164,
    required String smsCode,
  });

  Future<void> refreshIdTokenClaims();

  Future<void> signOut();
}

/// Faz 1.2 geliştirme/test aşaması için yerel in-memory `AuthRepository`.
class LocalPreviewAuthRepository implements AuthRepository {
  LocalPreviewAuthRepository(this._ref);

  final Ref _ref;

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    _ref
        .read(authSessionProvider.notifier)
        .setSession(
          const AuthSessionState(isAuthenticated: true, hasKisiClaim: false),
        );
  }

  @override
  Future<void> registerWithEmail({
    required String email,
    required String password,
    required String fullName,
    required String aydinlatmaVersiyonu,
    required String acikRizaVersiyonu,
  }) async {
    _ref
        .read(authSessionProvider.notifier)
        .setSession(
          const AuthSessionState(isAuthenticated: true, hasKisiClaim: false),
        );
  }

  @override
  Future<void> signInWithGoogle() async {
    _ref
        .read(authSessionProvider.notifier)
        .setSession(
          const AuthSessionState(isAuthenticated: true, hasKisiClaim: false),
        );
  }

  @override
  Future<void> signInWithApple() async {
    _ref
        .read(authSessionProvider.notifier)
        .setSession(
          const AuthSessionState(isAuthenticated: true, hasKisiClaim: false),
        );
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<void> requestPhoneOtp(String phoneE164) async {}

  @override
  Future<void> verifyPhoneOtp({
    required String phoneE164,
    required String smsCode,
  }) async {
    _ref
        .read(authSessionProvider.notifier)
        .setSession(
          const AuthSessionState(isAuthenticated: true, hasKisiClaim: false),
        );
  }

  @override
  Future<void> refreshIdTokenClaims() async {
    final current = _ref.read(authSessionProvider);
    _ref
        .read(authSessionProvider.notifier)
        .setSession(current.copyWith(hasKisiClaim: true));
  }

  @override
  Future<void> signOut() async {
    _ref.read(authSessionProvider.notifier).signOut();
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (Firebase.apps.isNotEmpty) {
    return FirebaseAuthRepository(ref);
  }
  return LocalPreviewAuthRepository(ref);
});
