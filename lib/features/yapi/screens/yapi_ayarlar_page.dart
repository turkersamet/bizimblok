import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_badges.dart';
import 'yapi_kurulum_checklist_page.dart';

/// `/yapi/:yapiId/ayarlar` — Yapı ayarları ve canlı `yapiAyarlariGuncelle` kaydı.
class YapiAyarlarPage extends ConsumerStatefulWidget {
  const YapiAyarlarPage({super.key, required this.yapiId});

  final String yapiId;

  @override
  ConsumerState<YapiAyarlarPage> createState() => _YapiAyarlarPageState();
}

class _YapiAyarlarPageState extends ConsumerState<YapiAyarlarPage> {
  final _vergiNoCtrl = TextEditingController();
  final _vergiDairesiCtrl = TextEditingController();
  final _sgkNoCtrl = TextEditingController();
  final _yonetimPlaniCtrl = TextEditingController();
  final _mersisCtrl = TextEditingController();
  final _adresCtrl = TextEditingController();
  bool _saving = false;
  String? _statusMsg;
  bool _isError = false;

  @override
  void dispose() {
    _vergiNoCtrl.dispose();
    _vergiDairesiCtrl.dispose();
    _sgkNoCtrl.dispose();
    _yonetimPlaniCtrl.dispose();
    _mersisCtrl.dispose();
    _adresCtrl.dispose();
    super.dispose();
  }

