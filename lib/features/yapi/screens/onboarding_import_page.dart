import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';

/// `/onboarding-import` — Faz 3.5 Toplu Veri Aktarımı (dry-run kontrolü +
/// canlı içe aktarma).
class OnboardingImportPage extends ConsumerStatefulWidget {
  const OnboardingImportPage({super.key, required this.yapiId});

  final String yapiId;

  @override
  ConsumerState<OnboardingImportPage> createState() =>
      _OnboardingImportPageState();
}

class _OnboardingImportPageState extends ConsumerState<OnboardingImportPage> {
  final _ctrl = TextEditingController();
  bool _busy = false;
  String? _statusMsg;
  bool _isError = false;
  List<Map<String, dynamic>> _hatalar = const [];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _parseRows() {
    final rows = <Map<String, dynamic>>[];
    for (final line in _ctrl.text.split(RegExp(r'\r?\n'))) {
      final t = line.trim();
      if (t.isEmpty) continue;
      final parts = t.split(';');
      rows.add(<String, dynamic>{
        'bolumNumarasi': parts[0].trim(),
        'kapiNumarasi': parts.length > 1 ? parts[1].trim() : parts[0].trim(),
        'arsaPayi': parts.length > 2 ? parts[2].trim() : '1',
      });
    }
    return rows;
  }

  Future<void> _calistir({required bool dryRun}) async {
    final satirlar = _parseRows();
    if (satirlar.isEmpty) {
      setState(() {
        _statusMsg = 'Önce en az 1 satır girin (bolumNo;kapiNo;arsaPayi).';
        _isError = true;
      });
      return;
    }
    setState(() {
      _busy = true;
      _statusMsg = null;
      _hatalar = const [];
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'onboardingIceAktar',
            mutasyonMu: true,
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'satirlar': satirlar,
              'dryRun': dryRun,
            },
          );
      final rawErr = (res['hatalar'] as List?) ?? const [];
      if (mounted) {
        setState(() {
          _hatalar = rawErr.whereType<Map<String, dynamic>>().toList();
          _statusMsg = dryRun
              ? 'Önizleme tamamlandı: ${res['eklenenAdet']} geçerli satır, ${_hatalar.length} hatalı.'
              : 'İçe aktarım tamamlandı: ${res['eklenenAdet']} eklendi, ${res['atlananAdet']} mevcut/atlandı.';
          _isError = _hatalar.isNotEmpty;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _statusMsg = e.userMessage;
          _isError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Toplu Veri Aktarımı')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Card(
                child: Padding(
                  padding: AppSpacing.cardPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Bölüm İçe Aktar (Dry-Run Destekli)',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Her satır: bolumNo;kapiNo;arsaPayi',
                        style: AppTypography.meta(c.secondaryText),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextField(
                        controller: _ctrl,
                        maxLines: 6,
                        decoration: const InputDecoration(
                          labelText: 'CSV Satırları',
                          hintText: '1;1A;100\n2;2A;100',
                        ),
                      ),
                      if (_statusMsg != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          _statusMsg!,
                          style: TextStyle(
                            color: _isError ? c.dangerText : c.successText,
                          ),
                        ),
                      ],
                      for (final h in _hatalar)
                        Text(
                          'Satır ${h['satir']}: ${h['hata']}',
                          style: AppTypography.meta(c.dangerText),
                        ),
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _calistir(dryRun: true),
                            icon: const Icon(Icons.preview_outlined),
                            label: const Text('Önizle (Dry-Run)'),
                          ),
                          FilledButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _calistir(dryRun: false),
                            icon: const Icon(Icons.upload_outlined),
                            label: const Text('İçe Aktar'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
