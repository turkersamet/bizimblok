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
                      const SizedBox(height: AppSpacing.xs),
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
