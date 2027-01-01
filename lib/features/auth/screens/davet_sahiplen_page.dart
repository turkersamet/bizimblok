import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_models.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../auth_repository.dart';
import 'auth_card_scaffold.dart';

/// `/davet-sahiplen` — URL fragment `#code=` desteği, davet önizleme,
/// sahiplenme ve yanlış kişi/daire durumunda gerekçeli reddetme ekranı.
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
  bool _isError = false;
  bool _checking = false;
  bool _submitting = false;
  Map<String, dynamic>? _preview;

  @override
  void initState() {
    super.initState();
    final fragmentCode = _extractFragmentCode();
    _codeCtrl = TextEditingController(
      text: widget.initialCode ?? fragmentCode ?? '',
    );
  }

  /// URL fragment (`#code=XYZ`) değerini güvenli biçimde okur.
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

  String _durumAciklamasi(String? durum) => switch (durum) {
    'kullanildi' =>
      'Bu davet kodu daha önce kullanılmış. Hesabınıza giriş yapın veya yöneticinizden yeni davet isteyin.',
    'iptalEdildi' =>
      'Bu davet kodu iptal edilmiş. Lütfen yöneticinizden yeni davet kodu isteyin.',
    'suresiDoldu' =>
      'Bu davet kodunun süresi dolmuş. Lütfen yöneticinizden yeni davet kodu isteyin.',
    'limitAsildi' =>
      'Güvenlik nedeniyle deneme limiti aşılmış ve kod iptal edilmiş. Yöneticinizden yeni davet isteyin.',
    _ => '',
  };

  Future<void> _previewCode() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _checking = true;
      _statusMessage = null;
      _isError = false;
      _preview = null;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'davetKoduSorgula',
            body: <String, dynamic>{'davetKodu': _codeCtrl.text.trim()},
          );
      if (!mounted) return;
      final durum = res['durum'] as String?;
      setState(() {
        _preview = res;
        if (durum != 'gecerli') {
          _statusMessage = _durumAciklamasi(durum);
          _isError = true;
        }
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = e.userMessage;
          _isError = true;
        });
      }
    } catch (e) {
      debugPrint('Davet kodu kontrol hatası: $e');
      if (mounted) {
        setState(() {
          _statusMessage =
              'Davet kodu şu an kontrol edilemedi. İnternet bağlantınızı kontrol edip tekrar deneyin.';
          _isError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _submitAccept() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'davetDogrulaVeSahiplen',
            body: <String, dynamic>{'davetKodu': _codeCtrl.text.trim()},
          );
      await ref.read(authRepositoryProvider).refreshIdTokenClaims();
      if (mounted) context.go(RoutePaths.yapilar);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = e.userMessage;
          _isError = true;
        });
      }
    } catch (e) {
      debugPrint('Davet doğrulama hatası: $e');
      if (mounted) {
        setState(() {
          _statusMessage =
              'Davet doğrulanamadı. Lütfen bağlantınızı kontrol edip tekrar deneyin.';
          _isError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _confirmReject() async {
    final gerekceCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Daveti Reddet'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Bu davet yanlış daireye veya yanlış kişiye gönderildiyse '
              'reddedebilirsiniz. Kod iptal edilir ve denetim kaydına işlenir.',
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: gerekceCtrl,
              decoration: const InputDecoration(
                labelText: 'Gerekçe (isteğe bağlı)',
                hintText: 'Örn. Bu daire bana ait değil',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Daveti Reddet'),
          ),
        ],
      ),
    );
    final gerekce = gerekceCtrl.text.trim();
    gerekceCtrl.dispose();
    if (confirmed != true || !mounted) return;

    setState(() {
      _submitting = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'davetReddet',
            body: <String, dynamic>{
              'davetKodu': _codeCtrl.text.trim(),
              if (gerekce.isNotEmpty) 'gerekce': gerekce,
            },
          );
      if (mounted) {
        setState(() {
          _preview = null;
          _statusMessage =
              'Davet reddedildi ve iptal edildi. Yöneticiniz yeni davet gönderebilir.';
          _isError = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = e.userMessage;
          _isError = true;
        });
      }
    } catch (e) {
      debugPrint('Davet reddetme hatası: $e');
      if (mounted) {
        setState(() {
          _statusMessage =
              'Davet reddedilemedi. Lütfen bağlantınızı kontrol edip tekrar deneyin.';
          _isError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final previewGecerli = _preview != null && _preview!['durum'] == 'gecerli';
    final roller = ((_preview?['roller'] as List?) ?? const <dynamic>[])
        .map((e) => e.toString())
        .toList();

    return AuthCardScaffold(
      title: 'Davet Kodu ile Katıl',
      subtitle:
          'Yöneticinizden aldığınız davet kodunu girin; kabul etmeden önce '
          'hangi yapıya ait olduğunu kontrol edebilirsiniz.',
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
                  : 'En az 6 karakterlik geçerli kod girin.',
              onChanged: (_) {
                if (_preview != null) setState(() => _preview = null);
              },
            ),
            if (_preview != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: AppRadius.controlBorder,
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Yapı: ${_preview!['yapiAdi'] ?? '-'}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text('Kişi: ${_preview!['kisiMaskeliAdi'] ?? '***'}'),
                    if (roller.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      Wrap(
                        spacing: AppSpacing.xxs,
                        runSpacing: AppSpacing.xxs,
                        children: roller
                            .map((r) => Chip(label: Text(r)))
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (_statusMessage != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: _isError ? c.warningContainer : c.successContainer,
                  borderRadius: AppRadius.controlBorder,
                ),
                child: Text(
                  _statusMessage!,
                  style: TextStyle(
                    color: _isError ? c.warningText : c.successText,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            if (previewGecerli) ...[
              FilledButton(
                onPressed: _submitting ? null : _submitAccept,
                child: Text(
                  _submitting ? 'Doğrulanıyor...' : 'Bu Daveti Kabul Et',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              OutlinedButton.icon(
                onPressed: _submitting ? null : _confirmReject,
                icon: const Icon(Icons.close),
                label: const Text('Bana Ait Değil / Reddet'),
              ),
            ] else ...[
              FilledButton(
                onPressed: (_submitting || _checking) ? null : _submitAccept,
                child: Text(_submitting ? 'Doğrulanıyor...' : 'Daveti Doğrula'),
              ),
              const SizedBox(height: AppSpacing.xs),
              OutlinedButton.icon(
                onPressed: (_checking || _submitting) ? null : _previewCode,
                icon: const Icon(Icons.search_outlined),
                label: Text(
                  _checking ? 'Kontrol ediliyor...' : 'Önce Kodu Kontrol Et',
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: () => context.go(RoutePaths.giris),
                  child: const Text('Girişe Dön'),
                ),
                TextButton(
                  onPressed: () => context.go(RoutePaths.baslangic),
                  child: const Text('Başlangıca Dön'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
