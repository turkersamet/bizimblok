import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/validators.dart';
import '../auth_repository.dart';
import 'auth_card_scaffold.dart';

/// `/kayit` — Yeni kullanıcı kaydı ve KVKK sürüm onay kutuları.
class KayitPage extends ConsumerStatefulWidget {
  const KayitPage({super.key});

  @override
  ConsumerState<KayitPage> createState() => _KayitPageState();
}

class _KayitPageState extends ConsumerState<KayitPage> {
  static const String _aydinlatmaVersiyon = 'v1.0';
  static const String _acikRizaVersiyon = 'v1.0';

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _kvkkAccepted = false;
  bool _rizaAccepted = false;
  bool _loading = false;
  String? _errorText;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_kvkkAccepted || !_rizaAccepted) {
      setState(
        () => _errorText =
            'Devam etmek için KVKK ve kullanım onayları zorunludur.',
      );
      return;
    }

    setState(() {
      _loading = true;
      _errorText = null;
    });

    try {
      await ref
          .read(authRepositoryProvider)
          .registerWithEmail(
            email: _emailCtrl.text.trim(),
            password: _passwordCtrl.text,
            fullName: _nameCtrl.text.trim(),
            aydinlatmaVersiyonu: _aydinlatmaVersiyon,
            acikRizaVersiyonu: _acikRizaVersiyon,
          );
      if (mounted) context.go(RoutePaths.baslangic);
    } catch (e, st) {
      debugPrint('Kayıt hatası: $e\n$st');
      if (mounted) {
        setState(() => _errorText = 'Kayıt tamamlanamadı: $e');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;

    return AuthCardScaffold(
      title: 'Hesap Oluştur',
      subtitle: 'Hızlı kurulumla 5 dakikada yapınızı yönetmeye başlayın.',
      showBack: true,
      child: Form(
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
                child: Text(_errorText!, style: TextStyle(color: c.dangerText)),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Ad Soyad',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (v) => (v != null && v.trim().length >= 3)
                  ? null
                  : 'En az 3 karakter girin.',
            ),
            const SizedBox(height: AppSpacing.sm),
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
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Şifre (min 10 karakter)',
                prefixIcon: Icon(Icons.lock_outline),
              ),
              validator: (v) => (v != null && v.length >= 10)
                  ? null
                  : 'Şifre en az 10 karakter olmalıdır.',
            ),
            const SizedBox(height: AppSpacing.sm),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _kvkkAccepted,
              onChanged: (v) => setState(() => _kvkkAccepted = v ?? false),
              title: const Text(
                'KVKK Aydınlatma Metnini ($_aydinlatmaVersiyon) okudum.',
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _rizaAccepted,
              onChanged: (v) => setState(() => _rizaAccepted = v ?? false),
              title: const Text(
                'Açık Rıza ve Kullanım Koşullarını ($_acikRizaVersiyon) kabul ediyorum.',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: _loading ? null : _submit,
              child: const Text('Kayıt Ol'),
            ),
          ],
        ),
      ),
    );
  }
}
