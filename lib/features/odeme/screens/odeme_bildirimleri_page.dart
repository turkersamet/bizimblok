import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_state_views.dart';
import '../../finans/screens/finans_ozet_page.dart';
import '../../yapi/screens/yapi_detay_page.dart';
import '../models/odeme_bildirimi.dart';
import '../services/dekont_service.dart';
import '../widgets/odeme_bildirimi_karti.dart';

final odemeBildirimleriProvider = FutureProvider.autoDispose
    .family<List<OdemeBildirimi>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<OdemeBildirimi>(
            'odemeBildirimleriListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: OdemeBildirimi.fromSnakeJson,
          );
      return page.items;
    });

/// `/yapi/:yapiId/odeme-bildirimleri` — Dekontlu ödeme bildirimleri onay kuyruğu.
class OdemeBildirimleriPage extends ConsumerWidget {
  const OdemeBildirimleriPage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _onayla(
    BuildContext context,
    WidgetRef ref,
    OdemeBildirimi b,
  ) async {
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'odemeBildirimiOnayla',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'bildirimId': b.id,
              'onaylaMi': true,
            },
          );
      ref.invalidate(odemeBildirimleriProvider(yapiId));
      ref.invalidate(finansOzetProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _reddet(
    BuildContext context,
    WidgetRef ref,
    OdemeBildirimi b,
  ) async {
    final reasonCtrl = TextEditingController();
    const hazirGerekceler = <String>[
      'Okunaksız',
      'Eksik tutar',
      'Yanlış hesap',
      'Mükerrer',
    ];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Bildirimi Reddet'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xxs,
                  children: [
                    for (final g in hazirGerekceler)
                      ChoiceChip(
                        label: Text(g),
                        selected: reasonCtrl.text.trim() == g,
                        onSelected: (selected) {
                          setDlg(() {
                            reasonCtrl.text = selected ? g : '';
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: reasonCtrl,
                  onChanged: (_) => setDlg(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Ret Nedeni (Zorunlu)',
                    hintText: 'Örn: Dekont okunmuyor',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: reasonCtrl.text.trim().isEmpty
                  ? null
                  : () => Navigator.of(ctx).pop(true),
              child: const Text('Reddet'),
            ),
          ],
        ),
      ),
    );
    final reason = reasonCtrl.text.trim();
    reasonCtrl.dispose();
    if (confirmed != true || reason.isEmpty) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'odemeBildirimiOnayla',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'bildirimId': b.id,
              'onaylaMi': false,
              'retNedeni': reason,
            },
          );
      ref.invalidate(odemeBildirimleriProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _dekontuGor(
    BuildContext context,
    WidgetRef ref,
    OdemeBildirimi b,
  ) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'dekontUrlGetir',
            body: <String, dynamic>{'yapiId': yapiId, 'bildirimId': b.id},
          );
      final urlStr = res['url'] as String?;
      if (urlStr == null || urlStr.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Dekont bağlantısı alınamadı.')),
          );
        }
        return;
      }
      final uri = Uri.parse(urlStr);
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dekont bağlantısı açılamadı.')),
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _yeniBildirim(BuildContext context, WidgetRef ref) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _YeniBildirimSheet(yapiId: yapiId),
    );
    if (ok == true) {
      ref.invalidate(odemeBildirimleriProvider(yapiId));
      ref.invalidate(finansOzetProvider(yapiId));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncList = ref.watch(odemeBildirimleriProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ödeme Bildirimleri'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(odemeBildirimleriProvider(yapiId)),
          ),
        ],
      ),
      body: SafeArea(
        child: asyncList.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(odemeBildirimleriProvider(yapiId)),
          ),
          data: (list) {
            if (list.isEmpty) {
              return AppEmptyState(
                title: 'Bekleyen ödeme bildirimi yok.',
                description:
                    'Sakinlerin dekontlu ödeme bildirimleri burada listelenir.',
                icon: Icons.receipt_long_outlined,
                actionLabel: 'Ödeme Bildirimi Oluştur',
                onAction: () => _yeniBildirim(context, ref),
              );
            }
            return ListView.separated(
              padding: EdgeInsets.all(pad),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) => OdemeBildirimiKarti(
                bildirim: list[i],
                onApprove: () => _onayla(context, ref, list[i]),
                onReject: () => _reddet(context, ref, list[i]),
                onViewDekont: list[i].dekontPath?.isNotEmpty == true
                    ? () => _dekontuGor(context, ref, list[i])
                    : null,
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _yeniBildirim(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Bildirim Ekle'),
      ),
    );
  }
}

class _YeniBildirimSheet extends ConsumerStatefulWidget {
  const _YeniBildirimSheet({required this.yapiId});

  final String yapiId;

  @override
  ConsumerState<_YeniBildirimSheet> createState() => _YeniBildirimSheetState();
}

