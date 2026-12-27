import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_paths.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/validators.dart';
import '../auth_repository.dart';
import 'auth_card_scaffold.dart';

/// `/giris` — E-posta/Şifre ve Telefon OTP giriş ekranı.
class GirisPage extends ConsumerStatefulWidget {
  const GirisPage({super.key});

  @override
  ConsumerState<GirisPage> createState() => _GirisPageState();
}

class _GirisPageState extends ConsumerState<GirisPage> {
  int _tabIndex = 0; // 0: E-posta, 1: Telefon OTP
  final _emailFormKey = GlobalKey<FormState>();
  final _phoneFormKey = GlobalKey<FormState>();

  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController(text: '+90');
  final _otpCtrl = TextEditingController();

  bool _loading = false;
  bool _otpSent = false;
  int _countdown = 0;
  Timer? _timer;
  String? _errorText;

  @override
  void dispose() {
    _timer?.cancel();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _countdown = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_countdown <= 1) {
        t.cancel();
        setState(() => _countdown = 0);
      } else {
        setState(() => _countdown -= 1);
      }
    });
  }

  void _navigateAfterLogin() {
    final redirect = ref.read(authSessionProvider).redirectAfterLogin;
    if (redirect != null && redirect.isNotEmpty) {
      ref
          .read(authSessionProvider.notifier)
          .setSession(
            ref.read(authSessionProvider).copyWith(clearRedirect: true),
          );
      context.go(redirect);
      return;
    }
    context.go(RoutePaths.yapilar);
  }

  String _mapAuthError(Object error, {required String fallback}) {
    if (error is FirebaseAuthException) {
      debugPrint('FirebaseAuthException [${error.code}]: ${error.message}');
      switch (error.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          return 'E-posta veya şifre hatalı.';
        case 'invalid-phone-number':
          return 'Geçersiz telefon numarası (+905xxxxxxxxx).';
        case 'invalid-verification-code':
          return 'SMS doğrulama kodu hatalı.';
        case 'operation-not-allowed':
          if ((error.message ?? '').toLowerCase().contains('region')) {
            return 'Bu ülke/bölge (+90 TR) için SMS izni Firebase Console → Authentication → Settings → SMS region policy ayarından açılmalıdır.';
          }
          return 'Bu giriş yöntemi Firebase Console üzerinde etkin değil.';
        case 'too-many-requests':
          return 'Çok fazla deneme yapıldı. Lütfen biraz sonra tekrar deneyin.';
        case 'captcha-check-failed':
          return 'reCAPTCHA doğrulaması başarısız oldu. Yetkili domain listesini kontrol edin.';
        case 'invalid-app-credential':
          return 'Uygulama/reCAPTCHA doğrulaması reddedildi (Firebase Console ayarlarını kontrol edin).';
        case 'billing-not-enabled':
          return 'Gerçek SMS için Firebase Blaze planı gerekiyor; test için test numarası ekleyin.';
        default:
          return '$fallback (${error.code})';
      }
    }
    debugPrint('Auth error: $error');
    return fallback;
  }

  Future<void> _submitEmail() async {
    if (!(_emailFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .signInWithEmail(
            email: _emailCtrl.text.trim(),
            password: _passwordCtrl.text,
          );
      if (mounted) _navigateAfterLogin();
    } catch (e) {
      if (mounted) {
        setState(
          () => _errorText = _mapAuthError(
            e,
            fallback: 'Giriş yapılamadı. Bilgilerinizi kontrol edin.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitPhone() async {
    if (!(_phoneFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      final repo = ref.read(authRepositoryProvider);
      if (!_otpSent) {
        await repo.requestPhoneOtp(_phoneCtrl.text.trim());
        setState(() => _otpSent = true);
        _startCountdown();
      } else {
        await repo.verifyPhoneOtp(
          phoneE164: _phoneCtrl.text.trim(),
          smsCode: _otpCtrl.text.trim(),
        );
        if (mounted) _navigateAfterLogin();
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _errorText = _mapAuthError(
            e,
            fallback: 'Doğrulama kodu işlenemedi.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;

    return AuthCardScaffold(
      title: 'Giriş Yap',
      subtitle: 'Apartman ve site yönetiminize güvenle erişin.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<int>(
            segments: const [
              ButtonSegment<int>(value: 0, label: Text('E-posta')),
              ButtonSegment<int>(value: 1, label: Text('Telefon OTP')),
            ],
            selected: <int>{_tabIndex},
            onSelectionChanged: (selection) {
              setState(() {
                _tabIndex = selection.first;
                _errorText = null;
              });
            },
          ),
          const SizedBox(height: AppSpacing.md),
          if (_errorText != null) ...[
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: c.dangerContainer,
                borderRadius: AppRadius.controlBorder,
              ),
              child: Text(_errorText!, style: TextStyle(color: c.dangerText)),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (_tabIndex == 0) _buildEmailForm() else _buildPhoneForm(),
          const SizedBox(height: AppSpacing.md),
          const Divider(),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            children: [
              TextButton(
                onPressed: () => context.push(RoutePaths.sifreSifirla),
                child: const Text('Şifremi Unuttum'),
              ),
              TextButton(
                onPressed: () => context.push(RoutePaths.kayit),
                child: const Text('Hesap Oluştur'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          TextButton(
            onPressed: () => context.push(RoutePaths.davetSahiplen),
            child: const Text('Davet Kodu ile Katıl'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmailForm() {
    return AutofillGroup(
      child: Form(
        key: _emailFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'E-posta Adresi',
                hintText: 'ad@ornek.com',
                prefixIcon: Icon(Icons.mail_outline),
              ),
              validator: (v) => AppValidators.isValidEmail(v ?? '')
                  ? null
                  : 'Geçerli e-posta girin.',
            ),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _passwordCtrl,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: const InputDecoration(
                labelText: 'Şifre',
                prefixIcon: Icon(Icons.lock_outline),
              ),
              validator: (v) =>
                  (v != null && v.isNotEmpty) ? null : 'Şifrenizi girin.',
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: _loading ? null : _submitEmail,
              child: _loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Giriş Yap'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhoneForm() {
    return Form(
      key: _phoneFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            enabled: !_otpSent,
            decoration: const InputDecoration(
              labelText: 'Cep Telefonu (+90)',
              hintText: '+905321234567',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
            validator: (v) => AppValidators.isValidTelefonTR(v ?? '')
                ? null
                : '+90 ile başlayan geçerli numara girin.',
          ),
          if (_otpSent) ...[
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _otpCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: 'SMS Doğrulama Kodu',
                prefixIcon: Icon(Icons.sms_outlined),
              ),
              validator: (v) => (v != null && v.trim().length == 6)
                  ? null
                  : '6 haneli kod girin.',
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: _loading ? null : _submitPhone,
            child: Text(_otpSent ? 'Kodu Doğrula' : 'SMS Kodu Gönder'),
          ),
          if (_otpSent) ...[
            const SizedBox(height: AppSpacing.xs),
            TextButton(
              onPressed: _countdown > 0 ? null : _startCountdown,
              child: Text(
                _countdown > 0
                    ? 'Tekrar gönder ($_countdown sn)'
                    : 'Kodu Tekrar Gönder',
              ),
            ),
          ],
        ],
      ),
    );
  }
}
