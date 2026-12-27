import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_state_views.dart';
import '../../kisiler/widgets/kisi_karti.dart';
import '../models/yapi_models.dart';
import 'yapi_detay_page.dart';

final bolumSakinleriProvider = FutureProvider.autoDispose
    .family<List<KisiOzet>, ({String yapiId, String bolumId})>((
      ref,
      args,
    ) async {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'bolumSakinleriListele',
            body: <String, dynamic>{
              'yapiId': args.yapiId,
              'bolumId': args.bolumId,
            },
          );
      final raw = res['items'];
      if (raw is! List) return const <KisiOzet>[];
      return raw
          .whereType<Map<String, dynamic>>()
          .map((j) {
            final rol = (j['rolTipi'] as String?) ?? '';
            final rolEtiketi = switch (rol) {
              'malik' => 'Malik',
              'kiraci' => 'Kiracı',
              'sakin' => 'Sakin',
              _ => rol,
            };
            return KisiOzet(
              id: (j['id'] as String?) ?? '',
              adi: (j['adi'] as String?) ?? '',
              tipi: (j['tipi'] as String?) ?? 'gercek',
              birincilIletisim: j['birincilIletisim'] as String?,
              roller: rolEtiketi.isNotEmpty
                  ? <String>[rolEtiketi]
                  : const <String>[],
            );
          })
          .toList(growable: false);
    });

/// `/yapi/:yapiId/bolum/:bolumId` — Canlı bölüm sakinleri + `Sakin Ekle` formu.
class BolumDetayPage extends ConsumerWidget {
  const BolumDetayPage({
    super.key,
    required this.yapiId,
    required this.bolumId,
    this.baslik,
  });

  final String yapiId;
  final String bolumId;
  final String? baslik;

  Future<void> _openSakinEkleSheet(BuildContext context, WidgetRef ref) async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _SakinEkleSheet(yapiId: yapiId, bolumId: bolumId),
    );
    if (added == true) {
      ref.invalidate(
        bolumSakinleriProvider((yapiId: yapiId, bolumId: bolumId)),
      );
      ref.invalidate(bolumlerListProvider(yapiId));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final args = (yapiId: yapiId, bolumId: bolumId);
    final asyncSakinler = ref.watch(bolumSakinleriProvider(args));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    final title = (baslik != null && baslik!.trim().isNotEmpty)
        ? baslik!.trim()
        : 'Bölüm Detayı';

    return Scaffold(
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Gecikmiş Borç Özeti',
            icon: const Icon(Icons.warning_amber_outlined),
            onPressed: () async {
              try {
                final res = await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'malikKiraciGecikmisOzetGetir',
                      body: <String, dynamic>{
                        'yapiId': yapiId,
                        'bolumId': bolumId,
                      },
                    );
                final top = (res['gecikmisToplamKurus'] as num?)?.toInt() ?? 0;
                final adet = (res['gecikmisAdet'] as num?)?.toInt() ?? 0;
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Gecikmiş: $adet kayıt · ${formatKurusTL(top)}',
                      ),
                    ),
                  );
                }
              } on ApiException catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(e.userMessage)));
                }
              }
            },
          ),
          IconButton(
            tooltip: 'Sakin Ekle',
            icon: const Icon(Icons.person_add_outlined),
            onPressed: () => _openSakinEkleSheet(context, ref),
          ),
        ],
      ),
      body: SafeArea(
        child: asyncSakinler.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(bolumSakinleriProvider(args)),
          ),
          data: (sakinler) {
            if (sakinler.isEmpty) {
              return AppEmptyState(
                title: 'Sakin atanmamış.',
                description:
                    'Bu bölüme malik, kiracı veya hane halkı sakini ekleyerek başlayabilirsiniz.',
                icon: Icons.people_outline,
                actionLabel: 'Sakin Ekle',
                onAction: () => _openSakinEkleSheet(context, ref),
              );
            }
            return ListView.separated(
              padding: EdgeInsets.all(pad),
              itemCount: sakinler.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) => KisiKarti(
                kisi: sakinler[i],
                onTap: () => context.push('/kisi/${sakinler[i].id}'),
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openSakinEkleSheet(context, ref),
        icon: const Icon(Icons.person_add),
        label: const Text('Sakin Ekle'),
      ),
    );
  }
}

class _SakinEkleSheet extends ConsumerStatefulWidget {
  const _SakinEkleSheet({required this.yapiId, required this.bolumId});

  final String yapiId;
  final String bolumId;

  @override
  ConsumerState<_SakinEkleSheet> createState() => _SakinEkleSheetState();
}

class _SakinEkleSheetState extends ConsumerState<_SakinEkleSheet> {
  final _formKey = GlobalKey<FormState>();
  final _adiCtrl = TextEditingController();
  final _iletisimCtrl = TextEditingController();
  final _tcknCtrl = TextEditingController();

  String _rolTipi = 'malik';
  bool _submitting = false;
  String? _errorText;

  @override
  void dispose() {
    _adiCtrl.dispose();
    _iletisimCtrl.dispose();
    _tcknCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    final rawPhone = _iletisimCtrl.text.trim();
    final normalizedPhone = rawPhone.isEmpty
        ? null
        : normalizeTelefonE164('+90$rawPhone');
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'bolumSakinEkle',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'bolumId': widget.bolumId,
              'adi': _adiCtrl.text.trim(),
              'rolTipi': _rolTipi,
              'birincilIletisim': normalizedPhone,
              'tckn': _tcknCtrl.text.trim().isEmpty
                  ? null
                  : _tcknCtrl.text.trim(),
            },
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorText = e.userMessage);
    } catch (e, st) {
      debugPrint('Sakin ekleme hatası: $e\n$st');
      if (mounted) setState(() => _errorText = 'Sakin eklenemedi: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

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
              Text('Sakin Ekle', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.md),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment<String>(value: 'malik', label: Text('Malik')),
                  ButtonSegment<String>(value: 'kiraci', label: Text('Kiracı')),
                  ButtonSegment<String>(value: 'sakin', label: Text('Sakin')),
                ],
                selected: <String>{_rolTipi},
                onSelectionChanged: (s) => setState(() => _rolTipi = s.first),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _adiCtrl,
                decoration: const InputDecoration(
                  labelText: 'Ad Soyad',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) => (v != null && v.trim().length >= 2)
                    ? null
                    : 'En az 2 karakter girin.',
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _iletisimCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Cep Telefonu (Opsiyonel)',
                  prefixText: '+90 ',
                  hintText: '505 555 44 55',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return null;
                  return normalizeTelefonE164('+90$t') != null
                      ? null
                      : '10 haneli geçerli telefon girin.';
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _tcknCtrl,
                keyboardType: TextInputType.number,
                maxLength: 11,
                decoration: const InputDecoration(
                  labelText: 'TCKN (Opsiyonel)',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return null;
                  return AppValidators.isValidTckn(t)
                      ? null
                      : 'Geçerli 11 haneli TCKN girin.';
                },
              ),
              if (_errorText != null) ...[
                const SizedBox(height: AppSpacing.xs),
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
                child: Text(_submitting ? 'Kaydediliyor...' : 'Kaydet'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