class _YeniBildirimSheetState extends ConsumerState<_YeniBildirimSheet> {
  final _formKey = GlobalKey<FormState>();
  final _tutarCtrl = TextEditingController();
  final _aciklamaCtrl = TextEditingController();
  late String _idempotencyKey;
  String? _secilenBolumId;
  String? _secilenCuzdanId;
  SecilenDekont? _secilenDekont;
  bool _submitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _idempotencyKey = ref.read(apiClientProvider).generateIdempotencyKey();
  }

  @override
  void dispose() {
    _tutarCtrl.dispose();
    _aciklamaCtrl.dispose();
    super.dispose();
  }

  Future<void> _dekontSec() async {
    setState(() => _errorText = null);
    try {
      final dosya = await ref.read(dekontUploadServiceProvider).pickDekont();
      if (dosya != null && mounted) {
        setState(() => _secilenDekont = dosya);
      }
    } on DekontException catch (e) {
      if (mounted) setState(() => _errorText = e.message);
    } catch (e, st) {
      debugPrint('Dekont seçme hatası: $e\n$st');
      if (mounted) {
        setState(() => _errorText = 'Dekont dosyası seçilemedi: $e');
      }
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    final kurus = parseTLToKurus(_tutarCtrl.text.trim()) ?? 0;
    try {
      String? dekontPath;
      if (_secilenDekont != null) {
        dekontPath = await ref
            .read(dekontUploadServiceProvider)
            .uploadDekont(yapiId: widget.yapiId, dosya: _secilenDekont!);
      }
      await ref
          .read(apiClientProvider)
          .callRpc(
            'odemeBildirimiOlustur',
            mutasyonMu: true,
            idempotencyKey: _idempotencyKey,
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'tutarKurus': kurus,
              'aciklama': _aciklamaCtrl.text.trim(),
              'bolumId': ?_secilenBolumId,
              'hedefCuzdanId': ?_secilenCuzdanId,
              'dekontPath': ?dekontPath,
            },
          );
      if (mounted) Navigator.of(context).pop(true);
    } on DekontException catch (e) {
      if (mounted) setState(() => _errorText = e.message);
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorText = e.userMessage);
    } catch (e, st) {
      debugPrint('Bildirim gönderme hatası: $e\n$st');
      if (mounted) setState(() => _errorText = 'Bildirim gönderilemedi: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final bolumlerAsync = ref.watch(bolumlerListProvider(widget.yapiId));
    final finansAsync = ref.watch(finansOzetProvider(widget.yapiId));
    final aktifCuzdanlar = (finansAsync.value?.cuzdanlar ?? const [])
        .where((w) => w.aktifMi && (w.tip == 'banka' || w.tip == 'nakit'))
        .toList();
    final seciliCuzdan =
        _secilenCuzdanId ??
        (aktifCuzdanlar.isNotEmpty ? aktifCuzdanlar.first.id : null);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Ödeme / Dekont Kaydet',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Yönetici olarak eklediğiniz kayıt doğrudan onaylanır ve seçilen cüzdana işlenir.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: c.secondaryText),
              ),
              const SizedBox(height: AppSpacing.md),
              bolumlerAsync.maybeWhen(
                data: (bolumler) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: DropdownButtonFormField<String>(
                    initialValue: _secilenBolumId,
                    decoration: const InputDecoration(
                      labelText: 'Bölüm (Opsiyonel)',
                      prefixIcon: Icon(Icons.door_front_door_outlined),
                    ),
                    isExpanded: true,
                    items: [
                      const DropdownMenuItem<String>(
                        value: null,
                        child: Text('Genel (Bölümsüz)'),
                      ),
                      ...bolumler.map(
                        (b) => DropdownMenuItem<String>(
                          value: b.id,
                          child: Text(
                            'Daire ${b.kapiNumarasi?.isNotEmpty == true ? b.kapiNumarasi : b.bolumNumarasi}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: _submitting
                        ? null
                        : (v) => setState(() => _secilenBolumId = v),
                  ),
                ),
                orElse: () => const SizedBox.shrink(),
              ),
              if (aktifCuzdanlar.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: DropdownButtonFormField<String>(
                    initialValue: seciliCuzdan,
                    decoration: const InputDecoration(
                      labelText: 'Hedef Cüzdan',
                      prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                    ),
                    isExpanded: true,
                    items: aktifCuzdanlar
                        .map(
                          (w) => DropdownMenuItem<String>(
                            value: w.id,
                            child: Text(
                              '${w.gorunenAd} (${w.tip == 'banka' ? 'Banka' : 'Nakit'})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: _submitting
                        ? null
                        : (v) => setState(() => _secilenCuzdanId = v),
                  ),
                ),
              TextFormField(
                controller: _tutarCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Tutar (₺)',
                  hintText: '1.000,00',
                  prefixIcon: Icon(Icons.payments_outlined),
                ),
                validator: (v) => AppValidators.isValidTutarTL(v ?? '')
                    ? null
                    : 'Pozitif tutar girin.',
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _aciklamaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Açıklama (Opsiyonel)',
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: _submitting ? null : _dekontSec,
                icon: const Icon(Icons.upload_file_outlined),
                label: Text(
                  _secilenDekont == null
                      ? 'Dekont Seç (PDF / Görsel, max 5 MB)'
                      : 'Seçilen: ${_secilenDekont!.fileName}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_secilenDekont != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _submitting
                        ? null
                        : () => setState(() => _secilenDekont = null),
                    child: const Text('Dekontu Kaldır'),
                  ),
                ),
              if (_errorText != null) ...[
                const SizedBox(height: AppSpacing.sm),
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
              ],
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: Text(
                  _submitting ? 'Kaydediliyor...' : 'Kaydet ve Onayla',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
