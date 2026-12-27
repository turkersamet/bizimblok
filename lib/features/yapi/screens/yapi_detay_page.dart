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
import '../../kisiler/screens/kisiler_page.dart';
import '../models/yapi_models.dart';
import '../widgets/bolum_karti.dart';
import '../widgets/yapi_karti.dart';

final altBloklarListProvider = FutureProvider.autoDispose
    .family<List<Yapi>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Yapi>(
            'altBloklarListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: Yapi.fromSnakeJson,
          );
      return page.items;
    });

final bolumlerListProvider = FutureProvider.autoDispose
    .family<List<Bolum>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Bolum>(
            'bolumlerListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: Bolum.fromSnakeJson,
          );
      return page.items;
    });

/// `/yapi/:yapiId` — Site ise bağlı blokları (`YapiKarti`), blok/apartman ise
/// bölümleri (`BolumKarti`) listeler (`docs/06-ui-screens-ux.md`).
class YapiDetayPage extends ConsumerWidget {
  const YapiDetayPage({super.key, required this.yapiId, this.yapiAdi});

  final String yapiId;
  final String? yapiAdi;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncBloklar = ref.watch(altBloklarListProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);
    final title = (yapiAdi != null && yapiAdi!.trim().isNotEmpty)
        ? yapiAdi!.trim()
        : 'Yapı Özeti';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Blok Özeti',
            icon: const Icon(Icons.analytics_outlined),
            onPressed: () async {
              try {
                final res = await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'blokOzet',
                      body: <String, dynamic>{'yapiId': yapiId},
                    );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Blok: ${res['blokSayisi'] ?? 0} · Toplam Bölüm: ${res['bolumSayisi'] ?? 0}',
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
            tooltip: 'Blok Ekle',
            icon: const Icon(Icons.add_business_outlined),
            onPressed: () async {
              final ctrl = TextEditingController();
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Yeni Blok Ekle'),
                  content: TextField(
                    controller: ctrl,
                    decoration: const InputDecoration(labelText: 'Blok Adı'),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Vazgeç'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Ekle'),
                    ),
                  ],
                ),
              );
              final ad = ctrl.text.trim();
              ctrl.dispose();
              if (ok != true || ad.isEmpty) return;
              try {
                await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'blokOlustur',
                      body: <String, dynamic>{'ustYapiId': yapiId, 'ad': ad},
                    );
                ref.invalidate(altBloklarListProvider(yapiId));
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
            tooltip: 'Blok Notu Ekle',
            icon: const Icon(Icons.sticky_note_2_outlined),
            onPressed: () async {
              final ctrl = TextEditingController();
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Blok / Yapı Notu Ekle'),
                  content: TextField(
                    controller: ctrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Not Metni'),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Vazgeç'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Kaydet'),
                    ),
                  ],
                ),
              );
              final metin = ctrl.text.trim();
              ctrl.dispose();
              if (ok != true || metin.length < 3) return;
              try {
                await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'blokNotuEkle',
                      body: <String, dynamic>{
                        'yapiId': yapiId,
                        'notMetni': metin,
                      },
                    );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Not kaydedildi.')),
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
            tooltip: 'Temsilci / Denetçi / Görevli Ekle',
            icon: const Icon(Icons.badge_outlined),
            onPressed: () async {
              final added = await showModalBottomSheet<bool>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (_) => _YapiGorevliEkleSheet(
                  yapiId: yapiId,
                  isBlok: yapiAdi?.contains('Blok') ?? false,
                ),
              );
              if (added == true) {
                ref.invalidate(kisilerOzetProvider(yapiId));
                ref.invalidate(kisilerOzetProvider(''));
                ref.invalidate(altBloklarListProvider(yapiId));
              }
            },
          ),
          IconButton(
            tooltip: 'Finans & Kasa',
            icon: const Icon(Icons.account_balance_wallet_outlined),
            onPressed: () => context.push('/yapi/$yapiId/finans'),
          ),
          IconButton(
            tooltip: 'Kişiler',
            icon: const Icon(Icons.people_outline),
            onPressed: () => context.push('/kisiler?yapiId=$yapiId'),
          ),
          IconButton(
            tooltip: 'Davetler',
            icon: const Icon(Icons.person_add_outlined),
            onPressed: () => context.push('/yapi/$yapiId/davetler'),
          ),
          IconButton(
            tooltip: 'Ayarlar',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/yapi/$yapiId/ayarlar'),
          ),
        ],
      ),
      body: SafeArea(
        child: asyncBloklar.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(altBloklarListProvider(yapiId)),
          ),
          data: (bloklar) {
            if (bloklar.isNotEmpty) {
              return RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(altBloklarListProvider(yapiId));
                  await ref.read(altBloklarListProvider(yapiId).future);
                },
                child: ListView.separated(
                  padding: EdgeInsets.all(pad),
                  itemCount: bloklar.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, i) {
                    final blok = bloklar[i];
                    final blokBaslik =
                        yapiAdi != null && yapiAdi!.trim().isNotEmpty
                        ? '${yapiAdi!.trim()} - ${blok.ad}'
                        : blok.ad;
                    return YapiKarti(
                      yapi: blok,
                      onTap: () {
                        if (blok.hariciYonetimMi) {
                          showModalBottomSheet<void>(
                            context: context,
                            useSafeArea: true,
                            builder: (ctx) => Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    blokBaslik,
                                    style: Theme.of(ctx).textTheme.titleLarge,
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Bu blok harici bir yönetici tarafından yönetilmektedir. '
                                    'İç bölümler, sakinler ve blok defterleri KVKK/yetki izolasyonu gereği kapalıdır. '
                                    'Site ↔ Blok aidat ve tahsilat hareketleri Faz 1.4 finans ekranından takip edilir.',
                                  ),
                                  const SizedBox(height: 16),
                                  FilledButton(
                                    onPressed: () => Navigator.of(ctx).pop(),
                                    child: const Text('Tamam'),
                                  ),
                                ],
                              ),
                            ),
                          );
                          return;
                        }
                        context.push(
                          '/yapi/${blok.id}?ad=${Uri.encodeComponent(blokBaslik)}',
                        );
                      },
                    );
                  },
                ),
              );
            }

            final asyncBolumler = ref.watch(bolumlerListProvider(yapiId));
            return asyncBolumler.when(
              loading: () => const AppLoadingSkeleton(itemCount: 4),
              error: (err, _) => AppErrorState(
                error: err,
                onRetry: () => ref.invalidate(bolumlerListProvider(yapiId)),
              ),
              data: (bolumler) {
                if (bolumler.isEmpty) {
                  return const AppEmptyState(
                    title: 'Bölüm eklenmemiş.',
                    description: 'Bu yapı için henüz bölüm tanımlanmamış.',
                    icon: Icons.door_front_door_outlined,
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(bolumlerListProvider(yapiId));
                    await ref.read(bolumlerListProvider(yapiId).future);
                  },
                  child: ListView.separated(
                    padding: EdgeInsets.all(pad),
                    itemCount: bolumler.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final bolum = bolumler[i];
                      final bolumEtiket = switch (bolum.tip) {
                        BolumTipi.daire => 'Daire ${bolum.bolumNumarasi}',
                        BolumTipi.isYeri => 'İş Yeri ${bolum.bolumNumarasi}',
                        BolumTipi.ticariOrtakAlan =>
                          'Ortak Alan ${bolum.bolumNumarasi}',
                      };
                      final bolumBaslik =
                          yapiAdi != null && yapiAdi!.trim().isNotEmpty
                          ? '${yapiAdi!.trim()} - $bolumEtiket'
                          : bolumEtiket;
                      return BolumKarti(
                        bolum: bolum,
                        onTap: () => context.push(
                          '/yapi/${bolum.yapiId}/bolum/${bolum.id}?ad=${Uri.encodeComponent(bolumBaslik)}',
                        ),
                      );
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final noCtrl = TextEditingController();
          final kapiCtrl = TextEditingController();
          final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Yeni Bölüm Ekle'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: noCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Bölüm No',
                        hintText: '11',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    TextField(
                      controller: kapiCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Kapı No (Opsiyonel)',
                        hintText: '11',
                      ),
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
                  child: const Text('Ekle'),
                ),
              ],
            ),
          );
          final bolumNo = int.tryParse(noCtrl.text.trim());
          final kapiNo = kapiCtrl.text.trim();
          noCtrl.dispose();
          kapiCtrl.dispose();
          if (ok != true || bolumNo == null || bolumNo <= 0) return;

          try {
            await ref
                .read(apiClientProvider)
                .callRpc(
                  'bolumOlustur',
                  body: <String, dynamic>{
                    'yapiId': yapiId,
                    'bolumNumarasi': bolumNo,
                    if (kapiNo.isNotEmpty) 'kapiNumarasi': kapiNo,
                    'arsaPayi': 1,
                    'tip': 'daire',
                  },
                );
            ref.invalidate(bolumlerListProvider(yapiId));
          } on ApiException catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(e.userMessage)));
            }
          }
        },
        icon: const Icon(Icons.add),
        label: const Text('Bölüm Ekle'),
      ),
    );
  }
}

