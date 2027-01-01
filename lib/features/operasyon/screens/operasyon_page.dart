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
import '../widgets/operasyon_kartlari.dart';
import 'crud_yonetim_page.dart';

final taleplerProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'taleplerListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

final duyurularProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'duyurularListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

final kararlarProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'kararlarListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

final belgelerProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'belgelerListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

final denetimKayitlariProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'denetimKayitlariListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/yapi/:yapiId/operasyon` — Faz 1.6 birleşik operasyon ve denetim ekranı
/// (`Talepler`, `Duyurular`, `Kararlar`, `Belgeler`, `Denetim`).
class OperasyonPage extends ConsumerWidget {
  const OperasyonPage({super.key, required this.yapiId, this.initialTab = 0});

  final String yapiId;
  final int initialTab;

  Future<void> _openKararYetkiBagla(BuildContext context, WidgetRef ref) async {
    final kararCtrl = TextEditingController();
    final kisiCtrl = TextEditingController();
    String rol = 'yonetici';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Karara Yönetici/Denetçi Bağla'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: kararCtrl,
                decoration: const InputDecoration(labelText: 'Karar No'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: kisiCtrl,
                decoration: const InputDecoration(labelText: 'Kişi Ad Soyad'),
              ),
              const SizedBox(height: AppSpacing.xs),
              DropdownButtonFormField<String>(
                initialValue: rol,
                decoration: const InputDecoration(labelText: 'Rol'),
                items: const [
                  DropdownMenuItem(value: 'yonetici', child: Text('Yönetici')),
                  DropdownMenuItem(value: 'denetci', child: Text('Denetçi')),
                  DropdownMenuItem(value: 'temsilci', child: Text('Temsilci')),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => rol = v);
                },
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
              child: const Text('Bağla'),
            ),
          ],
        ),
      ),
    );
    final karar = kararCtrl.text.trim();
    final kisi = kisiCtrl.text.trim();
    kararCtrl.dispose();
    kisiCtrl.dispose();
    if (ok != true || karar.isEmpty || kisi.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'kararYetkiBagla',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'kararNo': karar,
              'kisiAdi': kisi,
              'rolTipi': rol,
              'baslangicTarihi': DateTime.now()
                  .toIso8601String()
                  .split('T')
                  .first,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Karar ve görev yetkisi bağlandı.')),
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

  Future<void> _openTalepDetayGuncelle(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final talepCtrl = TextEditingController();
    final atananCtrl = TextEditingController();
    final maliyetCtrl = TextEditingController();
    var gizli = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Talep Ata / Maliyet / Gizli Uyarı'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: talepCtrl,
                  decoration: const InputDecoration(labelText: 'Talep ID'),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: atananCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Atanan Personel / Tedarikçi',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: maliyetCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Maliyet (₺)'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Şikayetçi kimliğini gizle'),
                  value: gizli,
                  onChanged: (v) => setDlg(() => gizli = v),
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
    final tId = talepCtrl.text.trim();
    final atanan = atananCtrl.text.trim();
    final kurus = parseTLToKurus(maliyetCtrl.text.trim()) ?? 0;
    talepCtrl.dispose();
    atananCtrl.dispose();
    maliyetCtrl.dispose();
    if (ok != true || tId.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'talepDetayGuncelle',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'talepId': tId,
              'atananAdi': atanan.isEmpty ? null : atanan,
              'maliyetKurus': kurus,
              'gizliUyariMi': gizli,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Talep detayı güncellendi.')),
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

  Future<void> _openAfetAcil(BuildContext context, WidgetRef ref) async {
    final baslikCtrl = TextEditingController();
    final aciklamaCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Afet / Acil Durum Kaydı'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: baslikCtrl,
              decoration: const InputDecoration(labelText: 'Olay Başlığı'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: aciklamaCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Açıklama / Talimat',
              ),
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
            child: const Text('Yayınla'),
          ),
        ],
      ),
    );
    final b = baslikCtrl.text.trim();
    final a = aciklamaCtrl.text.trim();
    baslikCtrl.dispose();
    aciklamaCtrl.dispose();
    if (ok != true || b.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'afetAcilDurumKaydi',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'baslik': b,
              'aciklama': a,
            },
          );
      ref.invalidate(duyurularProvider(yapiId));
      ref.invalidate(taleplerProvider(yapiId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Acil durum duyurusu ve tutanağı oluşturuldu.'),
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

  Future<void> _showDisDenetimPaketi(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'disDenetimPaketi',
            body: <String, dynamic>{'yapiId': yapiId, 'tur': 'smmm'},
          );
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Dış Denetim / SMMM Paketi'),
          content: Text(
            'Doğrulama Kodu: ${res['dogrulamaKodu']}\n'
            'Belge: ${res['belgeSayisi'] ?? 0} · Karar: ${res['kararSayisi'] ?? 0}\n'
            'Tahakkuk: ${res['tahakkukSayisi'] ?? 0} · İzin/SGK Notu: ${res['personelIzinSayisi'] ?? 0}',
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
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _showArizaTarihce(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'teknikArizaTarihcesi',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      final adet = ((res['items'] as List?) ?? const []).length;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Son teknik arıza/talep kaydı: $adet adet')),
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

  Future<void> _openPersonelGorev(BuildContext context, WidgetRef ref) async {
    String alan = 'kapici';
    final baslikCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Personel Görev Ekle'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: alan,
                decoration: const InputDecoration(labelText: 'Görev Alanı'),
                items: const [
                  DropdownMenuItem(value: 'kapici', child: Text('Kapıcı')),
                  DropdownMenuItem(value: 'teknik', child: Text('Teknik')),
                  DropdownMenuItem(value: 'temizlik', child: Text('Temizlik')),
                  DropdownMenuItem(value: 'guvenlik', child: Text('Güvenlik')),
                  DropdownMenuItem(value: 'danisma', child: Text('Danışma')),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => alan = v);
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: baslikCtrl,
                decoration: const InputDecoration(labelText: 'Görev Başlığı'),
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
              child: const Text('Ekle'),
            ),
          ],
        ),
      ),
    );
    final baslik = baslikCtrl.text.trim();
    baslikCtrl.dispose();
    if (ok != true || baslik.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'personelGorevKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'gorevAlani': alan,
              'baslik': baslik,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Personel görevi kaydedildi.')),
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

  Future<void> _openTedarikciIsEmri(BuildContext context, WidgetRef ref) async {
    final firmaCtrl = TextEditingController();
    final baslikCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tedarikçi İş Emri Aç'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: firmaCtrl,
              decoration: const InputDecoration(labelText: 'Tedarikçi Firma'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: baslikCtrl,
              decoration: const InputDecoration(labelText: 'İş Emri Başlığı'),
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
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
    final firma = firmaCtrl.text.trim();
    final baslik = baslikCtrl.text.trim();
    firmaCtrl.dispose();
    baslikCtrl.dispose();
    if (ok != true || firma.isEmpty || baslik.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'tedarikciIsEmriOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tedarikciAdi': firma,
              'baslik': baslik,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tedarikçi iş emri oluşturuldu.')),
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

  Future<void> _openHayatiBilgi(BuildContext context, WidgetRef ref) async {
    String tip = 'aracPlaka';
    final degerCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Hayati Bina Bilgisi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: tip,
                decoration: const InputDecoration(labelText: 'Bilgi Türü'),
                items: const [
                  DropdownMenuItem(
                    value: 'aracPlaka',
                    child: Text('Araç Plakası'),
                  ),
                  DropdownMenuItem(
                    value: 'evcilHayvan',
                    child: Text('Evcil Hayvan'),
                  ),
                  DropdownMenuItem(
                    value: 'acilYakin',
                    child: Text('Acil Yakın'),
                  ),
                  DropdownMenuItem(
                    value: 'saglikDestegi',
                    child: Text('Özel Sağlık Notu'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => tip = v);
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: degerCtrl,
                decoration: const InputDecoration(labelText: 'Değer'),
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
      ),
    );
    final deger = degerCtrl.text.trim();
    degerCtrl.dispose();
    if (ok != true || deger.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'hayatiBilgiKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'bilgiTipi': tip,
              'deger': deger,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Hayati bilgi kaydedildi.')),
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

  Future<void> _openTasinmaTalebi(BuildContext context, WidgetRef ref) async {
    final kisiCtrl = TextEditingController();
    final saatCtrl = TextEditingController(text: '09:00-17:00');
    final depCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Taşınma / Asansör Talebi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: kisiCtrl,
              decoration: const InputDecoration(labelText: 'Kişi Ad Soyad'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: saatCtrl,
              decoration: const InputDecoration(labelText: 'Saat Aralığı'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: depCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Depozito (₺)'),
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
    final kisi = kisiCtrl.text.trim();
    final saat = saatCtrl.text.trim();
    final dep = parseTLToKurus(depCtrl.text.trim()) ?? 0;
    kisiCtrl.dispose();
    saatCtrl.dispose();
    depCtrl.dispose();
    if (ok != true || kisi.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'tasinmaTalebiKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'kisiAdi': kisi,
              'tasinmaTarihi': DateTime.now()
                  .toIso8601String()
                  .split('T')
                  .first,
              'saatAraligi': saat,
              'depozitoKurus': dep,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Taşınma talebi kaydedildi.')),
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

  Future<void> _openOrtakAlanKural(BuildContext context, WidgetRef ref) async {
    final alanCtrl = TextEditingController(text: 'Havuz');
    final saatCtrl = TextEditingController(text: '09:00-22:00');
    var kapali = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Ortak Alan Kuralı / Bakım'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: alanCtrl,
                decoration: const InputDecoration(labelText: 'Alan Adı'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: saatCtrl,
                decoration: const InputDecoration(
                  labelText: 'Kullanım Saatleri',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Bakım nedeniyle kapalı'),
                value: kapali,
                onChanged: (v) => setDlg(() => kapali = v),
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
      ),
    );
    final alan = alanCtrl.text.trim();
    final saat = saatCtrl.text.trim();
    alanCtrl.dispose();
    saatCtrl.dispose();
    if (ok != true || alan.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'ortakAlanKuraliKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'alanAdi': alan,
              'kullanimSaatleri': saat,
              'bakimdaKapaliMi': kapali,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ortak alan kuralı güncellendi.')),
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

  Future<void> _openHedefliDuyuru(BuildContext context, WidgetRef ref) async {
    String hedef = 'tum';
    final baslikCtrl = TextEditingController();
    final icerikCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Hedefli Duyuru Yayınla'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: hedef,
                decoration: const InputDecoration(labelText: 'Hedef Kitle'),
                items: const [
                  DropdownMenuItem(value: 'tum', child: Text('Tüm Yapı')),
                  DropdownMenuItem(
                    value: 'malik',
                    child: Text('Yalnızca Malikler'),
                  ),
                  DropdownMenuItem(
                    value: 'kiraci',
                    child: Text('Yalnızca Kiracılar'),
                  ),
                  DropdownMenuItem(
                    value: 'borclu',
                    child: Text('Borçlu Daireler'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => hedef = v);
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: baslikCtrl,
                decoration: const InputDecoration(labelText: 'Başlık'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: icerikCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'İçerik'),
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
              child: const Text('Yayınla'),
            ),
          ],
        ),
      ),
    );
    final baslik = baslikCtrl.text.trim();
    final icerik = icerikCtrl.text.trim();
    baslikCtrl.dispose();
    icerikCtrl.dispose();
    if (ok != true || baslik.isEmpty || icerik.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'duyuruHedefliOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'baslik': baslik,
              'icerik': icerik,
              'hedefKitle': hedef,
            },
          );
      ref.invalidate(duyurularProvider(yapiId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Hedefli duyuru yayınlandı.')),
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

  Future<void> _openSssDialog(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc('sssListele', body: <String, dynamic>{'yapiId': yapiId});
      final items = ((res['items'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (!context.mounted) return;
      final soruCtrl = TextEditingController();
      final cevapCtrl = TextEditingController();
      final ekle = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('SSS Bilgi Kartları'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (items.isEmpty)
                  const Text('Henüz sabit SSS kartı eklenmemiş.')
                else
                  ...items.map(
                    (s) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '• ${s['soru']}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text('${s['cevap']}'),
                        ],
                      ),
                    ),
                  ),
                const Divider(),
                TextField(
                  controller: soruCtrl,
                  decoration: const InputDecoration(labelText: 'Yeni Soru'),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: cevapCtrl,
                  decoration: const InputDecoration(labelText: 'Cevap'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Kapat'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Kart Ekle'),
            ),
          ],
        ),
      );
      final soru = soruCtrl.text.trim();
      final cevap = cevapCtrl.text.trim();
      soruCtrl.dispose();
      cevapCtrl.dispose();
      if (ekle == true && soru.isNotEmpty && cevap.isNotEmpty) {
        await ref
            .read(apiClientProvider)
            .callRpc(
              'sssKaydet',
              body: <String, dynamic>{
                'yapiId': yapiId,
                'soru': soru,
                'cevap': cevap,
              },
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

  Future<void> _talepBirlestir(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> altTalep,
  ) async {
    final tum = ref.read(taleplerProvider(yapiId)).value ?? const [];
    final diger = tum.where((t) => t['id'] != altTalep['id']).toList();
    if (diger.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bağlanabilecek başka talep yok.')),
      );
      return;
    }
    String ustId = (diger.first['id'] as String?) ?? '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Üst Talebe Bağla'),
          content: DropdownButtonFormField<String>(
            initialValue: ustId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Ana Talep'),
            items: diger
                .map(
                  (t) => DropdownMenuItem(
                    value: (t['id'] as String?) ?? '',
                    child: Text(
                      (t['baslik'] as String?) ?? '',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setDlg(() => ustId = v);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Bağla'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || ustId.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'talepBirlestir',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'ustTalepId': ustId,
              'altTalepId': altTalep['id'],
            },
          );
      ref.invalidate(taleplerProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _talepDurumGuncelle(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> talep,
  ) async {
    String seciliDurum = (talep['durum'] as String?) ?? 'inceleniyor';
    final yanitCtrl = TextEditingController(
      text: (talep['yanit_metni'] as String?) ?? '',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          title: const Text('Talep Durumunu Güncelle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: seciliDurum,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Yeni Durum'),
                  items: const [
                    DropdownMenuItem(value: 'acik', child: Text('Açık')),
                    DropdownMenuItem(
                      value: 'inceleniyor',
                      child: Text('İnceleniyor'),
                    ),
                    DropdownMenuItem(value: 'islemde', child: Text('İşlemde')),
                    DropdownMenuItem(value: 'cozuldu', child: Text('Çözüldü')),
                    DropdownMenuItem(
                      value: 'kapatildi',
                      child: Text('Kapatıldı'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setStateDlg(() => seciliDurum = v);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: yanitCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Yanıt / Not (Opsiyonel)',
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
              child: const Text('Güncelle'),
            ),
          ],
        ),
      ),
    );
    final yanit = yanitCtrl.text.trim();
    yanitCtrl.dispose();
    if (ok != true) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'talepDurumGuncelle',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'talepId': talep['id'],
              'durum': seciliDurum,
              if (yanit.isNotEmpty) 'yanitMetni': yanit,
            },
          );
      ref.invalidate(taleplerProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _yeniTalep(BuildContext context, WidgetRef ref) async {
    final baslikCtrl = TextEditingController();
    final aciklamaCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Talep'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: baslikCtrl,
                decoration: const InputDecoration(labelText: 'Başlık'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: aciklamaCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Açıklama'),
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
    final baslik = baslikCtrl.text.trim();
    final aciklama = aciklamaCtrl.text.trim();
    baslikCtrl.dispose();
    aciklamaCtrl.dispose();
    if (ok != true || baslik.length < 3 || aciklama.length < 5) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'talepOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'baslik': baslik,
              'aciklama': aciklama,
            },
          );
      ref.invalidate(taleplerProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _yeniDuyuru(BuildContext context, WidgetRef ref) async {
    final baslikCtrl = TextEditingController();
    final icerikCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Duyuru'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: baslikCtrl,
                decoration: const InputDecoration(labelText: 'Başlık'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: icerikCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'İçerik'),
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
            child: const Text('Yayınla'),
          ),
        ],
      ),
    );
    final baslik = baslikCtrl.text.trim();
    final icerik = icerikCtrl.text.trim();
    baslikCtrl.dispose();
    icerikCtrl.dispose();
    if (ok != true || baslik.length < 3 || icerik.length < 5) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'duyuruOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'baslik': baslik,
              'icerik': icerik,
            },
          );
      ref.invalidate(duyurularProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _yeniKarar(BuildContext context, WidgetRef ref) async {
    final noCtrl = TextEditingController();
    final baslikCtrl = TextEditingController();
    final ozetCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Karar'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: noCtrl,
                decoration: const InputDecoration(
                  labelText: 'Karar No',
                  hintText: '2026/01',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: baslikCtrl,
                decoration: const InputDecoration(labelText: 'Başlık'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: ozetCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Özet'),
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
    final kararNo = noCtrl.text.trim();
    final baslik = baslikCtrl.text.trim();
    final ozet = ozetCtrl.text.trim();
    noCtrl.dispose();
    baslikCtrl.dispose();
    ozetCtrl.dispose();
    if (ok != true || kararNo.isEmpty || baslik.isEmpty || ozet.isEmpty) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'kararOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tur': 'yonetimKurulu',
              'kararNo': kararNo,
              'baslik': baslik,
              'ozet': ozet,
            },
          );
      ref.invalidate(kararlarProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _yeniBelge(BuildContext context, WidgetRef ref) async {
    final baslikCtrl = TextEditingController();
    final yolCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni Belge Kaydı'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: baslikCtrl,
                decoration: const InputDecoration(labelText: 'Belge Başlığı'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: yolCtrl,
                decoration: const InputDecoration(
                  labelText: 'Dosya Referansı / Bağlantı',
                  hintText: 'belgeler/yonetim-plani.pdf',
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
    final baslik = baslikCtrl.text.trim();
    final yol = yolCtrl.text.trim();
    baslikCtrl.dispose();
    yolCtrl.dispose();
    if (ok != true || baslik.isEmpty || yol.isEmpty) return;

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'belgeOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tur': 'diger',
              'baslik': baslik,
              'dosyaPath': yol,
            },
          );
      ref.invalidate(belgelerProvider(yapiId));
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
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return DefaultTabController(
      length: 5,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Operasyon & Denetim'),
          actions: [
            IconButton(
              tooltip: 'Yönetim Merkezi (CRUD)',
              icon: const Icon(Icons.dashboard_customize_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CrudYonetimPage(yapiId: yapiId),
                ),
              ),
            ),
            IconButton(
              tooltip: 'SSS Bilgi Kartları',
              icon: const Icon(Icons.help_outline),
              onPressed: () => _openSssDialog(context, ref),
            ),
            PopupMenuButton<String>(
              tooltip: 'Operasyon Araçları',
              onSelected: (v) async {
                if (v == 'hayati') _openHayatiBilgi(context, ref);
                if (v == 'tasinma') _openTasinmaTalebi(context, ref);
                if (v == 'alan_kural') _openOrtakAlanKural(context, ref);
                if (v == 'hedefli_duyuru') _openHedefliDuyuru(context, ref);
                if (v == 'personel_gorev') _openPersonelGorev(context, ref);
                if (v == 'tedarikci_is') _openTedarikciIsEmri(context, ref);
                if (v == 'afet_acil') _openAfetAcil(context, ref);
                if (v == 'dis_denetim') _showDisDenetimPaketi(context, ref);
                if (v == 'ariza_tarihce') _showArizaTarihce(context, ref);
                if (v == 'karar_yetki') _openKararYetkiBagla(context, ref);
                if (v == 'talep_detay') _openTalepDetayGuncelle(context, ref);
                if (v == 'belge_klasor') {
                  try {
                    final res = await ref
                        .read(apiClientProvider)
                        .callRpc(
                          'belgeKategoriOzeti',
                          body: <String, dynamic>{'yapiId': yapiId},
                        );
                    final klasorler =
                        (res['standartKlasorler'] as List?) ?? const [];
                    if (!context.mounted) return;
                    showDialog<void>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Resmi Belge Klasörleri'),
                        content: SingleChildScrollView(
                          child: Text(
                            'Toplam Arşiv Belgesi: ${res['toplamBelge'] ?? 0}\n\n'
                            '${klasorler.map((k) => '• $k').join('\n')}',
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
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(e.userMessage)));
                    }
                  }
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'belge_klasor',
                  child: Text('Resmi Belge Klasörleri'),
                ),
                PopupMenuItem(
                  value: 'karar_yetki',
                  child: Text('Karara Yönetici/Denetçi Bağla'),
                ),
                PopupMenuItem(
                  value: 'talep_detay',
                  child: Text('Talep Ata / Maliyet / Gizli Uyarı'),
                ),
                PopupMenuItem(
                  value: 'afet_acil',
                  child: Text('Afet / Acil Durum Kaydı'),
                ),
                PopupMenuItem(
                  value: 'dis_denetim',
                  child: Text('Dış Denetim / SMMM Paketi'),
                ),
                PopupMenuItem(
                  value: 'ariza_tarihce',
                  child: Text('Teknik Arıza Tarihçesi'),
                ),
                PopupMenuItem(
                  value: 'personel_gorev',
                  child: Text('Personel Görev Ekle'),
                ),
                PopupMenuItem(
                  value: 'tedarikci_is',
                  child: Text('Tedarikçi İş Emri Aç'),
                ),
                PopupMenuItem(
                  value: 'hedefli_duyuru',
                  child: Text('Hedefli Duyuru Yayınla'),
                ),
                PopupMenuItem(
                  value: 'tasinma',
                  child: Text('Taşınma / Asansör Talebi'),
                ),
                PopupMenuItem(
                  value: 'alan_kural',
                  child: Text('Ortak Alan Kuralı / Bakım'),
                ),
                PopupMenuItem(
                  value: 'hayati',
                  child: Text('Hayati Bina Bilgisi'),
                ),
              ],
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Talepler'),
              Tab(text: 'Duyurular'),
              Tab(text: 'Kararlar'),
              Tab(text: 'Belgeler'),
              Tab(text: 'Denetim İzi'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              _SimpleListTab(
                asyncItems: ref.watch(taleplerProvider(yapiId)),
                emptyTitle: 'Henüz talep yok.',
                emptyAction: 'Talep Ekle',
                onEmptyAction: () => _yeniTalep(context, ref),
                onRetry: () => ref.invalidate(taleplerProvider(yapiId)),
                padding: pad,
                itemBuilder: (item) => TalepKarti(
                  baslik: (item['baslik'] as String?) ?? '',
                  kategori: (item['kategori'] as String?) ?? 'ariza',
                  oncelik: (item['oncelik'] as String?) ?? 'normal',
                  durum: (item['durum'] as String?) ?? 'acik',
                  fotoSayisi: (item['foto_paths'] is List)
                      ? (item['foto_paths'] as List).length
                      : 0,
                  aksiyon: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (((item['aciklama'] as String?) ?? '').isNotEmpty)
                        Text(
                          (item['aciklama'] as String?) ?? '',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                      const SizedBox(height: AppSpacing.xs),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Wrap(
                          spacing: AppSpacing.xs,
                          children: [
                            TextButton.icon(
                              onPressed: () =>
                                  _talepBirlestir(context, ref, item),
                              icon: const Icon(Icons.link_outlined, size: 16),
                              label: const Text('Birleştir'),
                            ),
                            TextButton.icon(
                              onPressed: () =>
                                  _talepDurumGuncelle(context, ref, item),
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: const Text('Durum Güncelle'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _SimpleListTab(
                asyncItems: ref.watch(duyurularProvider(yapiId)),
                emptyTitle: 'Henüz duyuru yok.',
                emptyAction: 'Duyuru Yayınla',
                onEmptyAction: () => _yeniDuyuru(context, ref),
                onRetry: () => ref.invalidate(duyurularProvider(yapiId)),
                padding: pad,
                itemBuilder: (item) => Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (item['baslik'] as String?) ?? '',
                          style: AppTypography.body(
                            c.brandText,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          (item['icerik'] as String?) ?? '',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _SimpleListTab(
                asyncItems: ref.watch(kararlarProvider(yapiId)),
                emptyTitle: 'Henüz karar kaydı yok.',
                emptyAction: 'Karar Ekle',
                onEmptyAction: () => _yeniKarar(context, ref),
                onRetry: () => ref.invalidate(kararlarProvider(yapiId)),
                padding: pad,
                itemBuilder: (item) => Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xxs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            AppStatusChip(
                              label: (item['karar_no'] as String?) ?? '',
                              tone: AppStatusTone.neutral,
                            ),
                            Text(
                              (item['baslik'] as String?) ?? '',
                              style: AppTypography.body(
                                c.brandText,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          (item['ozet'] as String?) ?? '',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _SimpleListTab(
                asyncItems: ref.watch(belgelerProvider(yapiId)),
                emptyTitle: 'Henüz belge kaydı yok.',
                emptyAction: 'Belge Ekle',
                onEmptyAction: () => _yeniBelge(context, ref),
                onRetry: () => ref.invalidate(belgelerProvider(yapiId)),
                padding: pad,
                itemBuilder: (item) => Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Wrap(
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
                              (item['baslik'] as String?) ?? 'Belge',
                              style: AppTypography.body(
                                c.brandText,
                                weight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              (item['dosya_path'] as String?) ?? '',
                              style: AppTypography.meta(c.secondaryText),
                            ),
                          ],
                        ),
                        AppStatusChip(
                          label: (item['tur'] as String?) ?? 'diger',
                          tone: AppStatusTone.neutral,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _SimpleListTab(
                asyncItems: ref.watch(denetimKayitlariProvider(yapiId)),
                emptyTitle: 'Denetim kaydı bulunamadı.',
                onRetry: () => ref.invalidate(denetimKayitlariProvider(yapiId)),
                padding: pad,
                itemBuilder: (item) {
                  final dt = DateTime.tryParse(
                    (item['olusturulma_tarihi'] as String?) ?? '',
                  );
                  return Card(
                    child: Padding(
                      padding: AppSpacing.cardPadding,
                      child: Wrap(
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
                                '${item['koleksiyon']} · ${item['islem_tipi']}',
                                style: AppTypography.body(
                                  c.brandText,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              if (dt != null)
                                Text(
                                  formatTarihSaatTR(dt),
                                  style: AppTypography.meta(c.secondaryText),
                                ),
                            ],
                          ),
                          const AppStatusChip(
                            label: 'Maskeli',
                            tone: AppStatusTone.neutral,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            final idx = DefaultTabController.maybeOf(context)?.index ?? 0;
            if (idx == 1) {
              _yeniDuyuru(context, ref);
            } else if (idx == 2) {
              _yeniKarar(context, ref);
            } else if (idx == 3) {
              _yeniBelge(context, ref);
            } else {
              _yeniTalep(context, ref);
            }
          },
          icon: const Icon(Icons.add),
          label: const Text('Yeni Kayıt'),
        ),
      ),
    );
  }
}

class _SimpleListTab extends StatelessWidget {
  const _SimpleListTab({
    required this.asyncItems,
    required this.emptyTitle,
    required this.onRetry,
    required this.padding,
    required this.itemBuilder,
    this.emptyAction,
    this.onEmptyAction,
  });

  final AsyncValue<List<Map<String, dynamic>>> asyncItems;
  final String emptyTitle;
  final VoidCallback onRetry;
  final double padding;
  final Widget Function(Map<String, dynamic>) itemBuilder;
  final String? emptyAction;
  final VoidCallback? onEmptyAction;

  @override
  Widget build(BuildContext context) {
    return asyncItems.when(
      loading: () => const AppLoadingSkeleton(itemCount: 3),
      error: (err, _) => AppErrorState(error: err, onRetry: onRetry),
      data: (list) {
        if (list.isEmpty) {
          return AppEmptyState(
            title: emptyTitle,
            description: 'Kayıtlar burada kronolojik olarak listelenir.',
            icon: Icons.inbox_outlined,
            actionLabel: emptyAction,
            onAction: onEmptyAction,
          );
        }
        return ListView.separated(
          padding: EdgeInsets.all(padding),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (_, i) => itemBuilder(list[i]),
        );
      },
    );
  }
}
