import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_models.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import 'auth_card_scaffold.dart';

/// `/davet-sahiplen` — URL fragment `#code=` desteği ile davet sahiplenme ekranı.
class DavetSahiplenPage extends ConsumerStatefulWidget {
  const DavetSahiplenPage({super.key, this.initialCode});

  final String? initialCode;

  @override
  ConsumerState<DavetSahiplenPage> createState() => _DavetSahiplenPageState();
}

class _DavetSahiplenPageState extends ConsumerState<DavetSahiplenPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeCtrl;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    final fragmentCode = _extractFragmentCode();
    _codeCtrl = TextEditingController(
      text: widget.initialCode ?? fragmentCode ?? '',
    );
  }

  /// URL fragment (`#code=XYZ`) değerini güvenli biçimde okur.
  /// Web ortamında history.replaceState ile temizleme Auth/Web adaptöründe yapılır.
  String? _extractFragmentCode() {
    final fragment = Uri.base.fragment;
    if (fragment.isEmpty) return null;
    final params = Uri.splitQueryString(fragment);
    final code = params['code']?.trim();
    return (code != null && code.isNotEmpty) ? code : null;
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  bool _submitting = false;

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _statusMessage = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'davetDogrulaVeSahiplen',
            body: <String, dynamic>{'davetKodu': _codeCtrl.text.trim()},
          );
      if (mounted) context.go(RoutePaths.yapilar);
    } on ApiException catch (e) {
      if (mounted) setState(() => _statusMessage = e.userMessage);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;

    return AuthCardScaffold(
      title: 'Davet Kodu ile Katıl',
      subtitle: 'Yöneticinizden aldığınız davet kodunu aşağıya girin.',
      showBack: true,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _codeCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Davet Kodu',
                prefixIcon: Icon(Icons.key_outlined),
              ),
              validator: (v) => (v != null && v.trim().length >= 6)
                  ? null
                  : 'Geçerli kod girin.',
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: c.warningContainer,
                  borderRadius: AppRadius.controlBorder,
                ),
                child: Text(
                  _statusMessage!,
                  style: TextStyle(color: c.warningText),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: Text(_submitting ? 'Doğrulanıyor...' : 'Daveti Doğrula'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextButton(
              onPressed: () => context.go(RoutePaths.baslangic),
              child: const Text('Başlangıca Dön'),
            ),
          ],
        ),
      ),
    );
  }
}
