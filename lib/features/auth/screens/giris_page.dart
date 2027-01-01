import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_paths.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/validators.dart';
import '../auth_repository.dart';
import 'auth_card_scaffold.dart';

/// `/giris` — Kapalı kayıt modeline uygun giriş ekranı.
/// Kendi kendine kayıt yalnızca yöneticilere açıktır; malik, kiracı, sakin,
/// personel ve tedarikçi adayları net yönlendirme kartlarıyla bilgilendirilir.
class GirisPage extends ConsumerStatefulWidget {
  const GirisPage({super.key});

  @override
  ConsumerState<GirisPage> createState() => _GirisPageState();
}

class _GirisPageState extends ConsumerState<GirisPage> {
  static const String _yoneticiyeOnerMetni =
      'Merhaba, apartman/sitemizin aidat, kasa, banka, duyuru ve talep '
      'süreçlerini KMK uyumlu ve şeffaf biçimde takip edebilmemiz için '
      'Bizim Blok uygulamasını incelemenizi öneririm. Kurulum yaklaşık 5 dakika '
      'sürüyor ve sakinlere davet linkiyle güvenli erişim sağlanıyor.';

  static const String _demoPassword = String.fromEnvironment(
    'DEMO_PASSWORD',
    defaultValue: 'BizimBlok2026!',
  );

  static const List<_DemoAccount> _demoAccounts = [
    _DemoAccount(
      label: 'Platform Admin',
      email: 'admin@demo.bizimblok.com',
      icon: Icons.admin_panel_settings_outlined,
    ),
    _DemoAccount(
      label: 'Site & Org Yöneticisi',
      email: 'ahmet.yilmaz@demo.bizimblok.com',
      icon: Icons.apartment_outlined,
    ),
    _DemoAccount(
      label: 'Harici Blok Yön. (C)',
      email: 'selin.kaya@demo.bizimblok.com',
      icon: Icons.shield_outlined,
    ),
    _DemoAccount(
      label: 'Apt. Yöneticisi (Yeni)',
      email: 'murat.demir@demo.bizimblok.com',
      icon: Icons.manage_accounts_outlined,
    ),
    _DemoAccount(
      label: 'Eski Apt. Yöneticisi',
      email: 'kemal.oz@demo.bizimblok.com',
      icon: Icons.history_outlined,
    ),
    _DemoAccount(
      label: 'Denetçi (Kurul)',
      email: 'ayse.celik@demo.bizimblok.com',
      icon: Icons.fact_check_outlined,
    ),
    _DemoAccount(
      label: 'Blok Temsilcisi (B)',
      email: 'hakan.arslan@demo.bizimblok.com',
      icon: Icons.groups_outlined,
    ),
    _DemoAccount(
      label: 'Çoklu Malik (Hisseli)',
      email: 'zeynep.aksoy@demo.bizimblok.com',
      icon: Icons.home_work_outlined,
    ),
    _DemoAccount(
      label: 'Tüzel Malik (Dükkan)',
      email: 'muhasebe@demo.bizimblok.com',
      icon: Icons.store_outlined,
    ),
    _DemoAccount(
      label: 'Kiracı (A-2)',
      email: 'emre.sahin@demo.bizimblok.com',
      icon: Icons.person_outline,
    ),
    _DemoAccount(
      label: 'Sakin / Hane Halkı',
      email: 'elif.sahin@demo.bizimblok.com',
      icon: Icons.family_restroom_outlined,
    ),
    _DemoAccount(
      label: 'Güvenlik Personeli',
      email: 'mustafa.kurt@demo.bizimblok.com',
      icon: Icons.security_outlined,
    ),
    _DemoAccount(
      label: 'Teknik Personel',
      email: 'ibrahim.yildiz@demo.bizimblok.com',
      icon: Icons.build_outlined,
    ),
    _DemoAccount(
      label: 'Temizlik Personeli',
      email: 'fatma.ozturk@demo.bizimblok.com',
      icon: Icons.cleaning_services_outlined,
    ),
    _DemoAccount(
      label: 'Danışma / Kapıcı',
      email: 'ali.koc@demo.bizimblok.com',
      icon: Icons.support_agent_outlined,
    ),
    _DemoAccount(
      label: 'Tedarikçi (Asansör)',
      email: 'servis@demo.bizimblok.com',
      icon: Icons.handyman_outlined,
    ),
    _DemoAccount(
      label: 'Avukat / Vekil',
      email: 'av.deniz.aydin@demo.bizimblok.com',
      icon: Icons.gavel_outlined,
    ),
    _DemoAccount(
      label: 'Onay Bekleyen',
      email: 'oguzhan.polat@demo.bizimblok.com',
      icon: Icons.hourglass_empty_outlined,
    ),
    _DemoAccount(
      label: 'Askıda (Engel Testi)',
      email: 'melis.tekin@demo.bizimblok.com',
      icon: Icons.pause_circle_outline,
    ),
    _DemoAccount(
      label: 'Engelli (Engel Testi)',
      email: 'caner.uslu@demo.bizimblok.com',
      icon: Icons.block_outlined,
    ),
  ];