class _YapiGorevliEkleSheet extends ConsumerStatefulWidget {
  const _YapiGorevliEkleSheet({required this.yapiId, required this.isBlok});

  final String yapiId;
  final bool isBlok;

  @override
  ConsumerState<_YapiGorevliEkleSheet> createState() =>
      _YapiGorevliEkleSheetState();
}

class _YapiGorevliEkleSheetState extends ConsumerState<_YapiGorevliEkleSheet> {
  final _formKey = GlobalKey<FormState>();
  final _adiCtrl = TextEditingController();
  final _iletisimCtrl = TextEditingController();
  final _tcknCtrl = TextEditingController();

  late String _rolTipi;
  String _gorevAlani = 'teknik';
  bool _submitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _rolTipi = widget.isBlok ? 'temsilci' : 'denetci';
  }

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
            'yapiGorevliEkle',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'adi': _adiCtrl.text.trim(),
              'rolTipi': _rolTipi,
              'gorevAlani': _rolTipi == 'personel' ? _gorevAlani : null,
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
      debugPrint('Görevli ekleme hatası: $e\n$st');
      if (mounted) setState(() => _errorText = 'Kişi eklenemedi: $e');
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
              Text(
                'Temsilci / Denetçi / Görevli Ekle',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                initialValue: _rolTipi,
                decoration: const InputDecoration(
                  labelText: 'Rol',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                items: [
                  if (widget.isBlok)
                    const DropdownMenuItem<String>(
                      value: 'temsilci',
                      child: Text('Blok Temsilcisi'),
                    ),
                  const DropdownMenuItem<String>(
                    value: 'denetci',
                    child: Text('Denetçi'),
                  ),
                  const DropdownMenuItem<String>(
                    value: 'yonetici',
                    child: Text('Yönetici'),
                  ),
                  const DropdownMenuItem<String>(
                    value: 'personel',
                    child: Text('Personel'),
                  ),
                  const DropdownMenuItem<String>(
                    value: 'tedarikci',
                    child: Text('Tedarikçi'),
                  ),
                  const DropdownMenuItem<String>(
                    value: 'avukat',
                    child: Text('Avukat'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _rolTipi = v);
                },
              ),
              if (_rolTipi == 'personel') ...[
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String>(
                  initialValue: _gorevAlani,
                  decoration: const InputDecoration(
                    labelText: 'Görev Alanı',
                    prefixIcon: Icon(Icons.work_outline),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'guvenlik',
                      child: Text('Güvenlik'),
                    ),
                    DropdownMenuItem(value: 'teknik', child: Text('Teknik')),
                    DropdownMenuItem(
                      value: 'temizlik',
                      child: Text('Temizlik'),
                    ),
                    DropdownMenuItem(value: 'danisma', child: Text('Danışma')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _gorevAlani = v);
                  },
                ),
              ],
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
