import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../auth/auth_repository.dart';

/// `/yapilar/yeni` — 5 Dakikalık Hızlı Kurulum Sihirbazı (`hizliKurulumTamamla`).
/// Canlı tutar önizlemesi, IBAN MOD-97 doğrulaması ve `idempotencyKey` kilidi içerir.
class HizliKurulumPage extends ConsumerStatefulWidget {
  const HizliKurulumPage({super.key});

  @override
  ConsumerState<HizliKurulumPage> createState() => _HizliKurulumPageState();
}

class _HizliKurulumPageState extends ConsumerState<HizliKurulumPage> {
  final _formKey = GlobalKey<FormState>();
  final _yapiAdiCtrl = TextEditingController();
  final _blokSayisiCtrl = TextEditingController(text: '2');
  final _daireSayisiCtrl = TextEditingController(text: '12');
  final _aidatCtrl = TextEditingController(text: '1.000,00');
  final _ibanCtrl = TextEditingController();

  String _yapiTuru = 'apartman';
  bool _tumBloklariYonet = true;
  final Set<int> _hariciBlokIndeksleri = <int>{};
  bool _karmaDukkanVarMi = false;
  bool _merkeziIsitmaVarMi = false;
  bool _personelVarMi = false;
  bool _guvenlikVarMi = false;
  bool _ortakAlanVarMi = false;
  bool _asansorVarMi = true;
  late String _idempotencyKey;
  bool _submitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _idempotencyKey = ref.read(apiClientProvider).generateIdempotencyKey();
    _blokSayisiCtrl.addListener(_onPreviewChanged);
    _daireSayisiCtrl.addListener(_onPreviewChanged);
    _aidatCtrl.addListener(_onPreviewChanged);
  }

  void _onPreviewChanged() => setState(() {});

  @override
  void dispose() {
    _blokSayisiCtrl.removeListener(_onPreviewChanged);
    _daireSayisiCtrl.removeListener(_onPreviewChanged);
    _yapiAdiCtrl.dispose();
    _blokSayisiCtrl.dispose();
    _daireSayisiCtrl.dispose();
    _aidatCtrl.dispose();
    _ibanCtrl.dispose();
    super.dispose();
  }

  int get _parsedBlokSayisi => _yapiTuru == 'site'
      ? (int.tryParse(_blokSayisiCtrl.text.trim()) ?? 0)
      : 0;

  int get _parsedDaireSayisi => int.tryParse(_daireSayisiCtrl.text.trim()) ?? 0;

  int get _parsedAidatKurus => parseTLToKurus(_aidatCtrl.text.trim()) ?? 0;

  String _blokAdi(int index) =>
      index <= 26 ? '${String.fromCharCode(64 + index)} Blok' : 'Blok $index';

  int get _yonetilenBlokSayisi {
    if (_yapiTuru != 'site') return 0;
    if (_tumBloklariYonet) return _parsedBlokSayisi;
    var count = 0;
    for (var i = 1; i <= _parsedBlokSayisi; i++) {
      if (!_hariciBlokIndeksleri.contains(i)) count++;
    }
    return count;
  }

  int get _hariciBlokSayisi {
    if (_yapiTuru != 'site' || _tumBloklariYonet) return 0;
    var count = 0;
    for (var i = 1; i <= _parsedBlokSayisi; i++) {
      if (_hariciBlokIndeksleri.contains(i)) count++;
    }
    return count;
  }

  int get _toplamBolumSayisi => _yapiTuru == 'site'
      ? _yonetilenBlokSayisi * (_parsedDaireSayisi > 0 ? _parsedDaireSayisi : 0)
      : (_parsedDaireSayisi > 0 ? _parsedDaireSayisi : 0);

  int get _aidatHedefSayisi => _yapiTuru == 'site'
      ? _toplamBolumSayisi + _hariciBlokSayisi
      : _toplamBolumSayisi;

  BigInt get _aylikToplamKurus =>
      BigInt.from(_aidatHedefSayisi) *
      BigInt.from(_parsedAidatKurus > 0 ? _parsedAidatKurus : 0);

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    final rawIban = _ibanCtrl.text.trim();
    final iban = rawIban.isEmpty ? null : AppValidators.normalizeIban(rawIban);

    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'hizliKurulumTamamla',
            mutasyonMu: true,
            idempotencyKey: _idempotencyKey,
            body: <String, dynamic>{
              'yapiAdi': _yapiAdiCtrl.text.trim(),
              'yapiTuru': _yapiTuru,
              'blokSayisi': _yapiTuru == 'site' ? _parsedBlokSayisi : 1,
              'tumBloklariYonet': _yapiTuru == 'site'
                  ? _tumBloklariYonet
                  : true,
              'hariciBlokIndeksleri':
                  (_yapiTuru == 'site' && !_tumBloklariYonet)
                  ? (_hariciBlokIndeksleri
                        .where((i) => i >= 1 && i <= _parsedBlokSayisi)
                        .toList()
                      ..sort())
                  : const <int>[],
              'daireSayisi': _parsedDaireSayisi,
              'aidatKurus': _parsedAidatKurus,
              'iban': iban,
              'ozellikler': <String, dynamic>{
                'karmaDukkanVarMi': _karmaDukkanVarMi,
                'merkeziIsitmaVarMi': _merkeziIsitmaVarMi,
                'personelVarMi': _personelVarMi,
                'guvenlikVarMi': _guvenlikVarMi,
                'ortakAlanVarMi': _ortakAlanVarMi,
                'asansorVarMi': _asansorVarMi,
              },
            },
          );

      if (res['claimRefreshRequired'] == true) {
        await ref.read(authRepositoryProvider).refreshIdTokenClaims();
      }

      final yapiId = (res['yapiId'] as String?) ?? '';
      if (mounted && yapiId.isNotEmpty) {
        context.go('/yapi/$yapiId/kurulum');
      }
    } on ApiException catch (e) {
      if (mounted) {
        // Ağ hatasında idempotencyKey korunur; tekrar denemede çift kayıt oluşmaz.
        setState(() => _errorText = e.userMessage);
      }
    } catch (e, st) {
      debugPrint('Hızlı kurulum hatası: $e\n$st');
      if (mounted) {
        setState(
          () => _errorText =
              'Bağlantı kesildi ($e). Tekrar dene butonuna basarsanız çift kayıt oluşmaz.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final flags = ref.watch(featureFlagsProvider);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('5 Dakikalık Hızlı Kurulum')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Dengeli Kurulum Sihirbazı üst ilerleme göstergesi (§5.1)
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xxs,
                          children: [
                            for (final adim in const [
                              '1. Yapı Tipi',
                              '2. Bölümler & Yönetim',
                              '3. Aidat & Hesap',
                              '4. Hazır!',
                            ])
                              Chip(
                                visualDensity: VisualDensity.compact,
                                label: Text(adim),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        ClipRRect(
                          borderRadius: AppRadius.pillBorder,
                          child: const LinearProgressIndicator(
                            value: 0.75,
                            minHeight: 6,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Yapı Bilgileri',
                          style: AppTypography.screenTitle(c.brandText),
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          'Tek adımda eşit dağıtımlı 1 yıllık İşletme Projesi, cüzdan (genel gizli + kasa/banka) ve aylık aidat şablonu hazırlanır. Eklentiler, demirbaş ve resmi belgeleri sonra tamamlayabilirsiniz (rehberde hatırlatılacak).',
                          style: AppTypography.body(c.secondaryText),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment<String>(
                              value: 'apartman',
                              icon: Icon(Icons.apartment_outlined),
                              label: Text('Apartman'),
                            ),
                            ButtonSegment<String>(
                              value: 'site',
                              icon: Icon(Icons.location_city_outlined),
                              label: Text('Site'),
                            ),
                          ],
                          selected: <String>{_yapiTuru},
                          onSelectionChanged: (s) =>
                              setState(() => _yapiTuru = s.first),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        TextFormField(
                          controller: _yapiAdiCtrl,
                          decoration: InputDecoration(
                            labelText: _yapiTuru == 'site'
                                ? 'Site Adı'
                                : 'Yapı Adı',
                            hintText: _yapiTuru == 'site'
                                ? 'Örn: Palmiye Sitesi'
                                : 'Örn: Çınar Apartmanı',
                            prefixIcon: Icon(
                              _yapiTuru == 'site'
                                  ? Icons.location_city_outlined
                                  : Icons.apartment_outlined,
                            ),
                          ),
                          validator: (v) {
                            final t = (v ?? '').trim();
                            if (t.length < 2 || t.length > 120) {
                              return 'Yapı adı 2–120 karakter olmalıdır.';
                            }
                            return null;
                          },
                        ),
                        if (_yapiTuru == 'site') ...[
                          const SizedBox(height: AppSpacing.sm),
                          TextFormField(
                            controller: _blokSayisiCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Blok Sayısı',
                              hintText: 'Örn: 2',
                              prefixIcon: Icon(Icons.domain_outlined),
                            ),
                            validator: (v) {
                              if (_yapiTuru != 'site') return null;
                              final n = int.tryParse((v ?? '').trim());
                              if (n == null || n < 1 || n > 50) {
                                return '1–50 arası girin.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: _tumBloklariYonet,
                            onChanged: (v) => setState(() {
                              _tumBloklariYonet = v;
                              if (v) {
                                _hariciBlokIndeksleri.clear();
                              } else {
                                // Varsayılan: sadece işaretlenenler harici olur;
                                // kullanıcı dilediğini kendi yönetiminde tutabilir.
                                _hariciBlokIndeksleri
                                  ..clear()
                                  ..addAll(
                                    List<int>.generate(
                                      _parsedBlokSayisi.clamp(0, 50),
                                      (i) => i + 1,
                                    ),
                                  );
                              }
                            }),
                            title: const Text(
                              'Tüm blokları da ben yönetiyorum',
                            ),
                            subtitle: Text(
                              _tumBloklariYonet
                                  ? 'Her blok için iç bölümler ve yöneticilik açılır.'
                                  : 'Aşağıdan yalnızca harici yönetilen blokları seçin; seçilmeyen blokları siz yönetirsiniz.',
                            ),
                          ),
                          if (!_tumBloklariYonet && _parsedBlokSayisi > 0) ...[
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Harici Yönetilen Blokları Seçin '
                              '($_hariciBlokSayisi harici · $_yonetilenBlokSayisi sizde)',
                              style: AppTypography.meta(c.secondaryText),
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: [
                                for (
                                  var i = 1;
                                  i <= _parsedBlokSayisi.clamp(0, 50);
                                  i++
                                )
                                  FilterChip(
                                    label: Text(
                                      _hariciBlokIndeksleri.contains(i)
                                          ? '${_blokAdi(i)} (Harici)'
                                          : '${_blokAdi(i)} (Bende)',
                                    ),
                                    selected: _hariciBlokIndeksleri.contains(i),
                                    onSelected: (secili) => setState(() {
                                      if (secili) {
                                        _hariciBlokIndeksleri.add(i);
                                      } else {
                                        _hariciBlokIndeksleri.remove(i);
                                      }
                                    }),
                                  ),
                              ],
                            ),
                          ],
                        ],
                        const SizedBox(height: AppSpacing.sm),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final daireField = TextFormField(
                              controller: _daireSayisiCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: _yapiTuru == 'site'
                                    ? 'Blok Başına Bölüm'
                                    : 'Bölüm Sayısı',
                                prefixIcon: const Icon(
                                  Icons.door_front_door_outlined,
                                ),
                              ),
                              validator: (v) {
                                final n = int.tryParse((v ?? '').trim());
                                if (n == null || n < 1 || n > 1000) {
                                  return '1–1000 arası girin.';
                                }
                                return null;
                              },
                            );
                            final aidatField = TextFormField(
                              controller: _aidatCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Sabit Aylık Aidat (₺)',
                                hintText: '1.000,00',
                                prefixIcon: Icon(Icons.payments_outlined),
                              ),
                              validator: (v) =>
                                  AppValidators.isValidTutarTL(v ?? '')
                                  ? null
                                  : 'Pozitif tutar girin.',
                            );

                            if (constraints.maxWidth < 420) {
                              return Column(
                                children: [
                                  daireField,
                                  const SizedBox(height: AppSpacing.sm),
                                  aidatField,
                                ],
                              );
                            }
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: daireField),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(child: aidatField),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        TextFormField(
                          controller: _ibanCtrl,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            labelText: 'Banka IBAN (Opsiyonel)',
                            hintText: 'TR00 0000 0000 0000 0000 0000 00',
                            prefixIcon: Icon(Icons.account_balance_outlined),
                          ),
                          validator: (v) {
                            final t = (v ?? '').trim();
                            if (t.isEmpty) return null;
                            return AppValidators.isValidIban(t)
                                ? null
                                : 'Geçerli bir TR IBAN girin (MOD-97).';
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Yapı Özellikleri (Sonra değiştirilebilir)',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          'Seçimleriniz rehber ve modül önerilerini sadeleştirmek için kullanılır; resmi bilgiler, eklentiler ve muafiyetler "sonra tamamla" olarak rehberde bekler.',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            FilterChip(
                              label: const Text('Asansör'),
                              selected: _asansorVarMi,
                              onSelected: (v) =>
                                  setState(() => _asansorVarMi = v),
                            ),
                            FilterChip(
                              label: const Text('Dükkan / Karma'),
                              selected: _karmaDukkanVarMi,
                              onSelected: (v) =>
                                  setState(() => _karmaDukkanVarMi = v),
                            ),
                            FilterChip(
                              label: const Text('Merkezi Isıtma / Sayaç'),
                              selected: _merkeziIsitmaVarMi,
                              onSelected: (v) =>
                                  setState(() => _merkeziIsitmaVarMi = v),
                            ),
                            FilterChip(
                              label: const Text('Personel / Kapıcı'),
                              selected: _personelVarMi,
                              onSelected: (v) =>
                                  setState(() => _personelVarMi = v),
                            ),
                            FilterChip(
                              label: const Text('Güvenlik / Danışma'),
                              selected: _guvenlikVarMi,
                              onSelected: (v) =>
                                  setState(() => _guvenlikVarMi = v),
                            ),
                            FilterChip(
                              label: const Text('Ortak Alan (Havuz/Salon)'),
                              selected: _ortakAlanVarMi,
                              onSelected: (v) =>
                                  setState(() => _ortakAlanVarMi = v),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        // Canlı tutar önizleme kutusu
                        Container(
                          padding: AppSpacing.cardPadding,
                          decoration: BoxDecoration(
                            color: c.successContainer,
                            borderRadius: AppRadius.cardBorder,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Canlı Aidat Önizlemesi',
                                style: AppTypography.meta(c.successText),
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                _yapiTuru == 'site'
                                    ? (_hariciBlokSayisi == 0
                                          ? '$_yonetilenBlokSayisi blok × $_parsedDaireSayisi bölüm = $_toplamBolumSayisi bölüm × ${formatKurusTL(_parsedAidatKurus)} = '
                                                '${formatKurusBigIntTL(_aylikToplamKurus)} / ay'
                                          : _yonetilenBlokSayisi == 0
                                          ? '$_hariciBlokSayisi blok (Harici Yönetim) × ${formatKurusTL(_parsedAidatKurus)} = '
                                                '${formatKurusBigIntTL(_aylikToplamKurus)} / ay'
                                          : '$_yonetilenBlokSayisi blok sizde ($_toplamBolumSayisi bölüm) + $_hariciBlokSayisi harici blok × ${formatKurusTL(_parsedAidatKurus)} = '
                                                '${formatKurusBigIntTL(_aylikToplamKurus)} / ay')
                                    : '$_parsedDaireSayisi bölüm × ${formatKurusTL(_parsedAidatKurus)} = '
                                          '${formatKurusBigIntTL(_aylikToplamKurus)} / ay',
                                style: AppTypography.money(c.successText),
                              ),
                            ],
                          ),
                        ),
                        if (!flags.faz2OtomasyonAktif) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Otomatik gecikme faizi ve avans havuzu Faz 2 ile aktifleşecektir.',
                            style: AppTypography.meta(c.secondaryText),
                          ),
                        ],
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
                        const SizedBox(height: AppSpacing.lg),
                        FilledButton.icon(
                          onPressed: _submitting ? null : _submit,
                          icon: _submitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.check_circle_outline),
                          label: Text(
                            _submitting ? 'Kuruluyor...' : 'Kurulumu Tamamla',
                          ),
                        ),
                      ],
                    ),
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
