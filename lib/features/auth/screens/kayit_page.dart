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

/// `/kayit` — Kapalı kayıt modeli gereği yalnızca yöneticilere (bireysel veya
/// profesyonel yönetim firması) açık kayıt ekranı.
/// Zorunlu KVKK & Kullanım Koşulu onayı olmadan kayıt aktifleşmez; pazarlama
/// izni tamamen isteğe bağlıdır.
class KayitPage extends ConsumerStatefulWidget {
  const KayitPage({super.key});

  @override
  ConsumerState<KayitPage> createState() => _KayitPageState();
}

class _KayitPageState extends ConsumerState<KayitPage> {
  static const String _aydinlatmaVersiyon = 'v1.0';
  static const String _kullanimVersiyon = 'v1.0';

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController(text: '+90 ');
  final _otpCtrl = TextEditingController();

  int _methodIndex = 0; // 0: E-posta, 1: Telefon OTP
  String _hesapTipi = 'bireysel'; // 'bireysel' | 'profesyonel'
  bool _kvkkAccepted = false;
  bool _kullanimAccepted = false;
  bool _pazarlamaIzni = false;
  bool _obscurePassword = true;

  bool _otpSent = false;
  int _countdown = 0;
  Timer? _timer;
  bool _loading = false;
  String? _errorText;

  bool get _zorunluOnayTamam => _kvkkAccepted && _kullanimAccepted;

  @override
  void dispose() {
    _timer?.cancel();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  String _cleanPhone(String raw) => raw.replaceAll(RegExp(r'\s+'), '');

  bool _isValidInternationalOrTrPhone(String raw) {
    final cleaned = _cleanPhone(raw);
    return RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(cleaned);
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

  Future<void> _persistKvkkConsent(String? iletisim) async {
    ref.read(kayitHesapTipiProvider.notifier).setTip(_hesapTipi);
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'kvkkOnayKaydet',
            body: <String, dynamic>{
              'aydinlatmaVersiyonu': _aydinlatmaVersiyon,
              'kullanimVersiyonu': _kullanimVersiyon,
              'pazarlamaIzni': _pazarlamaIzni,
              'hesapTipi': _hesapTipi,
              'adSoyad': _nameCtrl.text.trim(),
              'iletisim': ?iletisim,
            },
          );
    } catch (e) {
      // Yerel önizlemede / ağ kesintisinde kurulumu bloklamadan logla.
      debugPrint('kvkkOnayKaydet uyarısı: $e');
    }
  }

