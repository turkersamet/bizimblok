import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/validators.dart';
import '../auth_repository.dart';
import 'auth_card_scaffold.dart';

/// `/sifre-sifirla` — Şifre sıfırlama bağlantısı gönderme ekranı.
class SifreSifirlaPage extends ConsumerStatefulWidget {
  const SifreSifirlaPage({super.key});

  @override
  ConsumerState<SifreSifirlaPage> createState() => _SifreSifirlaPageState();
}

class _SifreSifirlaPageState extends ConsumerState<SifreSifirlaPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  bool _sent = false;
  bool _loading = false;
  String? _errorText;

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .sendPasswordResetEmail(_emailCtrl.text.trim());
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      debugPrint('Şifre sıfırlama hatası: $e');
      if (mounted) {
        setState(
          () => _errorText =
              'Sıfırlama bağlantısı şu an gönderilemedi. İnternet bağlantınızı '
              'kontrol edip tekrar deneyin.',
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
      title: 'Şifre Sıfırla',
      subtitle: 'Kayıtlı e-posta adresinize sıfırlama bağlantısı göndereceğiz.',
      showBack: true,
      child: _sent
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: c.successContainer,
                    borderRadius: AppRadius.controlBorder,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Eğer hesap mevcutsa şifre sıfırlama bağlantısı gönderildi.',
                        style: TextStyle(color: c.successText),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Güvenlik için yeni şifrenizle giriş yaptıktan sonra '
                        'Profil → Güvenlik ekranından diğer cihazlardaki '
                        'oturumlarınızı kapatabilirsiniz.',
                        style: TextStyle(fontSize: 12.5, color: c.successText),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  onPressed: () => context.go(RoutePaths.giris),
                  child: const Text('Giriş Ekranına Dön'),
                ),
              ],
            )
          : Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_errorText != null) ...[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: c.dangerContainer,
                        borderRadius: AppRadius.controlBorder,
                      ),
                      child: Text(
                        _errorText!,
                        style: TextStyle(color: c.dangerText),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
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
                  const SizedBox(height: AppSpacing.md),
                  FilledButton(
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Bağlantı Gönder'),
                  ),
                ],
              ),
            ),
    );
  }
}
