import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_badges.dart';

/// `/yapi/:yapiId/ayarlar` — Yapı ayarları ve canlı `yapiAyarlariGuncelle` kaydı.
class YapiAyarlarPage extends ConsumerStatefulWidget {
  const YapiAyarlarPage({super.key, required this.yapiId});

  final String yapiId;

  @override
  ConsumerState<YapiAyarlarPage> createState() => _YapiAyarlarPageState();
}

class _YapiAyarlarPageState extends ConsumerState<YapiAyarlarPage> {
  final _vergiNoCtrl = TextEditingController();
  final _adresCtrl = TextEditingController();
  bool _saving = false;
  String? _statusMsg;
  bool _isError = false;

  @override
  void dispose() {
    _vergiNoCtrl.dispose();
    _adresCtrl.dispose();
    super.dispose();
  }

  Future<void> _kaydet() async {
    setState(() {
      _saving = true;
      _statusMsg = null;
      _isError = false;
    });
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'yapiAyarlariGuncelle',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              if (_vergiNoCtrl.text.trim().isNotEmpty)
                'vergiNo': _vergiNoCtrl.text.trim(),
              if (_adresCtrl.text.trim().isNotEmpty)
                'adres': _adresCtrl.text.trim(),
            },
          );
      if (mounted) {
        setState(() {
          _statusMsg = 'Yapı ayarları güncellendi.';
          _isError = false;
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
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final flags = ref.watch(featureFlagsProvider);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Yapı Ayarları')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: AppSpacing.cardPadding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Kurumsal Bilgiler',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextField(
                            controller: _vergiNoCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Vergi No (Opsiyonel)',
                              prefixIcon: Icon(Icons.badge_outlined),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextField(
                            controller: _adresCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Açık Adres (Opsiyonel)',
                              prefixIcon: Icon(Icons.location_on_outlined),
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
                          const SizedBox(height: AppSpacing.md),
                          FilledButton.icon(
                            onPressed: _saving ? null : _kaydet,
                            icon: const Icon(Icons.save_outlined),
                            label: Text(
                              _saving ? 'Kaydediliyor...' : 'Ayarları Kaydet',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Card(
                    child: ListTile(
                      title: const Text('Otomatik Gecikme Faizi'),
                      subtitle: Text(
                        flags.faz2OtomasyonAktif
                            ? 'Gece faiz motoru aktif.'
                            : 'Otomatik faiz Faz 2 ile aktifleşecektir.',
                      ),
                      trailing: AppStatusChip(
                        label: flags.faz2OtomasyonAktif
                            ? 'Aktif'
                            : "Faz 2'de aktif",
                        tone: flags.faz2OtomasyonAktif
                            ? AppStatusTone.success
                            : AppStatusTone.neutral,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Card(
                    child: ListTile(
                      title: const Text('Avans Havuzu (Fazla Ödeme)'),
                      subtitle: Text(
                        flags.faz2OtomasyonAktif
                            ? 'Fazla ödemeler avans havuzuna aktarılır.'
                            : 'Fazla ödeme Faz 2 ile aktifleşecektir.',
                      ),
                      trailing: AppStatusChip(
                        label: flags.faz2OtomasyonAktif
                            ? 'Aktif'
                            : "Faz 2'de aktif",
                        tone: flags.faz2OtomasyonAktif
                            ? AppStatusTone.success
                            : AppStatusTone.neutral,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.credit_card_outlined),
                      title: const Text('Sanal POS Ayarları (6493)'),
                      subtitle: const Text(
                        'Online tahsilat sağlayıcısı ve ödeme niyetleri',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(
                        '/yapi/${widget.yapiId}/ayarlar/sanal-pos',
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.upload_file_outlined),
                      title: const Text('Toplu Veri Aktarımı'),
                      subtitle: const Text(
                        'Dry-run doğrulamalı bölüm içe aktarma',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(
                        '/onboarding-import?yapiId=${widget.yapiId}',
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Yapı ID: ${widget.yapiId}',
                    style: AppTypography.meta(c.secondaryText),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