  int _tabIndex = 0; // 0: E-posta, 1: Telefon OTP
  final _emailFormKey = GlobalKey<FormState>();
  final _phoneFormKey = GlobalKey<FormState>();

  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController(text: '+90 ');
  final _otpCtrl = TextEditingController();

  bool _loading = false;
  bool _otpSent = false;
  bool _obscurePassword = true;
  int _countdown = 0;
  Timer? _timer;
  String? _errorText;
  VoidCallback? _lastRetry;

  @override
  void dispose() {
    _timer?.cancel();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  String _cleanPhone(String raw) => raw.replaceAll(RegExp(r'\s+'), '');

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
    ref.invalidate(kullaniciBaglamProvider);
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
        case 'user-disabled':
          return 'Bu hesap askıya alınmış veya engellenmiştir.';
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          return 'E-posta veya şifre hatalı.';
        case 'invalid-phone-number':
          return 'Geçersiz telefon numarası (+90 5xxxxxxxxx).';
        case 'invalid-verification-code':
          return 'SMS doğrulama kodu hatalı.';
        case 'network-request-failed':
          return 'İnternet bağlantısı zayıf veya sunucuya ulaşılamadı. Bağlantınızı kontrol edip tekrar deneyin.';
        case 'account-exists-with-different-credential':
          return 'Bu e-posta adresi başka bir giriş yöntemiyle kayıtlı. E-posta ve şifrenizle giriş yapıp hesabınızı birleştirebilirsiniz.';
        case 'popup-closed-by-user':
        case 'cancelled-popup-request':
          return 'Giriş penceresi kapatıldı. İsterseniz tekrar deneyebilirsiniz.';
        case 'operation-not-allowed':
          if ((error.message ?? '').toLowerCase().contains('region')) {
            return 'Bu ülke/bölge (+90 TR) için SMS izni Firebase Console ayarlarından açılmalıdır.';
          }
          return 'Bu giriş yöntemi şu an sunucuda etkin değil. E-posta veya telefonla devam edebilirsiniz.';
        case 'too-many-requests':
          return 'Çok fazla deneme yapıldı. Lütfen biraz sonra tekrar deneyin.';
        case 'captcha-check-failed':
          return 'Güvenlik doğrulaması başarısız oldu. Lütfen tekrar deneyin.';
        case 'invalid-app-credential':
          return 'Uygulama doğrulaması reddedildi. Lütfen tekrar deneyin.';
        case 'billing-not-enabled':
          return 'SMS servisi şu an kullanılamıyor. Alternatif olarak e-posta ile giriş yapabilirsiniz.';
        default:
          return fallback;
      }
    }
    debugPrint('Auth error: $error');
    return 'Bağlantı veya sunucu kaynaklı bir sorun oluştu. Lütfen tekrar deneyin.';
  }

  Future<void> _quickDemoLogin(String email) async {
    if (_loading) return;
    _lastRetry = () => _quickDemoLogin(email);
    setState(() {
      _tabIndex = 0;
      _emailCtrl.text = email;
      _passwordCtrl.text = _demoPassword;
      _loading = true;
      _errorText = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .signInWithEmail(email: email, password: _demoPassword);
      if (mounted) _navigateAfterLogin();
    } catch (e) {
      if (mounted) {
        setState(
          () => _errorText = _mapAuthError(
            e,
            fallback: 'Demo girişi yapılamadı. Bilgileri kontrol edin.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitEmail() async {
    if (!(_emailFormKey.currentState?.validate() ?? false)) return;
    _lastRetry = _submitEmail;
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
    _lastRetry = _submitPhone;
    final phone = _cleanPhone(_phoneCtrl.text);
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      final repo = ref.read(authRepositoryProvider);
      if (!_otpSent) {
        await repo.requestPhoneOtp(phone);
        setState(() => _otpSent = true);
        _startCountdown();
      } else {
        await repo.verifyPhoneOtp(
          phoneE164: phone,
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

  Future<void> _resendOtp() async {
    final phone = _cleanPhone(_phoneCtrl.text);
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      await ref.read(authRepositoryProvider).requestPhoneOtp(phone);
      _startCountdown();
    } catch (e) {
      if (mounted) {
        setState(
          () => _errorText = _mapAuthError(
            e,
            fallback: 'SMS kodu tekrar gönderilemedi.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _signInProvider(String provider) async {
    _lastRetry = () => _signInProvider(provider);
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
      if (mounted) _navigateAfterLogin();
    } catch (e) {
      if (mounted) {
        setState(
          () => _errorText = _mapAuthError(
            e,
            fallback: 'Hızlı giriş tamamlanamadı.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showYoneticiyeOnerSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Yöneticinize Önerin',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Yöneticiniz henüz Bizim Blok kullanmıyorsa aşağıdaki hazır '
                'mesajı kopyalayıp WhatsApp veya e-posta ile iletebilirsiniz.',
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).scaffoldBackgroundColor,
                  borderRadius: AppRadius.controlBorder,
                  border: Border.all(color: Theme.of(ctx).dividerColor),
                ),
                child: const Text(_yoneticiyeOnerMetni),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    const ClipboardData(text: _yoneticiyeOnerMetni),
                  );
                  if (!ctx.mounted) return;
                  Navigator.of(ctx).pop();
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Tanıtım mesajı panoya kopyalandı.'),
                    ),
                  );
                },
                icon: const Icon(Icons.copy_outlined),
                label: const Text('Mesajı Kopyala'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showTedarikciInfoDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tedarikçi Girişi Bilgilendirmesi'),
        content: const Text(
          'Tedarikçi ve bakım firması hesapları şu an yalnızca hizmet '
          'verdiğiniz apartman/site yöneticisinin göndereceği davet koduyla '
          'oluşturulur.\n\n'
          'İlerleyen sürümlerde tedarikçilere özel ayrı web platformu '
          'üzerinden kendi kendine kayıt imkânı açılacaktır.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Kapat'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.push(RoutePaths.davetSahiplen);
            },
            child: const Text('Davet Kodum Var'),
          ),
        ],
      ),
    );
  }

  void _showTelefonKurtarmaDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Telefon Numaramı Kaybettim / Değiştirdim'),
        content: const Text(
          'E-posta adresiniz kayıtlıysa e-posta ve şifreyle giriş yapıp '
          'Profil → Güvenlik ekranından numaranızı güncelleyebilirsiniz.\n\n'
          'E-posta adresinize de erişemiyorsanız kimlik doğrulaması için '
          'destek ekibimize ulaşabilirsiniz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Kapat'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.push(RoutePaths.destek);
            },
            child: const Text('Desteğe Ulaş'),
          ),
        ],
      ),
    );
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_errorText!, style: TextStyle(color: c.dangerText)),
                  if (_lastRetry != null) ...[
                    const SizedBox(height: AppSpacing.xxs),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 36),
                        foregroundColor: c.dangerText,
                      ),
                      onPressed: _loading ? null : _lastRetry,
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Tekrar Dene'),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (_tabIndex == 0) _buildEmailForm() else _buildPhoneForm(),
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
                onPressed: _showTelefonKurtarmaDialog,
                child: const Text('Numaramı Değiştirdim'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _loading ? null : () => _signInProvider('google'),
                icon: const Icon(Icons.g_mobiledata_rounded, size: 22),
                label: const Text('Google'),
              ),
              OutlinedButton.icon(
                onPressed: _loading ? null : () => _signInProvider('apple'),
                icon: const Icon(Icons.apple, size: 20),
                label: const Text('Apple'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: AppRadius.controlBorder,
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Yeni yönetici misiniz?',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Kendi kendine kayıt yalnızca apartman/site yöneticilerine ve '
                  'yönetim firmalarına açıktır.',
                  style: TextStyle(fontSize: 12.5, color: c.secondaryText),
                ),
                const SizedBox(height: AppSpacing.xs),
                OutlinedButton.icon(
                  onPressed: () => context.push(RoutePaths.kayit),
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                  label: const Text('Yönetici Hesabı Oluştur'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: AppRadius.controlBorder,
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Malik, kiracı, sakin veya personel misiniz?',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Hesabınız yöneticiniz tarafından davet linki ile oluşturulur.',
                  style: TextStyle(fontSize: 12.5, color: c.secondaryText),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () => context.push(RoutePaths.davetSahiplen),
                      icon: const Icon(Icons.key_outlined),
                      label: const Text('Davet Kodum Var'),
                    ),
                    TextButton.icon(
                      onPressed: _showYoneticiyeOnerSheet,
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Yöneticime Öner'),
                    ),
                    TextButton.icon(
                      onPressed: _showTedarikciInfoDialog,
                      icon: const Icon(Icons.handyman_outlined),
                      label: const Text('Tedarikçi misiniz?'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: AppSpacing.xs),
              title: Text(
                'Bizim Blok yöneticilere ne kazandırır?',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: c.brandText,
                ),
              ),
              children: [
                _BenefitRow(
                  icon: Icons.visibility_outlined,
                  title: 'Tam şeffaflık',
                  desc:
                      'Aidat, kasa, banka ve fatura hareketleri tüm taraflar için anlaşılır ve denetlenebilir.',
                  color: c.secondaryText,
                ),
                const SizedBox(height: AppSpacing.xs),
                _BenefitRow(
                  icon: Icons.schedule_outlined,
                  title: 'Zamandan tasarruf',
                  desc:
                      'Otomatik aidat, dekont onayı, banka eşleştirme ve hazır raporlarla manuel takip biter.',
                  color: c.secondaryText,
                ),
                const SizedBox(height: AppSpacing.xs),
                _BenefitRow(
                  icon: Icons.gavel_outlined,
                  title: 'KMK uyumu',
                  desc:
                      'Dönem devri, ters kayıt, karar bağlantısı ve KVKK güvenliği ilk günden hazırdır.',
                  color: c.secondaryText,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: AppRadius.controlBorder,
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Theme(
              data: Theme.of(
                context,
              ).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                initiallyExpanded: false,
                tilePadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                ),
                childrenPadding: const EdgeInsets.fromLTRB(
                  AppSpacing.sm,
                  0,
                  AppSpacing.sm,
                  AppSpacing.sm,
                ),
                leading: Icon(
                  Icons.science_outlined,
                  size: 20,
                  color: c.brandText,
                ),
                title: Text(
                  'Demo Hızlı Giriş',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: c.brandText,
                  ),
                ),
                subtitle: Text(
                  '${_demoAccounts.length} test kullanıcısı — tıklayıp doğrudan giriş yapın',
                  style: TextStyle(fontSize: 12, color: c.secondaryText),
                ),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final account in _demoAccounts)
                          OutlinedButton.icon(
                            onPressed: _loading
                                ? null
                                : () => _quickDemoLogin(account.email),
                            icon: Icon(account.icon, size: 16),
                            label: Text(
                              account.label,
                              softWrap: true,
                              overflow: TextOverflow.visible,
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xs,
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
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
              obscureText: _obscurePassword,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                labelText: 'Şifre',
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
              hintText: '+90 532 123 45 67',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
            validator: (v) =>
                AppValidators.isValidTelefonTR(_cleanPhone(v ?? ''))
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
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: (_countdown > 0 || _loading) ? null : _resendOtp,
                  child: Text(
                    _countdown > 0
                        ? 'Tekrar gönder ($_countdown sn)'
                        : 'Kodu Tekrar Gönder',
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _tabIndex = 0;
                    _otpSent = false;
                    _errorText = null;
                  }),
                  child: const Text('E-posta ile dene'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  const _BenefitRow({
    required this.icon,
    required this.title,
    required this.desc,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String desc;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$title: ',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                TextSpan(text: desc),
              ],
            ),
            style: TextStyle(fontSize: 12.5, color: color),
          ),
        ),
      ],
    );
  }
}

class _DemoAccount {
  const _DemoAccount({
    required this.label,
    required this.email,
    required this.icon,
  });

  final String label;
  final String email;
  final IconData icon;
}