  String _mapError(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'email-already-in-use':
          return 'Bu e-posta adresi zaten kayıtlı. Giriş ekranından devam edebilirsiniz.';
        case 'weak-password':
          return 'Şifre yeterince güçlü değil. En az 10 karakter kullanın.';
        case 'invalid-phone-number':
          return 'Geçersiz telefon numarası. Ülke koduyla birlikte girin (+90...).';
        case 'invalid-verification-code':
          return 'SMS doğrulama kodu hatalı.';
        case 'network-request-failed':
          return 'İnternet bağlantısı kurulamadı. Bağlantınızı kontrol edip tekrar deneyin.';
        case 'account-exists-with-different-credential':
          return 'Bu e-posta farklı bir yöntemle kayıtlı. Giriş ekranından mevcut hesabınıza bağlanabilirsiniz.';
        case 'too-many-requests':
          return 'Çok fazla deneme yapıldı. Lütfen biraz sonra tekrar deneyin.';
        case 'billing-not-enabled':
          return 'SMS servisi şu an kullanılamıyor. Lütfen e-posta ile kayıt olun.';
        default:
          return 'Kayıt tamamlanamadı. Bilgilerinizi kontrol edip tekrar deneyin.';
      }
    }
    return 'Kayıt tamamlanamadı. Lütfen bağlantınızı kontrol edip tekrar deneyin.';
  }

  Future<void> _submit() async {
    if (!_zorunluOnayTamam) {
      setState(
        () => _errorText =
            'Devam etmek için KVKK aydınlatma ve kullanım koşulları onayları zorunludur.',
      );
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _loading = true;
      _errorText = null;
    });

    try {
      final repo = ref.read(authRepositoryProvider);
      if (_methodIndex == 0) {
        final email = _emailCtrl.text.trim();
        await repo.registerWithEmail(
          email: email,
          password: _passwordCtrl.text,
          fullName: _nameCtrl.text.trim(),
          aydinlatmaVersiyonu: _aydinlatmaVersiyon,
          acikRizaVersiyonu: _kullanimVersiyon,
        );
        await _persistKvkkConsent(email);
        if (mounted) context.go(RoutePaths.baslangic);
      } else {
        final phone = _cleanPhone(_phoneCtrl.text);
        if (!_otpSent) {
          await repo.requestPhoneOtp(phone);
          setState(() => _otpSent = true);
          _startCountdown();
        } else {
          await repo.verifyPhoneOtp(
            phoneE164: phone,
            smsCode: _otpCtrl.text.trim(),
          );
          await _persistKvkkConsent(phone);
          if (mounted) context.go(RoutePaths.baslangic);
        }
      }
    } catch (e) {
      if (mounted) setState(() => _errorText = _mapError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitProvider(String provider) async {
    if (!_zorunluOnayTamam) {
      setState(
        () => _errorText =
            'Hızlı kayıt için önce zorunlu KVKK ve kullanım koşulları onaylarını işaretleyin.',
      );
      return;
    }
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      final repo = ref.read(authRepositoryProvider);
      if (provider == 'google') {
        await repo.signInWithGoogle();
      } else {
        await repo.signInWithApple();
      }
      await _persistKvkkConsent(null);
      if (mounted) context.go(RoutePaths.baslangic);
    } catch (e) {
      if (mounted) setState(() => _errorText = _mapError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;

    return AuthCardScaffold(
      title: 'Yönetici Hesabı Oluştur',
      subtitle:
          'Kendi kendine kayıt yalnızca apartman/site yöneticilerine ve '
          'profesyonel yönetim firmalarına açıktır.',
      showBack: true,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Hesap Türünüz',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment<String>(
                  value: 'bireysel',
                  icon: Icon(Icons.home_work_outlined),
                  label: Text('Bireysel Yönetici'),
                ),
                ButtonSegment<String>(
                  value: 'profesyonel',
                  icon: Icon(Icons.business_outlined),
                  label: Text('Yönetim Firması'),
                ),
              ],
              selected: <String>{_hesapTipi},
              onSelectionChanged: (sel) =>
                  setState(() => _hesapTipi = sel.first),
            ),
            const SizedBox(height: AppSpacing.md),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment<int>(value: 0, label: Text('E-posta ile')),
                ButtonSegment<int>(value: 1, label: Text('Telefon OTP')),
              ],
              selected: <int>{_methodIndex},
              onSelectionChanged: (sel) => setState(() {
                _methodIndex = sel.first;
                _errorText = null;
                _otpSent = false;
              }),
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
            TextFormField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: _hesapTipi == 'profesyonel'
                    ? 'Yetkili Ad Soyad / Firma'
                    : 'Ad Soyad',
                prefixIcon: const Icon(Icons.person_outline),
              ),
              validator: (v) => (v != null && v.trim().length >= 3)
                  ? null
                  : 'En az 3 karakter girin.',
            ),
            const SizedBox(height: AppSpacing.sm),
            if (_methodIndex == 0) ...[
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'E-posta Adresi',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
                validator: (v) => AppValidators.isValidEmail(v ?? '')
                    ? null
                    : 'Geçerli e-posta girin.',
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _passwordCtrl,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Şifre (min 10 karakter)',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: _obscurePassword
                        ? 'Şifreyi göster'
                        : 'Şifreyi gizle',
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (v) => (v != null && v.length >= 10)
                    ? null
                    : 'Şifre en az 10 karakter olmalıdır.',
              ),
            ] else ...[
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                enabled: !_otpSent,
                decoration: const InputDecoration(
                  labelText: 'Telefon Numarası (+90 veya +ülke kodu)',
                  hintText: '+90 532 123 45 67',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (v) => _isValidInternationalOrTrPhone(v ?? '')
                    ? null
                    : 'Ülke koduyla geçerli numara girin (ör. +90 532...).',
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'Yurt dışından kayıt oluyorsanız kendi ülke kodunuzla veya '
                'e-posta ile devam edebilirsiniz. Tüm mali tarihler Türkiye '
                'saatine (Europe/Istanbul) göre işlenir.',
                style: TextStyle(fontSize: 11.5, color: c.secondaryText),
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
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: (_countdown > 0 || _loading)
                          ? null
                          : () async {
                              final phone = _cleanPhone(_phoneCtrl.text);
                              await ref
                                  .read(authRepositoryProvider)
                                  .requestPhoneOtp(phone);
                              _startCountdown();
                            },
                      child: Text(
                        _countdown > 0
                            ? 'Tekrar gönder ($_countdown sn)'
                            : 'Kodu Tekrar Gönder',
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        _methodIndex = 0;
                        _otpSent = false;
                      }),
                      child: const Text('E-posta ile kayıt ol'),
                    ),
                  ],
                ),
              ],
            ],
            const SizedBox(height: AppSpacing.md),
            const Divider(),
            const SizedBox(height: AppSpacing.xs),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _kvkkAccepted,
              onChanged: (v) => setState(() => _kvkkAccepted = v ?? false),
              title: const Text(
                'KVKK Aydınlatma Metnini ($_aydinlatmaVersiyon) okudum (zorunlu).',
              ),
              subtitle: Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                  ),
                  onPressed: () => context.push('${RoutePaths.yasal}/kvkk'),
                  child: const Text('Metni oku'),
                ),
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _kullanimAccepted,
              onChanged: (v) => setState(() => _kullanimAccepted = v ?? false),
              title: const Text(
                'Gizlilik Politikası ve Kullanım Koşullarını ($_kullanimVersiyon) kabul ediyorum (zorunlu).',
              ),
              subtitle: Wrap(
                spacing: AppSpacing.sm,
                children: [
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                    ),
                    onPressed: () =>
                        context.push('${RoutePaths.yasal}/gizlilik'),
                    child: const Text('Gizlilik Politikası'),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                    ),
                    onPressed: () =>
                        context.push('${RoutePaths.yasal}/kullanim-kosullari'),
                    child: const Text('Kullanım Koşulları'),
                  ),
                ],
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _pazarlamaIzni,
              onChanged: (v) => setState(() => _pazarlamaIzni = v ?? false),
              title: const Text(
                'Ürün yenilikleri ve duyurular için ticari ileti almak istiyorum (isteğe bağlı).',
              ),
              subtitle: Text(
                'İzin vermeden de uygulamayı tam kapasite kullanabilirsiniz.',
                style: TextStyle(fontSize: 11.5, color: c.secondaryText),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton(
              onPressed: (_loading || !_zorunluOnayTamam) ? null : _submit,
              child: _loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      _methodIndex == 1 && !_otpSent
                          ? 'SMS Kodu Gönder'
                          : _methodIndex == 1
                          ? 'Kodu Doğrula ve Kayıt Ol'
                          : 'Kayıt Ol ve Kuruluma Geç',
                    ),
            ),
            if (!_zorunluOnayTamam) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'Kaydı aktifleştirmek için zorunlu KVKK ve kullanım koşulları '
                'onaylarını işaretlemelisiniz.',
                style: TextStyle(fontSize: 11.5, color: c.secondaryText),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: (_loading || !_zorunluOnayTamam)
                      ? null
                      : () => _submitProvider('google'),
                  icon: const Icon(Icons.g_mobiledata_rounded, size: 22),
                  label: const Text('Google ile Kayıt'),
                ),
                OutlinedButton.icon(
                  onPressed: (_loading || !_zorunluOnayTamam)
                      ? null
                      : () => _submitProvider('apple'),
                  icon: const Icon(Icons.apple, size: 20),
                  label: const Text('Apple ile Kayıt'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
