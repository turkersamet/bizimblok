import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/whatsapp_helper.dart';
import '../../../core/widgets/app_badges.dart';

/// `/sakin/bakiye` — Malik, Kiracı, Ayrılan Malik/Kiracı ve Hane Halkı için
/// tek net ödenecek tutar + açılır "Detayı Göster" + canlı `sakinBakiyeOzeti`
/// ve PII içermeyen WhatsApp hatırlatma metni.
class SakinBakiyePage extends ConsumerStatefulWidget {
  const SakinBakiyePage({
    super.key,
    this.toplamKurus = 0,
    this.anaparaKurus = 0,
    this.faizKurus = 0,
  });

  final int toplamKurus;
  final int anaparaKurus;
  final int faizKurus;

  @override
  ConsumerState<SakinBakiyePage> createState() => _SakinBakiyePageState();
}

class _SakinBakiyePageState extends ConsumerState<SakinBakiyePage> {
  bool _detayAcik = false;
  Map<String, dynamic>? _live;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    try {
      final res = await ref.read(apiClientProvider).callRpc('sakinBakiyeOzeti');
      if (mounted) setState(() => _live = res);
    } catch (e) {
      debugPrint('sakinBakiyeOzeti yüklenemedi: $e');
      // Test/önizleme modunda başlangıç parametreleriyle devam eder.
    }
  }

  Future<void> _dayanakTalep(String yapiId) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Dayanak Belge / İtiraz Talebi'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Açıklama',
            hintText: 'Hangi dönem/karar için belge talep ediyorsunuz?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Gönder'),
          ),
        ],
      ),
    );
    final aciklama = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || aciklama.length < 5 || !mounted) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'sakinDayanakTalepEt',
            body: <String, dynamic>{'yapiId': yapiId, 'aciklama': aciklama},
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Talebiniz yönetime iletildi.')),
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

  Future<void> _showHisseMuafiyet(String? yapiId) async {
    if (yapiId == null || yapiId.isEmpty) return;
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'bolumHisseVeMuafiyetOzeti',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      final adet = ((res['items'] as List?) ?? const []).length;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$adet bölüm için hisse ve muafiyet özeti yüklendi.'),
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

  Future<void> _showYaklasanVadeler(String? yapiId) async {
    if (yapiId == null || yapiId.isEmpty) return;
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'sakinYaklasanVadeler',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '7 gün içinde ${res['yaklasanAdet'] ?? 0} vade · '
              '${formatKurusTL((res['yaklasanToplamKurus'] as num?)?.toInt() ?? 0)}',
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

  Future<void> _showMalikCokluOzet(String? yapiId) async {
    if (yapiId == null || yapiId.isEmpty) return;
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'malikCokluBolumOzeti',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Çoklu Bölüm & Sorumluluk'),
          content: Text(
            'Bölüm Sayısı: ${res['bolumSayisi'] ?? 0}\n'
            'Malik (Demirbaş/Yatırım): ${formatKurusTL((res['malikSorumlulukKurus'] as num?)?.toInt() ?? 0)}\n'
            'Kiracı (İşletme/Tüketim): ${formatKurusTL((res['kiraciIsletmeKurus'] as num?)?.toInt() ?? 0)}\n'
            'Toplam Açık: ${formatKurusTL((res['toplamAcikKurus'] as num?)?.toInt() ?? 0)}',
          ),
          actions: [
            TextButton(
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

  Future<void> _showTuketimKirilimi(String? yapiId) async {
    if (yapiId == null || yapiId.isEmpty) return;
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'sakinTuketimKirilimi',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${res['formulu']} · ${res['kayitSayisi'] ?? 0} kayıt · '
            '${formatKurusTL((res['toplamTuketimTahakkukKurus'] as num?)?.toInt() ?? 0)}',
          ),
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

  Future<void> _showGecmisMakbuzlar(String? yapiId) async {
    if (yapiId == null || yapiId.isEmpty) return;
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'sakinDonemMakbuzlariListele',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      final items = ((res['items'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Geçmiş Ödeme Makbuzlarım'),
          content: SingleChildScrollView(
            child: items.isEmpty
                ? const Text('Henüz kayıtlı tahsilat makbuzu yok.')
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: items
                        .map(
                          (m) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              '${formatKurusTL((m['tutarKurus'] as num?)?.toInt() ?? 0)} · ${m['yontem'] ?? ''} · ${m['aciklama'] ?? ''}',
                            ),
                          ),
                        )
                        .toList(),
                  ),
          ),
          actions: [
            TextButton(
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

  Future<void> _showRezervasyonOncelik(String? yapiId) async {
    if (yapiId == null || yapiId.isEmpty) return;
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'sakinRezervasyonOncelikKontrol',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'bolumId': '',
              'rolTipi': 'malik',
            },
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Öncelikli rol: ${res['oncelikliRol']} '
            '(${res['aktifKiraciVarMi'] == true ? 'Aktif kiracı var' : 'Kiracı yok'})',
          ),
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

  Future<void> _borcuYokturKontrol(String? yapiId) async {
    if (yapiId == null || yapiId.isEmpty) return;
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'sakinBorcuYokturKontrol',
            body: <String, dynamic>{'yapiId': yapiId, 'hedefId': ''},
          );
      if (!mounted) return;
      final yok = res['borcuYokturMu'] == true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            yok
                ? 'Borcu Yoktur · Kod: ${res['dogrulamaKodu']}'
                : 'Açık borç var: ${formatKurusTL((res['acikBorcKurus'] as num?)?.toInt() ?? 0)} · Kod: ${res['dogrulamaKodu']}',
          ),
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

  Future<void> _malikBildirimDialog(String tip, String yapiId) async {
    if (yapiId.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Bağlı yapı bulunamadı.')));
      return;
    }
    final (baslik, hint) = switch (tip) {
      'kiraci_bildir' => (
        'Yeni Kiracı / Çıkış Bildirimi',
        'Kiracı adı, giriş/çıkış tarihi ve telefon bilgisi',
      ),
      'aile_ekle' => (
        'Hane Halkı (Sakin) Ekleme Talebi',
        'Aile ferdinin adı ve telefonu (mali veriler kapalı)',
      ),
      'tasinma' => (
        'Taşınma / Tadilat / Plaka Bildirimi',
        'Tarih, saat, araç plakası veya evcil hayvan notu',
      ),
      _ => (
        'Borcu Yoktur / Dönem Ekstresi Talebi',
        'İstenen dönem veya satış/depozito amaçlı belge notu',
      ),
    };
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(baslik),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: InputDecoration(labelText: 'Detay', hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yönetime Gönder'),
          ),
        ],
      ),
    );
    final metin = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || metin.length < 5 || !mounted) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'sakinDayanakTalepEt',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'aciklama': '[$baslik] $metin',
            },
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bildiriminiz yönetime iletildi.')),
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
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    final finansGorunur = _live?['finansGorunurMu'] != false;
    final arsivMi = _live?['arsivMi'] == true;
    final toplam = _live != null
        ? ((_live!['toplamKurus'] as num?)?.toInt() ?? widget.toplamKurus)
        : widget.toplamKurus;
    final anapara = _live != null
        ? ((_live!['anaparaKurus'] as num?)?.toInt() ?? widget.anaparaKurus)
        : widget.anaparaKurus;
    final faiz = _live != null
        ? ((_live!['faizKurus'] as num?)?.toInt() ?? widget.faizKurus)
        : widget.faizKurus;
    final kiraciGecikmis =
        (_live?['kiraciGecikmisKurus'] as num?)?.toInt() ?? 0;
    final items = ((_live?['items'] as List?) ?? const [])
        .cast<Map<String, dynamic>>();
    final roller = ((_live?['roller'] as List?) ?? const [])
        .cast<Map<String, dynamic>>();
    final ilkYapiId = items.isNotEmpty
        ? '${items.first['yapiId'] ?? ''}'
        : roller.isNotEmpty
        ? '${roller.first['yapiId'] ?? ''}'
        : '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bakiye & Ödeme'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Malik / Sakin işlemleri',
            onSelected: (v) {
              if (v == 'borcu_yoktur_qr') {
                _borcuYokturKontrol(ilkYapiId);
              } else if (v == 'coklu_bolum') {
                _showMalikCokluOzet(ilkYapiId);
              } else if (v == 'tuketim') {
                _showTuketimKirilimi(ilkYapiId);
              } else if (v == 'makbuzlar') {
                _showGecmisMakbuzlar(ilkYapiId);
              } else if (v == 'rezervasyon_oncelik') {
                _showRezervasyonOncelik(ilkYapiId);
              } else if (v == 'hisse_muafiyet') {
                _showHisseMuafiyet(ilkYapiId);
              } else if (v == 'yaklasan_vade') {
                _showYaklasanVadeler(ilkYapiId);
              } else if (v == 'acil_numaralar') {
                showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Acil Durum Numaraları'),
                    content: const Text(
                      '112 — Acil Çağrı (Polis / İtfaiye / Ambulans)\n'
                      '187 — Doğalgaz Acil\n'
                      '186 — Elektrik Arıza\n'
                      '185 — Su Arıza\n'
                      '122 — AFAD',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Kapat'),
                      ),
                    ],
                  ),
                );
              } else {
                _malikBildirimDialog(v, ilkYapiId);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'acil_numaralar',
                child: Text('Acil Durum Numaraları (112/187)'),
              ),
              PopupMenuItem(
                value: 'hisse_muafiyet',
                child: Text('Hisse & Muafiyet Özeti'),
              ),
              PopupMenuItem(
                value: 'yaklasan_vade',
                child: Text('Yaklaşan Vadeler (7 Gün)'),
              ),
              PopupMenuItem(
                value: 'coklu_bolum',
                child: Text('Çoklu Bölüm & Sorumluluk'),
              ),
              PopupMenuItem(
                value: 'tuketim',
                child: Text('Tüketim & Paylaşım Formülü'),
              ),
              PopupMenuItem(
                value: 'makbuzlar',
                child: Text('Geçmiş Ödeme Makbuzlarım'),
              ),
              PopupMenuItem(
                value: 'rezervasyon_oncelik',
                child: Text('Rezervasyon Öncelik Kontrolü'),
              ),
              PopupMenuItem(
                value: 'borcu_yoktur_qr',
                child: Text('Borcu Yoktur QR Doğrula'),
              ),
              PopupMenuItem(
                value: 'kiraci_bildir',
                child: Text('Yeni Kiracı / Çıkış Bildir'),
              ),
              PopupMenuItem(
                value: 'aile_ekle',
                child: Text('Hane Halkı (Sakin) Talebi'),
              ),
              PopupMenuItem(
                value: 'tasinma',
                child: Text('Taşınma / Tadilat / Plaka Bildir'),
              ),
              PopupMenuItem(
                value: 'belge',
                child: Text('Borcu Yoktur / Ekstre Talebi'),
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
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (arsivMi) ...[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: c.cardSurface,
                        border: Border.all(color: c.border),
                        borderRadius: AppRadius.controlBorder,
                      ),
                      child: const Text(
                        'Salt-okunur eski dönem arşivi. Güncel bina duyuru ve '
                        'sakin bilgileri erişiminize kapalıdır.',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  if (!finansGorunur)
                    Card(
                      child: Padding(
                        padding: AppSpacing.cardPadding,
                        child: Text(
                          'Hane halkı (sakin) profilinde finansal borç ve '
                          'ödeme verileri gösterilmez. Duyuru, talep, anket '
                          've rezervasyon modüllerini kullanabilirsiniz.',
                          style: AppTypography.body(c.secondaryText),
                        ),
                      ),
                    )
                  else
                    Card(
                      child: Padding(
                        padding: AppSpacing.cardPadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xxs,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Ödenecek Toplam',
                                  style: AppTypography.meta(c.secondaryText),
                                ),
                                if (toplam == 0)
                                  const AppStatusChip(
                                    label: 'Borcunuz Yok',
                                    tone: AppStatusTone.success,
                                  ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              formatKurusTL(toplam),
                              style: AppTypography.kpi(c.brandText),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            TextButton.icon(
                              onPressed: () =>
                                  setState(() => _detayAcik = !_detayAcik),
                              icon: Icon(
                                _detayAcik
                                    ? Icons.expand_less
                                    : Icons.expand_more,
                              ),
                              label: Text(
                                _detayAcik ? 'Detayı Gizle' : 'Detayı Göster',
                              ),
                            ),
                            if (_detayAcik) ...[
                              const Divider(),
                              const SizedBox(height: AppSpacing.xs),
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: AppSpacing.sm,
                                children: [
                                  Text(
                                    'Anapara',
                                    style: AppTypography.body(c.secondaryText),
                                  ),
                                  Text(
                                    formatKurusTL(anapara),
                                    style: AppTypography.money(c.brandText),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: AppSpacing.sm,
                                children: [
                                  Text(
                                    'Gecikme / Temerrüt Faizi',
                                    style: AppTypography.body(c.secondaryText),
                                  ),
                                  Text(
                                    formatKurusTL(faiz),
                                    style: AppTypography.money(c.secondaryText),
                                  ),
                                ],
                              ),
                              if (items.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.xs),
                                const Divider(),
                                for (final t in items)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 2,
                                    ),
                                    child: Text(
                                      '• ${t['aciklama'] ?? ''} — '
                                      '${formatKurusTL((t['tutarKurus'] as num?)?.toInt() ?? 0)}',
                                    ),
                                  ),
                              ],
                            ],
                            const SizedBox(height: AppSpacing.md),
                            OutlinedButton.icon(
                              onPressed: () async {
                                final msg = WhatsAppReminderHelper.buildMessage(
                                  adBasHarf: 'Sakin',
                                  yapiAdi: 'Bizim Blok',
                                  bolumEtiketi: 'Bölüm',
                                  donem: 'Güncel Dönem',
                                  tutarKurus: toplam,
                                  sonOdeme: DateTime.now().add(
                                    const Duration(days: 7),
                                  ),
                                  kisaLink: 'https://bizimblok.app',
                                );
                                await Clipboard.setData(
                                  ClipboardData(text: msg),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'WhatsApp hatırlatma metni kopyalandı.',
                                      ),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.chat_outlined),
                              label: const Text(
                                'WhatsApp Hatırlatma Metnini Kopyala',
                              ),
                            ),
                            if (ilkYapiId.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.xs),
                              TextButton.icon(
                                onPressed: () => _dayanakTalep(ilkYapiId),
                                icon: const Icon(Icons.description_outlined),
                                label: const Text(
                                  'Dayanak Belge / İtiraz Talebi',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  if (kiraciGecikmis > 0) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Card(
                      child: ListTile(
                        title: const Text('Kiracılı Daire Gecikme Özeti'),
                        subtitle: const Text(
                          'KMK gereği yalnızca gecikmiş tutar gösterilir; '
                          'kiracının kişisel ödeme detayları gizlidir.',
                        ),
                        trailing: AppStatusChip(
                          label: formatKurusTL(kiraciGecikmis),
                          tone: AppStatusTone.warning,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
