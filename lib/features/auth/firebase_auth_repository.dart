import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/app_providers.dart';
import 'auth_repository.dart';

/// Gerçek Firebase Auth uygulaması (E-posta/Şifre, Telefon OTP [Web + Mobil],
/// Şifre Sıfırlama, Custom Claim `kisiId` yenileme ve çıkış).
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._ref, {FirebaseAuth? auth})
    : _auth = auth ?? FirebaseAuth.instance;

  final Ref _ref;
  final FirebaseAuth _auth;

  // Web ve mobil Telefon OTP geçici durumu
  ConfirmationResult? _webConfirmation;
  String? _mobileVerificationId;

  Future<void> _syncSessionFromUser(User? user) async {
    if (user == null) {
      _ref.read(authSessionProvider.notifier).signOut();
      return;
    }
    final tokenResult = await user.getIdTokenResult();
    final claims = tokenResult.claims ?? const <String, dynamic>{};
    final kisiId = claims['kisiId'];
    final current = _ref.read(authSessionProvider);
    _ref
        .read(authSessionProvider.notifier)
        .setSession(
          current.copyWith(
            isAuthenticated: true,
            hasKisiClaim: kisiId is String && kisiId.isNotEmpty,
          ),
        );
  }

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    await _syncSessionFromUser(cred.user);
  }

  @override
  Future<void> registerWithEmail({
    required String email,
    required String password,
    required String fullName,
    required String aydinlatmaVersiyonu,
    required String acikRizaVersiyonu,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    if (fullName.trim().isNotEmpty) {
      await cred.user?.updateDisplayName(fullName.trim());
    }
    await _syncSessionFromUser(cred.user);
  }

  @override
  Future<void> signInWithGoogle() async {
    final provider = GoogleAuthProvider();
    final cred = kIsWeb
        ? await _auth.signInWithPopup(provider)
        : await _auth.signInWithProvider(provider);
    await _syncSessionFromUser(cred.user);
  }

  @override
  Future<void> signInWithApple() async {
    final provider = OAuthProvider('apple.com')
      ..addScope('email')
      ..addScope('name');
    final cred = kIsWeb
        ? await _auth.signInWithPopup(provider)
        : await _auth.signInWithProvider(provider);
    await _syncSessionFromUser(cred.user);
  }

  @override
  Future<void> sendPasswordResetEmail(String email) {
    return _auth.sendPasswordResetEmail(email: email);
  }

  @override
  Future<void> requestPhoneOtp(String phoneE164) async {
    if (kIsWeb) {
      _webConfirmation = await _auth.signInWithPhoneNumber(phoneE164);
      return;
    }

    final completer = Completer<void>();
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneE164,
      verificationCompleted: (PhoneAuthCredential credential) async {
        final cred = await _auth.signInWithCredential(credential);
        await _syncSessionFromUser(cred.user);
        if (!completer.isCompleted) completer.complete();
      },
      verificationFailed: (FirebaseAuthException e) {
        if (!completer.isCompleted) completer.completeError(e);
      },
      codeSent: (String verificationId, int? resendToken) {
        _mobileVerificationId = verificationId;
        if (!completer.isCompleted) completer.complete();
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        _mobileVerificationId = verificationId;
      },
    );
    await completer.future;
  }

  @override
  Future<void> verifyPhoneOtp({
    required String phoneE164,
    required String smsCode,
  }) async {
    UserCredential cred;
    if (kIsWeb) {
      final confirmation = _webConfirmation;
      if (confirmation == null) {
        throw StateError('Önce SMS kodu gönderilmelidir.');
      }
      cred = await confirmation.confirm(smsCode);
    } else {
      final verificationId = _mobileVerificationId;
      if (verificationId == null) {
        throw StateError('Önce SMS kodu gönderilmelidir.');
      }
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );
      cred = await _auth.signInWithCredential(credential);
    }
    await _syncSessionFromUser(cred.user);
  }

  @override
  Future<void> refreshIdTokenClaims() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await user.getIdToken(true);
    await _syncSessionFromUser(user);
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    _webConfirmation = null;
    _mobileVerificationId = null;
    _ref.read(authSessionProvider.notifier).signOut();
  }
}
