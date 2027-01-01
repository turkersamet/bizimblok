import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../kisiler/screens/kisiler_page.dart';

final davetKabulOzetiProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, yapiId) async {
      return ref
          .read(apiClientProvider)
          .callRpc(
            'davetKabulOzeti',
            body: <String, dynamic>{'yapiId': yapiId},
          );
    });

/// `/yapi/:yapiId/davetler` — Canlı `davetOlustur` akışı ile davet kodu üretimi.
class YapiDavetlerPage extends ConsumerStatefulWidget {
  const YapiDavetlerPage({super.key, required this.yapiId});

  final String yapiId;

  @override
  ConsumerState<YapiDavetlerPage> createState() => _YapiDavetlerPageState();
}

class _YapiDavetlerPageState extends ConsumerState<YapiDavetlerPage> {
  final _hedefCtrl = TextEditingController();
  String? _secilenKisiId;
  bool _sending = false;
  String? _olusanKod;
  String? _error;

  @override
  void dispose() {
    _hedefCtrl.dispose();
    super.dispose();
  }

  Future<void> _olustur() async {
    final hedef = _hedefCtrl.text.trim();
    if (_secilenKisiId == null || hedef.isEmpty) {
      setState(() => _error = 'Kişi seçin ve e-posta/telefon girin.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
      _olusanKod = null;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'davetOlustur',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'kisiId': _secilenKisiId,
              'hedef': hedef,
            },
          );
      if (mounted) {
        setState(() {
          _olusanKod = (res['davetKodu'] ?? res['code'] ?? res['davetId'])
              ?.toString();
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);
    final kisiler = ref.watch(kisilerOzetProvider(widget.yapiId)).value ?? [];
    final ozet = ref.watch(davetKabulOzetiProvider(widget.yapiId)).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Davetler'),
        actions: [
          IconButton(
            tooltip: 'Çift Davet Eşleşme Kontrolü',
            icon: const Icon(Icons.verified_outlined),
            onPressed: () async {
              try {
                final res = await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'ciftDavetEslesmeKontrol',
                      body: <String, dynamic>{'yapiId': widget.yapiId},
                    );
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Aktif Rol: ${res['toplamAktifRol'] ?? 0} · Çift Rol Eşleşen Profil: ${res['ciftRolEslesenProfilSayisi'] ?? 0} · Tekillik: Korundu',
                    ),
                  ),
                );
              } on ApiException catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(e.userMessage)));
                }
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (ozet != null) ...[
                    Card(
                      child: Padding(
                        padding: AppSpacing.cardPadding,
                        child: Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: AppSpacing.xs,
                          children: [
                            Text(
                              'Kabul Oranı: %${ozet['kabulOraniYuzde'] ?? 0}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text('Toplam: ${ozet['toplamDavet'] ?? 0}'),
                            Text('Kabul: ${ozet['kabulEdilen'] ?? 0}'),
                            Text('Bekleyen: ${ozet['bekleyen'] ?? 0}'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  Card(
                    child: Padding(
                      padding: AppSpacing.cardPadding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Yeni Davet Oluştur',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          DropdownButtonFormField<String>(
                            initialValue: _secilenKisiId,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Kişi',
                            ),
                            items: kisiler
                                .map(
                                  (k) => DropdownMenuItem(
                                    value: k.id,
                                    child: Text(
                                      k.adi,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) =>
                                setState(() => _secilenKisiId = v),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextField(
                            controller: _hedefCtrl,
                            decoration: const InputDecoration(
                              labelText: 'E-posta veya Telefon (+90...)',
                              prefixIcon: Icon(Icons.send_outlined),
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              _error!,
                              style: TextStyle(color: c.dangerText),
                            ),
                          ],
                          if (_olusanKod != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              decoration: BoxDecoration(
                                color: c.successContainer,
                                borderRadius: AppRadius.controlBorder,
                              ),
                              child: Wrap(
                                spacing: AppSpacing.sm,
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  SelectableText(
                                    'Kod: $_olusanKod',
                                    style: TextStyle(
                                      color: c.successText,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => Clipboard.setData(
                                      ClipboardData(text: _olusanKod!),
                                    ),
                                    icon: const Icon(Icons.copy, size: 16),
                                    label: const Text('Kopyala'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          FilledButton.icon(
                            onPressed: _sending ? null : _olustur,
                            icon: const Icon(Icons.person_add_outlined),
                            label: Text(
                              _sending ? 'Oluşturuluyor...' : 'Davet Kodu Üret',
                            ),
                          ),
                        ],
                      ),
                    ),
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
