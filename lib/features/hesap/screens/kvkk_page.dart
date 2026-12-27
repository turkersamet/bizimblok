import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';

final kvkkTalepleriProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'kvkkTalepleriListele',
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/hesap/kvkk` — KVKK Veri Dışa Aktarma (`24 sa` rate-limit) ve
/// Hesap / Kişisel Veri Silme talebi ekranı.
class KvkkPage extends ConsumerStatefulWidget {
  const KvkkPage({super.key});

  @override
  ConsumerState<KvkkPage> createState() => _KvkkPageState();
}

class _KvkkPageState extends ConsumerState<KvkkPage> {
  bool _busy = false;
  String? _message;
  bool _isError = false;

  Future<void> _exportData() async {
    setState(() {
      _busy = true;
      _message = null;
      _isError = false;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc('kvkkVeriDisaAktar');
      final jsonStr = const JsonEncoder.withIndent('  ').convert(res['veri']);
      await Clipboard.setData(ClipboardData(text: jsonStr));
      if (mounted) {
        setState(() {
          _message =
              'Veri paketiniz JSON olarak panoya kopyalandı. (24 saatte 1 limit)';
          _isError = false;
        });
      }
      ref.invalidate(kvkkTalepleriProvider);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _message = e.userMessage;
          _isError = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _message = 'Veri dışa aktarılamadı: $e';
          _isError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _eraseData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Verilerimi Sil'),
        content: const Text(
          'İletişim bilgileriniz kapatılır ve kişisel alanlarınız temizlenir. '
          'KMK/vergi gereği resmi finansal kayıtlar 10 yıl yasal saklama kapsamında korunur. '
          'Devam etmek istiyor musunuz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ctx.appColors.dangerText,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Onayla ve Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() {
      _busy = true;
      _message = null;
      _isError = false;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'kvkkVeriSilmeIsle',
            body: <String, dynamic>{'gerekce': 'Kullanıcı talebi'},
          );
      final hold = res['hukukiSaklama'] == true;
      if (mounted) {
        setState(() {
          _message = hold
              ? 'Talebiniz işlendi. Aktif dava nedeniyle hassas veriler hukuki saklama altında tutuldu.'
              : 'KVKK silme talebiniz tamamlandı ve iletişim kanallarınız kapatıldı.';
          _isError = false;
        });
      }
      ref.invalidate(kvkkTalepleriProvider);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _message = e.userMessage;
          _isError = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _message = 'Silme talebi işlenemedi: $e';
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
      appBar: AppBar(title: const Text('KVKK & Gizlilik')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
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
                            'Veri Haklarınız',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            '6698 sayılı KVKK kapsamında kişisel verilerinizi dışa aktarabilir '
                            'veya silinmesini talep edebilirsiniz.',
                            style: TextStyle(color: c.secondaryText),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          OutlinedButton.icon(
                            onPressed: _busy ? null : _exportData,
                            icon: const Icon(Icons.download_outlined),
                            label: const Text('Verilerimi Dışa Aktar (JSON)'),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextButton.icon(
                            onPressed: _busy ? null : _eraseData,
                            style: TextButton.styleFrom(
                              foregroundColor: c.dangerText,
                            ),
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Verilerimi Sil'),
                          ),
                          if (_message != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              decoration: BoxDecoration(
                                color: _isError
                                    ? c.dangerContainer
                                    : c.successContainer,
                                borderRadius: AppRadius.controlBorder,
                              ),
                              child: Text(
                                _message!,
                                style: TextStyle(
                                  color: _isError
                                      ? c.dangerText
                                      : c.successText,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ref
                      .watch(kvkkTalepleriProvider)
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
                                        'Geçmiş KVKK Taleplerim',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: AppSpacing.xs),
                                      ...items.map((t) {
                                        final dt = DateTime.tryParse(
                                          (t['olusturulma_tarihi']
                                                  as String?) ??
                                              '',
                                        );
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
                                                    t['tip'] == 'erase'
                                                        ? 'Veri Silme'
                                                        : 'Veri Dışa Aktarma',
                                                  ),
                                                  if (dt != null)
                                                    Text(
                                                      formatTarihSaatTR(dt),
                                                      style: TextStyle(
                                                        color: c.secondaryText,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              AppStatusChip(
                                                label:
                                                    (t['durum'] as String?) ??
                                                    '-',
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
        ),
      ),
    );
  }
}
