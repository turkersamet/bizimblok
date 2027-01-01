import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Bağlantı zayıfken (bodrum, otopark, kazan dairesi) sıraya alınan mutasyon öğesi.
class OfflineKuyrukKaydi {
  const OfflineKuyrukKaydi({
    required this.idempotencyKey,
    required this.rpcAdi,
    required this.body,
    required this.olusturulmaIso,
  });

  final String idempotencyKey;
  final String rpcAdi;
  final Map<String, dynamic> body;
  final String olusturulmaIso;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'idempotencyKey': idempotencyKey,
    'rpcAdi': rpcAdi,
    'body': body,
    'olusturulmaIso': olusturulmaIso,
  };

  factory OfflineKuyrukKaydi.fromJson(Map<String, dynamic> j) =>
      OfflineKuyrukKaydi(
        idempotencyKey: (j['idempotencyKey'] as String?) ?? '',
        rpcAdi: (j['rpcAdi'] as String?) ?? '',
        body: (j['body'] as Map?)?.cast<String, dynamic>() ?? const {},
        olusturulmaIso: (j['olusturulmaIso'] as String?) ?? '',
      );
}

/// Çift kayıt üretmeden (idempotencyKey) offline mutasyonları sıraya alıp
/// bağlantı geldiğinde işleyen hafif servis.
class OfflineQueueService {
  final List<OfflineKuyrukKaydi> _items = <OfflineKuyrukKaydi>[];

  List<OfflineKuyrukKaydi> get items => List.unmodifiable(_items);

  bool enqueue(OfflineKuyrukKaydi kayit) {
    if (_items.any((e) => e.idempotencyKey == kayit.idempotencyKey)) {
      return false; // mükerrer ekleme engellendi
    }
    _items.add(kayit);
    return true;
  }

  /// Bağlantı sağlandığında tüm öğeleri sırayla gönderir; başarılı olanlar silinir.
  Future<int> flush(
    Future<void> Function(OfflineKuyrukKaydi kayit) sender,
  ) async {
    var sent = 0;
    final remaining = <OfflineKuyrukKaydi>[];
    for (final item in _items) {
      try {
        await sender(item);
        sent++;
      } catch (e) {
        debugPrint('OfflineQueueService gönderim hatası (${item.rpcAdi}): $e');
        remaining.add(item);
      }
    }
    _items
      ..clear()
      ..addAll(remaining);
    return sent;
  }

  String serialize() => jsonEncode(_items.map((e) => e.toJson()).toList());

  void restore(String jsonStr) {
    final decoded = jsonDecode(jsonStr);
    if (decoded is! List) return;
    _items.clear();
    for (final raw in decoded.whereType<Map<String, dynamic>>()) {
      enqueue(OfflineKuyrukKaydi.fromJson(raw));
    }
  }
}
