import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';
import '../../../core/widgets/app_state_views.dart';

final yapiPosProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, yapiId) async {
      final res = await ref
          .read(apiClientProvider)
          .callRpc('yapiPosGetir', body: <String, dynamic>{'yapiId': yapiId});
      return (res['pos'] as Map<String, dynamic>?) ?? const {};
    });

final odemeNiyetleriProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'odemeNiyetleriListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/yapi/:yapiId/ayarlar/sanal-pos` — Faz 2.5 Sanal POS (6493) ayarları
/// ve ödeme niyeti geçmişi.
class SanalPosAyarPage extends ConsumerStatefulWidget {
  const SanalPosAyarPage({super.key, required this.yapiId});

  final String yapiId;

  @override
  ConsumerState<SanalPosAyarPage> createState() => _SanalPosAyarPageState();
}

class _SanalPosAyarPageState extends ConsumerState<SanalPosAyarPage> {
  String _saglayici = 'iyzico';
  String _mod = 'kapali';
  String _komisyon = 'yapi';
  bool _aktifMi = false;
  bool _initialized = false;
  bool _saving = false;
  String? _statusMsg;
  bool _isError = false;

  void _syncInitial(Map<String, dynamic> pos) {
    if (_initialized || pos.isEmpty) return;
    _initialized = true;
    _saglayici = (pos['saglayici'] as String?) ?? 'iyzico';
    _mod = (pos['mod'] as String?) ?? 'kapali';
    _komisyon = (pos['komisyon_yansitma'] as String?) ?? 'yapi';
    _aktifMi = pos['aktif_mi'] == true;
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
            'yapiPosYapilandir',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'saglayici': _saglayici,
              'mod': _mod,
              'komisyonYansitma': _komisyon,
              'aktifMi': _aktifMi,
            },
          );
      ref.invalidate(yapiPosProvider(widget.yapiId));
      if (mounted) {
        setState(() {
          _statusMsg = 'Sanal POS ayarları kaydedildi.';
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

  Future<void> _simulasyonOdemeBaslat() async {
    final tutarCtrl = TextEditingController(text: '500');
    int taksit = 1;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Sanal POS Test Ödemesi (Simülasyon)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Gerçek kart çekimi yapılmaz. Ödeme niyeti test/simülasyon '
                  'olarak veritabanına kaydedilir.',
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: tutarCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Tutar (TL)'),
                ),
                const SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<int>(
                  initialValue: taksit,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Taksit'),
                  items: const [
                    DropdownMenuItem(value: 1, child: Text('Tek Çekim')),
                    DropdownMenuItem(value: 3, child: Text('3 Taksit')),
                    DropdownMenuItem(value: 6, child: Text('6 Taksit')),
                    DropdownMenuItem(value: 12, child: Text('12 Taksit')),
                  ],
                  onChanged: (v) {
                    if (v != null) setModalState(() => taksit = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simülasyonu Başlat'),
            ),
          ],
        ),
      ),
    );
    final tutarKurus = parseTLToKurus(tutarCtrl.text.trim());
    tutarCtrl.dispose();
    if (ok != true || tutarKurus == null || tutarKurus <= 0) return;

    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'sanalPosOdemeBaslat',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'tahakkukIdleri': const <String>[],
              'tutarKurus': tutarKurus,
              'taksit': taksit,
            },
          );
      ref.invalidate(odemeNiyetleriProvider(widget.yapiId));
      if (mounted) {
        final niyetId = res['niyetId'] ?? '-';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Simülasyon ödeme niyeti oluşturuldu (ID: $niyetId, gerçek çekim yapılmadı).',
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final posAsync = ref.watch(yapiPosProvider(widget.yapiId));
    final niyetlerAsync = ref.watch(odemeNiyetleriProvider(widget.yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Sanal POS Ayarları')),
      body: SafeArea(
        child: posAsync.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(yapiPosProvider(widget.yapiId)),
          ),
          data: (pos) {
            _syncInitial(pos);
            return SingleChildScrollView(
              padding: EdgeInsets.all(pad),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: c.warningContainer,
                          borderRadius: AppRadius.controlBorder,
                        ),
                        child: Text(
                          'Not: Gerçek 3DS tahsilat için lisanslı 6493 ödeme '
                          'sağlayıcı anahtarı (iyzico/PayTR/Param) ve webhook '
                          'sırrı tanımlanmalıdır.',
                          style: TextStyle(color: c.warningText),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Card(
                        child: Padding(
                          padding: AppSpacing.cardPadding,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              DropdownButtonFormField<String>(
                                initialValue: _saglayici,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Sağlayıcı',
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'iyzico',
                                    child: Text('iyzico'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'paytr',
                                    child: Text('PayTR'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'param',
                                    child: Text('Param'),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) setState(() => _saglayici = v);
                                },
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              DropdownButtonFormField<String>(
                                initialValue: _mod,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Çalışma Modu',
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'kapali',
                                    child: Text('Kapalı'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'test',
                                    child: Text('Test (Sandbox)'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'canli',
                                    child: Text('Canlı'),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) setState(() => _mod = v);
                                },
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              DropdownButtonFormField<String>(
                                initialValue: _komisyon,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Komisyon Yansıtma',
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'yapi',
                                    child: Text('Yapı karşılar'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'odeyen',
                                    child: Text('Ödeyen karşılar'),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) setState(() => _komisyon = v);
                                },
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Sanal POS Etkin'),
                                value: _aktifMi,
                                onChanged: (v) => setState(() => _aktifMi = v),
                              ),
                              if (_statusMsg != null) ...[
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  _statusMsg!,
                                  style: TextStyle(
                                    color: _isError
                                        ? c.dangerText
                                        : c.successText,
                                  ),
                                ),
                              ],
                              const SizedBox(height: AppSpacing.sm),
                              FilledButton.icon(
                                onPressed: _saving ? null : _kaydet,
                                icon: const Icon(Icons.save_outlined),
                                label: Text(
                                  _saving ? 'Kaydediliyor...' : 'Kaydet',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      niyetlerAsync.maybeWhen(
                        data: (items) => Card(
                          child: Padding(
                            padding: AppSpacing.cardPadding,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Wrap(
                                  spacing: AppSpacing.sm,
                                  runSpacing: AppSpacing.xxs,
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      'Ödeme Niyetleri',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: _simulasyonOdemeBaslat,
                                      icon: const Icon(
                                        Icons.science_outlined,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        'Test Ödeme Başlat (Simülasyon)',
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () async {
                                        try {
                                          final res = await ref
                                              .read(apiClientProvider)
                                              .callRpc(
                                                'odemeNiyetiDurumKontrolCron',
                                              );
                                          ref.invalidate(
                                            odemeNiyetleriProvider(
                                              widget.yapiId,
                                            ),
                                          );
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Zaman aşımına düşürülen: ${res['zamanAsimiAdet'] ?? 0}',
                                                ),
                                              ),
                                            );
                                          }
                                        } on ApiException catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(e.userMessage),
                                              ),
                                            );
                                          }
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.sync_outlined,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        'Bekleyenleri Kontrol Et',
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                if (items.isEmpty)
                                  Text(
                                    'Henüz çevrimiçi ödeme denemesi yok.',
                                    style: AppTypography.meta(c.secondaryText),
                                  )
                                else
                                  ...items.map((n) {
                                    final tutar =
                                        (n['tutar_kurus'] as num?)?.toInt() ??
                                        0;
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: AppSpacing.xxs,
                                      ),
                                      child: Wrap(
                                        spacing: AppSpacing.sm,
                                        runSpacing: AppSpacing.xxs,
                                        alignment: WrapAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            formatKurusTL(tutar),
                                            style: AppTypography.money(
                                              c.brandText,
                                            ),
                                          ),
                                          AppStatusChip(
                                            label:
                                                (n['durum'] as String?) ?? '-',
                                            tone: AppStatusTone.info,
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                              ],
                            ),
                          ),
                        ),
                        orElse: () => const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
