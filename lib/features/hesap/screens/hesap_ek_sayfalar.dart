import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';

/// `/hesap/ibanlar` — Kullanıcının kayıtlı IBAN'ları ekranı.
class HesapIbanlarPage extends StatelessWidget {
  const HesapIbanlarPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kayıtlı IBAN\'larım')),
      body: const SafeArea(
        child: AppEmptyState(
          title: 'Kayıtlı IBAN bulunmuyor.',
          description:
              'Tedarikçi/avukat ödemelerinde kullanılan IBAN bilgileri KVKK kapsamında izole saklanır.',
          icon: Icons.account_balance_outlined,
        ),
      ),
    );
  }
}

/// `/hesap/guvenlik` — Oturum ve şifre güvenliği ekranı.
class HesapGuvenlikPage extends ConsumerWidget {
  const HesapGuvenlikPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.appColors;
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Güvenlik & Oturum')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Card(
                child: Padding(
                  padding: AppSpacing.cardPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Oturum Yönetimi',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Mevcut cihazdaki oturumunuzu güvenli şekilde kapatabilirsiniz.',
                        style: TextStyle(color: c.secondaryText),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      OutlinedButton.icon(
                        onPressed: () async {
                          try {
                            await ref
                                .read(apiClientProvider)
                                .callRpc(
                                  'cihazKaydet',
                                  body: <String, dynamic>{
                                    'cihazId': 'web-cihaz',
                                    'fcmToken': 'sim-token',
                                    'platform': 'web',
                                  },
                                );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Cihaz bildirimi simülasyon olarak kaydedildi.',
                                  ),
                                ),
                              );
                            }
                          } on ApiException catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.userMessage)),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.notifications_active_outlined),
                        label: const Text('Cihaz Kaydet (Simülasyon)'),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      OutlinedButton.icon(
                        onPressed: () async {
                          try {
                            final res = await ref
                                .read(apiClientProvider)
                                .callRpc('tumCihazlardanCikisYap');
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '${res['silinenCihazSayisi'] ?? 0} cihaz oturumu temizlendi.',
                                  ),
                                ),
                              );
                            }
                          } on ApiException catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.userMessage)),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.devices_other_outlined),
                        label: const Text('Tüm Cihazlardan Çıkış Yap'),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const Divider(),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Çift Hesapları Birleştir',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        'Kazara farklı telefon/e-posta ile ikinci bir kayıt '
                        'oluşturduysanız aynı iletişim bilgisini taşıyan '
                        'kayıtlarınızı veri kaybı olmadan tek profilde '
                        'birleştirebilirsiniz.',
                        style: TextStyle(color: c.secondaryText),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _showHesapBirlestirDialog(context, ref),
                        icon: const Icon(Icons.merge_type_outlined),
                        label: const Text('Çift Hesap Kontrol Et ve Birleştir'),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _showTelefonDegistirDialog(context, ref),
                        icon: const Icon(Icons.phone_outlined),
                        label: const Text('Telefon Numaramı Güncelle'),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: c.dangerText,
                        ),
                        onPressed: () async {
                          await FirebaseAuth.instance.signOut();
                          if (context.mounted) context.go('/giris');
                        },
                        icon: const Icon(Icons.logout),
                        label: const Text('Oturumu Kapat'),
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

  Future<void> _showTelefonDegistirDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final ctrl = TextEditingController(text: '+90 ');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Telefon Numaramı Güncelle'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Yeni Telefon Numarası',
            hintText: '+90 505 555 44 55',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Güncelle'),
          ),
        ],
      ),
    );
    final tel = ctrl.text.replaceAll(RegExp(r'\s+'), '');
    ctrl.dispose();
    if (ok != true || !context.mounted) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'telefonDegistir',
            body: <String, dynamic>{'yeniTelefon': tel},
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Telefon numaranız güncellendi ve denetim izine işlendi.',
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
  }

  Future<void> _showHesapBirlestirDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc('hesapBirlestirmeAdaylari');
      final items = ((res['items'] as List?) ?? const <dynamic>[])
          .cast<Map<String, dynamic>>();
      if (!context.mounted) return;
      if (items.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Aynı iletişim bilgisiyle eşleşen ikinci bir hesap bulunamadı.',
            ),
          ),
        );
        return;
      }
      final selected = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Eşleşen Hesapları Birleştir'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Aşağıdaki eşleşen kaydı mevcut aktif hesabınızla '
                'birleştirmek istiyor musunuz? Tüm roller ve mali geçmiş '
                'kayıpsız taşınır.',
              ),
              const SizedBox(height: AppSpacing.sm),
              ...items.map(
                (item) => Card(
                  child: ListTile(
                    title: Text('${item['adiMaskeli'] ?? '***'}'),
                    subtitle: Text(
                      '${item['iletisimMaskeli'] ?? ''} • '
                      '${item['yapiSayisi'] ?? 0} yapı',
                    ),
                    trailing: FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(item),
                      child: const Text('Birleştir'),
                    ),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Kapat'),
            ),
          ],
        ),
      );
      if (selected == null || !context.mounted) return;
      final mergeRes = await ref
          .read(apiClientProvider)
          .callRpc(
            'hesapBirlestir',
            body: <String, dynamic>{
              'kaynakKisiId': selected['kisiId']?.toString() ?? '',
            },
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Hesaplar birleştirildi '
            '(${mergeRes['tasinanRol'] ?? 0} rol, '
            '${mergeRes['tasinanTahakkuk'] ?? 0} tahakkuk, '
            '${mergeRes['tasinanTahsilat'] ?? 0} tahsilat taşındı).',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    } catch (e) {
      debugPrint('Hesap birleştirme hatası: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Hesap birleştirme şu an yapılamadı. Bağlantınızı kontrol edip tekrar deneyin.',
            ),
          ),
        );
      }
    }
  }
}

/// `/bildirimler` & `/yapi/:yapiId/bildirimler` — Bildirim özeti.
class BildirimlerPage extends StatelessWidget {
  const BildirimlerPage({super.key, this.yapiId});

  final String? yapiId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bildirimler')),
      body: SafeArea(
        child: AppEmptyState(
          title: 'Yeni bildirim yok.',
          description: yapiId != null
              ? 'Bu yapıya ait gönderilen/başarısız hatırlatma özetleri burada listelenir.'
              : 'Tüm duyuru ve ödeme bildirimleriniz burada görünür.',
          icon: Icons.notifications_none_outlined,
        ),
      ),
    );
  }
}
