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

final bildirimKuyruguProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'bildirimKuyruguListele',
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/sistem/bildirim-kuyrugu` & `/sistem/dlq` — Faz 2.6 SMS / E-posta
/// bildirim kuyruğu ve başarısız kayıtları yeniden deneme ekranı.
class BildirimKuyruguPage extends ConsumerWidget {
  const BildirimKuyruguPage({super.key});

  Future<void> _yenidenDene(
    BuildContext context,
    WidgetRef ref,
    String bildirimId,
  ) async {
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'bildirimYenidenDene',
            body: <String, dynamic>{'bildirimId': bildirimId},
          );
      ref.invalidate(bildirimKuyruguProvider);
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _kuyruguIsle(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc('bildirimKuyruguIsle', body: const <String, dynamic>{});
      ref.invalidate(bildirimKuyruguProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gönderilen: ${res['gonderilen'] ?? 0} · Atlanan: ${res['atlanan'] ?? 0}',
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

  Future<void> _iysAyarDialog(BuildContext context, WidgetRef ref) async {
    final orgCtrl = TextEditingController();
    final senderCtrl = TextEditingController(text: 'BIZIMBLOK');
    final epostaCtrl = TextEditingController();
    bool iysAktif = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('İYS & Gönderici Başlığı'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: orgCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Organizasyon ID',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: senderCtrl,
                  maxLength: 11,
                  decoration: const InputDecoration(
                    labelText: 'SMS Sender ID (maks 11)',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: epostaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'E-posta Gönderici (Opsiyonel)',
                    hintText: 'bildirim@bizimblok.app',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('İYS Kontrolü Aktif'),
                  value: iysAktif,
                  onChanged: (v) => setDlg(() => iysAktif = v),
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
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    final orgId = orgCtrl.text.trim();
    final senderId = senderCtrl.text.trim();
    final eposta = epostaCtrl.text.trim();
    orgCtrl.dispose();
    senderCtrl.dispose();
    epostaCtrl.dispose();
    if (ok != true || orgId.isEmpty) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'iysSenderAyarKaydet',
            body: <String, dynamic>{
              'organizasyonId': orgId,
              'smsSenderId': senderId,
              'iysAktifMi': iysAktif,
              if (eposta.isNotEmpty) 'epostaGonderici': eposta,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('İYS / Sender ID ayarları kaydedildi.')),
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

  Future<void> _webhookDialog(BuildContext context, WidgetRef ref) async {
    String kanal = 'eposta';
    String olay = 'hardBounce';
    final adresCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Bounce / Şikayet Kaydı'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: kanal,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Kanal'),
                  items: const [
                    DropdownMenuItem(value: 'eposta', child: Text('E-posta')),
                    DropdownMenuItem(value: 'sms', child: Text('SMS')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDlg(() => kanal = v);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<String>(
                  initialValue: olay,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Olay'),
                  items: const [
                    DropdownMenuItem(
                      value: 'hardBounce',
                      child: Text('Hard Bounce'),
                    ),
                    DropdownMenuItem(
                      value: 'complaint',
                      child: Text('Complaint (Şikayet)'),
                    ),
                    DropdownMenuItem(value: 'iysRed', child: Text('İYS Ret')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDlg(() => olay = v);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: adresCtrl,
                  decoration: const InputDecoration(labelText: 'Hedef Adres'),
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
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    final adres = adresCtrl.text.trim();
    adresCtrl.dispose();
    if (ok != true || adres.isEmpty) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'bildirimWebhookIsle',
            body: <String, dynamic>{
              'kanal': kanal,
              'hedefAdres': adres,
              'olay': olay,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Adres supresyon listesine eklendi.')),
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.appColors;
    final asyncList = ref.watch(bildirimKuyruguProvider);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Bildirim Kuyruğu & DLQ')),
      body: SafeArea(
        child: asyncList.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(bildirimKuyruguProvider),
          ),
          data: (list) => ListView(
            padding: EdgeInsets.all(pad),
            children: [
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  FilledButton.icon(
                    onPressed: () => _kuyruguIsle(context, ref),
                    icon: const Icon(Icons.play_arrow_outlined),
                    label: const Text('Kuyruğu İşle'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        final res = await ref
                            .read(apiClientProvider)
                            .callRpc(
                              'bildirimKuyruguIptalEt',
                              body: const <String, dynamic>{
                                'sebep': 'Hatalı toplu gönderim iptali',
                              },
                            );
                        ref.invalidate(bildirimKuyruguProvider);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'İptal edilen kuyruk kaydı: ${res['iptalEdilenSayi'] ?? 0}',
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
                    icon: const Icon(Icons.cancel_schedule_send_outlined),
                    label: const Text('Kuyruğu İptal Et'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _iysAyarDialog(context, ref),
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('İYS / Sender ID'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _webhookDialog(context, ref),
                    icon: const Icon(Icons.block_outlined),
                    label: const Text('Bounce / Şikayet'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: c.warningContainer,
                  borderRadius: AppRadius.controlBorder,
                ),
                child: Text(
                  'Not: Canlı SMS/E-posta gönderimi için sağlayıcı API anahtarı '
                  've İYS gönderici başlığı (sender ID) tanımlanmalıdır.',
                  style: TextStyle(color: c.warningText),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (list.isEmpty)
                const AppEmptyState(
                  title: 'Bildirim kuyruğu boş.',
                  description:
                      'Planlanan, gönderilen veya başarısız bildirimler burada izlenir.',
                  icon: Icons.mark_email_read_outlined,
                )
              else
                for (final item in list) ...[
                  Card(
                    child: Padding(
                      padding: AppSpacing.cardPadding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xxs,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    (item['baslik'] as String?) ?? 'Bildirim',
                                    style: AppTypography.body(
                                      c.brandText,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${item['kanal']} · ${formatTarihSaatTR(DateTime.tryParse((item['planlanan_zaman'] as String?) ?? '') ?? DateTime.now())}',
                                    style: AppTypography.meta(c.secondaryText),
                                  ),
                                ],
                              ),
                              AppStatusChip(
                                label: (item['durum'] as String?) ?? '-',
                                tone: item['durum'] == 'basarisiz'
                                    ? AppStatusTone.danger
                                    : (item['durum'] == 'gonderildi'
                                          ? AppStatusTone.success
                                          : AppStatusTone.warning),
                              ),
                            ],
                          ),
                          if ((item['hata_mesaji'] as String?)?.isNotEmpty ==
                              true) ...[
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              item['hata_mesaji'] as String,
                              style: AppTypography.meta(c.dangerText),
                            ),
                          ],
                          if (item['durum'] == 'basarisiz') ...[
                            const SizedBox(height: AppSpacing.xs),
                            Align(
                              alignment: Alignment.centerRight,
                              child: OutlinedButton(
                                onPressed: () => _yenidenDene(
                                  context,
                                  ref,
                                  (item['id'] as String?) ?? '',
                                ),
                                child: const Text('Yeniden Dene'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
            ],
          ),
        ),
      ),
    );
  }
}