  Future<void> _kaydet() async {
    setState(() {
      _saving = true;
      _statusMsg = null;
      _isError = false;
    });
    final ayarlar = <String, dynamic>{
      if (_adresCtrl.text.trim().isNotEmpty) 'adres': _adresCtrl.text.trim(),
      if (_sgkNoCtrl.text.trim().isNotEmpty)
        'sgkSicilNo': _sgkNoCtrl.text.trim(),
      if (_yonetimPlaniCtrl.text.trim().isNotEmpty)
        'yonetimPlaniTarihi': _yonetimPlaniCtrl.text.trim(),
      if (_mersisCtrl.text.trim().isNotEmpty)
        'mersisNo': _mersisCtrl.text.trim(),
    };
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'yapiAyarlariGuncelle',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              if (_vergiNoCtrl.text.trim().isNotEmpty)
                'vergiNumarasi': _vergiNoCtrl.text.trim(),
              if (_vergiDairesiCtrl.text.trim().isNotEmpty)
                'vergiDairesi': _vergiDairesiCtrl.text.trim(),
              if (ayarlar.isNotEmpty) 'ayarlar': ayarlar,
            },
          );
      ref.invalidate(proaktifRehberProvider(widget.yapiId));
      if (mounted) {
        setState(() {
          _statusMsg = 'Resmi yapı bilgileri güncellendi.';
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

  Future<void> _openDemirbasDialog() async {
    final alanCtrl = TextEditingController(text: 'Asansör');
    final adCtrl = TextEditingController();
    final markaCtrl = TextEditingController();
    final seriCtrl = TextEditingController();
    final garantiCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ortak Alan & Demirbaş Ekle'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: alanCtrl,
                decoration: const InputDecoration(
                  labelText: 'Ortak Alan (Asansör / Kazan / Havuz)',
                ),
              ),
              TextField(
                controller: adCtrl,
                decoration: const InputDecoration(labelText: 'Demirbaş Adı'),
              ),
              TextField(
                controller: markaCtrl,
                decoration: const InputDecoration(labelText: 'Marka / Model'),
              ),
              TextField(
                controller: seriCtrl,
                decoration: const InputDecoration(labelText: 'Seri No'),
              ),
              TextField(
                controller: garantiCtrl,
                decoration: const InputDecoration(
                  labelText: 'Garanti Bitiş (GG.AA.YYYY)',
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
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    final alan = alanCtrl.text.trim();
    final ad = adCtrl.text.trim();
    final marka = markaCtrl.text.trim();
    final seri = seriCtrl.text.trim();
    final garanti = garantiCtrl.text.trim();
    alanCtrl.dispose();
    adCtrl.dispose();
    markaCtrl.dispose();
    seriCtrl.dispose();
    garantiCtrl.dispose();
    if (ok != true || ad.isEmpty || !mounted) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'demirbasKaydet',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'alanAdi': alan,
              'ad': ad,
              if (marka.isNotEmpty) 'markaModel': marka,
              if (seri.isNotEmpty) 'seriNo': seri,
              if (garanti.isNotEmpty) 'garantiBitis': garanti,
            },
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Demirbaş envantere kaydedildi.')),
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

  Future<void> _showYaklasanZamanlar() async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'yaklasanZamanlarGetir',
            body: <String, dynamic>{'yapiId': widget.yapiId},
          );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Yaklaşan Süreler & Otomatik Takvim'),
          content: Text(
            'İşletme Projesi Bitişi: ${res['projeBitisTarihi'] ?? '-'}\n'
            'Kalan Gün: ${res['projeKalanGun'] ?? '-'}\n'
            '30 Gün İçinde Vadesi Gelen: ${res['yaklasanOdeme30G'] ?? 0}\n'
            'Vadesi Geçmiş Ödeme: ${res['vadesiGecenOdeme'] ?? 0}\n'
            'Aktif Periyodik Şablon: ${res['aktifPeriyodikSablon'] ?? 0}\n'
            'Kayıtlı Demirbaş: ${res['demirbasSayisi'] ?? 0}',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Kapat'),
            ),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _openBolumBirlestirDialog() async {
    final kCtrl = TextEditingController();
    final hCtrl = TextEditingController();
    final nCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bölüm Birleştirme / Bölme Kaydı'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: kCtrl,
              decoration: const InputDecoration(labelText: 'Kaynak Bölüm ID'),
            ),
            TextField(
              controller: hCtrl,
              decoration: const InputDecoration(labelText: 'Hedef Bölüm ID'),
            ),
            TextField(
              controller: nCtrl,
              decoration: const InputDecoration(labelText: 'Açıklama / Karar'),
            ),
          ],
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
    final k = kCtrl.text.trim();
    final h = hCtrl.text.trim();
    final n = nCtrl.text.trim();
    kCtrl.dispose();
    hCtrl.dispose();
    nCtrl.dispose();
    if (ok != true || k.isEmpty || h.isEmpty || !mounted) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'bolumBirlestirPlan',
            body: <String, dynamic>{
              'yapiId': widget.yapiId,
              'kaynakBolumId': k,
              'hedefBolumId': h,
              if (n.isNotEmpty) 'not': n,
            },
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Bölüm yapı değişikliği muhasebe izi korunarak kaydedildi.',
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
    final flags = ref.watch(featureFlagsProvider);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yapı Ayarları'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Envanter ve takvim',
            onSelected: (v) {
              if (v == 'demirbas') {
                _openDemirbasDialog();
              } else if (v == 'takvim') {
                _showYaklasanZamanlar();
              } else if (v == 'birlestir') {
                _openBolumBirlestirDialog();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'demirbas',
                child: Text('Ortak Alan & Demirbaş Envanteri'),
              ),
              PopupMenuItem(
                value: 'takvim',
                child: Text('Yaklaşan Süreler & Takvim'),
              ),
              PopupMenuItem(
                value: 'birlestir',
                child: Text('Bölüm Birleştirme / Bölme Kaydı'),
              ),
            ],
          ),
        ],
      ),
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
                            'Resmi & Kurumsal Bilgiler',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextField(
                            controller: _vergiNoCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Vergi Kimlik No (10 hane)',
                              prefixIcon: Icon(Icons.badge_outlined),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextField(
                            controller: _vergiDairesiCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Vergi Dairesi',
                              prefixIcon: Icon(Icons.account_balance_outlined),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextField(
                            controller: _sgkNoCtrl,
                            decoration: const InputDecoration(
                              labelText: 'SGK İşyeri Sicil No (Opsiyonel)',
                              prefixIcon: Icon(Icons.work_outline),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextField(
                            controller: _yonetimPlaniCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Yönetim Planı Tarihi (GG.AA.YYYY)',
                              prefixIcon: Icon(Icons.event_note_outlined),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextField(
                            controller: _mersisCtrl,
                            decoration: const InputDecoration(
                              labelText: 'MERSİS / E-Tebligat (Opsiyonel)',
                              prefixIcon: Icon(Icons.mark_email_read_outlined),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextField(
                            controller: _adresCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Açık Adres',
                              prefixIcon: Icon(Icons.location_on_outlined),
                            ),
                          ),
                          if (_statusMsg != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              _statusMsg!,
                              style: TextStyle(
                                color: _isError ? c.dangerText : c.successText,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          FilledButton.icon(
                            onPressed: _saving ? null : _kaydet,
                            icon: const Icon(Icons.save_outlined),
                            label: Text(
                              _saving ? 'Kaydediliyor...' : 'Ayarları Kaydet',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Card(
                    child: ListTile(
                      title: const Text('Otomatik Gecikme Faizi'),
                      subtitle: Text(
                        flags.faz2OtomasyonAktif
                            ? 'Gece faiz motoru aktif.'
                            : 'Otomatik faiz Faz 2 ile aktifleşecektir.',
                      ),
                      trailing: AppStatusChip(
                        label: flags.faz2OtomasyonAktif
                            ? 'Aktif'
                            : "Faz 2'de aktif",
                        tone: flags.faz2OtomasyonAktif
                            ? AppStatusTone.success
                            : AppStatusTone.neutral,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Card(
                    child: ListTile(
                      title: const Text('Avans Havuzu (Fazla Ödeme)'),
                      subtitle: Text(
                        flags.faz2OtomasyonAktif
                            ? 'Fazla ödemeler avans havuzuna aktarılır.'
                            : 'Fazla ödeme Faz 2 ile aktifleşecektir.',
                      ),
                      trailing: AppStatusChip(
                        label: flags.faz2OtomasyonAktif
                            ? 'Aktif'
                            : "Faz 2'de aktif",
                        tone: flags.faz2OtomasyonAktif
                            ? AppStatusTone.success
                            : AppStatusTone.neutral,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.credit_card_outlined),
                      title: const Text('Sanal POS Ayarları (6493)'),
                      subtitle: const Text(
                        'Online tahsilat sağlayıcısı ve ödeme niyetleri',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(
                        '/yapi/${widget.yapiId}/ayarlar/sanal-pos',
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.upload_file_outlined),
                      title: const Text('Toplu Veri Aktarımı'),
                      subtitle: const Text(
                        'Dry-run doğrulamalı bölüm içe aktarma',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(
                        '/onboarding-import?yapiId=${widget.yapiId}',
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Yapı ID: ${widget.yapiId}',
                    style: AppTypography.meta(c.secondaryText),
                    textAlign: TextAlign.center,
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
