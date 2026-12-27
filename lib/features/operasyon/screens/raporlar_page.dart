import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';
import '../services/yasal_pdf_service.dart';

final raporGecmisiProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'raporGecmisiListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/yapi/:yapiId/raporlar` — KMK İşletme Defteri, Bölüm Ekstresi ve Dönem Özeti
/// üretimi + Formula Injection korumalı CSV kopyalama (`dogrulamaKodu` dahil).
class RaporlarPage extends ConsumerStatefulWidget {
  const RaporlarPage({super.key, required this.yapiId});

  final String yapiId;

  @override
  ConsumerState<RaporlarPage> createState() => _RaporlarPageState();
}

class _RaporlarPageState extends ConsumerState<RaporlarPage> {
  String _raporTipi = 'kmkIsletmeDefteri';
  bool _loading = false;
  bool _donemBusy = false;
  String? _donemMsg;
  bool _donemErr = false;
  String? _error;
  Map<String, dynamic>? _sonuc;

  Future<void> _donemKapat({bool uyariOnayMi = false}) async {
    setState(() {
      _donemBusy = true;
      _donemMsg = null;
      _donemErr = false;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'donemKapatVeArsivle',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'uyariOnayMi': uyariOnayMi,
            },
          );
      if (res['uyariVar'] == true && mounted) {
        final adet = res['acikTahakkukAdet'] ?? 0;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Açık Kayıt Uyarısı'),
            content: Text(
              'Bu dönemde henüz kapanmamış $adet adet açık tahakkuk var. '
              'Yine de eski dönemi arşivleyip yeni 1 yıllık döneme geçmek istiyor musunuz?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Onayla ve Kapat'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          await _donemKapat(uyariOnayMi: true);
        }
        return;
      }
      if (mounted) {
        setState(() {
          _donemMsg =
              'Dönem kapatıldı ve arşivlendi. Yeni dönem: '
              '${res['yeniDonemBaslangici']} — ${res['yeniDonemBitisi']}';
          _donemErr = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _donemMsg = e.userMessage;
          _donemErr = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _donemMsg = 'Dönem kapatılamadı: $e';
          _donemErr = true;
        });
      }
    } finally {
      if (mounted) setState(() => _donemBusy = false);
    }
  }

  Future<void> _olustur() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'yasalRaporOlustur',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'raporTipi': _raporTipi,
            },
          );
      if (mounted) setState(() => _sonuc = res);
      ref.invalidate(raporGecmisiProvider(widget.yapiId));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } catch (e) {
      if (mounted) setState(() => _error = 'Rapor oluşturulamadı: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _asenkronTalep() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'asenkronRaporTalepEt',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'raporTipi': _raporTipi,
              'format': 'pdf',
            },
          );
      ref.invalidate(raporGecmisiProvider(widget.yapiId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Asenkron rapor kuyruğa alındı (ID: ${res['raporId'] ?? '-'}).',
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _kuyruguIsle() async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc('raporIsleriIsleCron', body: const <String, dynamic>{});
      ref.invalidate(raporGecmisiProvider(widget.yapiId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('İşlenen rapor işi: ${res['islenen'] ?? 0}')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);
    final ozet = _sonuc?['ozet'] as Map<String, dynamic>?;
    final csv = _sonuc?['csv'] as String?;

    return Scaffold(
      appBar: AppBar(title: const Text('Yasal Raporlar')),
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
                            'Rapor Oluştur',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          DropdownButtonFormField<String>(
                            initialValue: _raporTipi,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Rapor Türü',
                              prefixIcon: Icon(Icons.description_outlined),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'kmkIsletmeDefteri',
                                child: Text('KMK İşletme Defteri'),
                              ),
                              DropdownMenuItem(
                                value: 'bolumEkstresi',
                                child: Text('Bölüm Ekstresi'),
                              ),
                              DropdownMenuItem(
                                value: 'donemOzeti',
                                child: Text('Dönem Özeti'),
                              ),
                            ],
                            onChanged: _loading
                                ? null
                                : (v) {
                                    if (v != null) {
                                      setState(() => _raporTipi = v);
                                    }
                                  },
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              _error!,
                              style: TextStyle(color: c.dangerText),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          FilledButton.icon(
                            onPressed: _loading ? null : _olustur,
                            icon: const Icon(Icons.analytics_outlined),
                            label: Text(
                              _loading ? 'Hazırlanıyor...' : 'Raporu Oluştur',
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _loading ? null : _asenkronTalep,
                                icon: const Icon(Icons.schedule_send_outlined),
                                label: const Text(
                                  'Asenkron Kuyruğa Al (>500 satır)',
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _loading ? null : _kuyruguIsle,
                                icon: const Icon(Icons.play_arrow_outlined),
                                label: const Text('Kuyruğu İşle'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_sonuc != null && ozet != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Card(
                      child: Padding(
                        padding: AppSpacing.cardPadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.xs,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  (_sonuc!['yapiAdi'] as String?) ?? 'Yapı',
                                  style: AppTypography.body(
                                    c.brandText,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                                AppStatusChip(
                                  label:
                                      'Kod: ${_sonuc!['dogrulamaKodu'] ?? '-'}',
                                  tone: AppStatusTone.info,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            _RaporSatir(
                              etiket: 'Kasadaki Gerçek Para',
                              deger: formatKurusTL(
                                (ozet['kasaToplamKurus'] as num?)?.toInt() ?? 0,
                              ),
                            ),
                            _RaporSatir(
                              etiket:
                                  'Tahakkuk (${ozet['tahakkukAdet'] ?? 0} kayıt)',
                              deger: formatKurusTL(
                                (ozet['tahakkukToplamKurus'] as num?)
                                        ?.toInt() ??
                                    0,
                              ),
                            ),
                            _RaporSatir(
                              etiket:
                                  'Tahsilat (${ozet['tahsilatAdet'] ?? 0} kayıt)',
                              deger: formatKurusTL(
                                (ozet['tahsilatToplamKurus'] as num?)
                                        ?.toInt() ??
                                    0,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            FilledButton.icon(
                              onPressed: () async {
                                final bytes =
                                    await YasalPdfService.buildRaporPdf(
                                      _sonuc!,
                                    );
                                final kod =
                                    (_sonuc!['dogrulamaKodu'] as String?) ??
                                    'rapor';
                                await Printing.sharePdf(
                                  bytes: bytes,
                                  filename: 'bizimblok_${_raporTipi}_$kod.pdf',
                                );
                              },
                              icon: const Icon(Icons.picture_as_pdf_outlined),
                              label: const Text('PDF İndir / Paylaş (QR\'lı)'),
                            ),
                            if (csv != null && csv.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.xs),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: csv),
                                  );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'CSV raporu panoya kopyalandı.',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.copy_outlined),
                                label: const Text('CSV İçeriğini Kopyala'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  ref
                      .watch(raporGecmisiProvider(widget.yapiId))
                      .maybeWhen(
                        data: (items) => items.isEmpty
                            ? const SizedBox.shrink()
                            : Card(
                                child: Padding(
                                  padding: AppSpacing.cardPadding,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        'Geçmiş Raporlar',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: AppSpacing.xs),
                                      ...items.map((r) {
                                        final dt = DateTime.tryParse(
                                          (r['olusturulma_tarihi']
                                                  as String?) ??
                                              '',
                                        );
                                        final kod =
                                            ((r['dosya_path'] as String?) ?? '')
                                                .replaceFirst('qr:', '');
                                        final durum =
                                            (r['durum'] as String?) ??
                                            'tamamlandi';
                                        final durumLabel = switch (durum) {
                                          'sirada' => 'Sırada',
                                          'isleniyor' => 'İşleniyor',
                                          'basarisiz' => 'Başarısız',
                                          _ => 'Tamamlandı',
                                        };
                                        final durumTone = switch (durum) {
                                          'sirada' => AppStatusTone.warning,
                                          'isleniyor' => AppStatusTone.info,
                                          'basarisiz' => AppStatusTone.danger,
                                          _ => AppStatusTone.success,
                                        };
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: AppSpacing.xxs,
                                          ),
                                          child: Wrap(
                                            spacing: AppSpacing.sm,
                                            runSpacing: AppSpacing.xxs,
                                            alignment:
                                                WrapAlignment.spaceBetween,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    (r['rapor_tipi']
                                                            as String?) ??
                                                        'Rapor',
                                                    style: AppTypography.body(
                                                      c.brandText,
                                                      weight: FontWeight.w600,
                                                    ),
                                                  ),
                                                  if (dt != null)
                                                    Text(
                                                      formatTarihSaatTR(dt),
                                                      style: AppTypography.meta(
                                                        c.secondaryText,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              Wrap(
                                                spacing: AppSpacing.xxs,
                                                runSpacing: AppSpacing.xxs,
                                                children: [
                                                  AppStatusChip(
                                                    label: durumLabel,
                                                    tone: durumTone,
                                                  ),
                                                  if (kod.isNotEmpty)
                                                    AppStatusChip(
                                                      label: 'Kod: $kod',
                                                      tone:
                                                          AppStatusTone.neutral,
                                                    ),
                                                ],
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
                  const SizedBox(height: AppSpacing.md),
                  Card(
                    child: Padding(
                      padding: AppSpacing.cardPadding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Dönem Geçişi',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            'Mevcut bütçeyi arşivler, eski işletme projesini kapatır '
                            've yeni 1 yıllık dönem başlatır.',
                            style: TextStyle(color: c.secondaryText),
                          ),
                          if (_donemMsg != null) ...[
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              _donemMsg!,
                              style: TextStyle(
                                color: _donemErr ? c.dangerText : c.successText,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.sm),
                          OutlinedButton.icon(
                            onPressed: _donemBusy ? null : () => _donemKapat(),
                            icon: const Icon(Icons.event_repeat_outlined),
                            label: Text(
                              _donemBusy
                                  ? 'İşleniyor...'
                                  : 'Dönemi Kapat ve Arşivle',
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          TextButton.icon(
                            onPressed: () => context.push(
                              '/yapi/${widget.yapiId}/devir-teslim',
                            ),
                            icon: const Icon(
                              Icons.assignment_turned_in_outlined,
                            ),
                            label: const Text('Devir-Teslim Tutanakları'),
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

class _RaporSatir extends StatelessWidget {
  const _RaporSatir({required this.etiket, required this.deger});

  final String etiket;
  final String deger;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: AppSpacing.sm,
        children: [
          Text(etiket, style: AppTypography.body(c.secondaryText)),
          Text(deger, style: AppTypography.money(c.brandText)),
        ],
      ),
    );
  }
}
