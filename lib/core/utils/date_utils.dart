/// Türkiye saati (`Europe/Istanbul`, sabit UTC+3, DST yok) yardımcıları.
/// Tüm gün sınırları ve gecikme hesapları bu sabit saat dilimine göre yapılır.
const Duration istanbulUtcOffset = Duration(hours: 3);

/// Şu anki zamanı `Europe/Istanbul` duvar saati olarak UTC alanlarında döner.
/// (`nowUtc` testlerde enjekte edilebilir.)
DateTime istanbulSimdi({DateTime? nowUtc}) {
  final utc = (nowUtc ?? DateTime.now()).toUtc();
  final shifted = utc.add(istanbulUtcOffset);
  return DateTime.utc(
    shifted.year,
    shifted.month,
    shifted.day,
    shifted.hour,
    shifted.minute,
    shifted.second,
    shifted.millisecond,
    shifted.microsecond,
  );
}

/// Verilen anı `Europe/Istanbul` takvim gününe (`00:00:00`) yuvarlar.
DateTime istanbulGunu(DateTime dateTime) {
  final shifted = dateTime.isUtc ? dateTime.add(istanbulUtcOffset) : dateTime;
  return DateTime.utc(shifted.year, shifted.month, shifted.day);
}

/// Bugünün `Europe/Istanbul` takvim günü (`00:00:00`).
DateTime istanbulBugun({DateTime? nowUtc}) {
  final now = istanbulSimdi(nowUtc: nowUtc);
  return DateTime.utc(now.year, now.month, now.day);
}

/// İki tarih arasındaki `Europe/Istanbul` takvim günü farkını (`a - b`) döner.
/// Örnek: `sonOdeme` yarın, `bugun` bugün ise `+1`; dün ise `-1`.
/// Saat bileşenleri göz ardı edilir; takvim günü farkı hesaplanır.
int gunFarkiIstanbul(DateTime a, DateTime b) {
  final gunA =
      a.isUtc &&
          a.hour == 0 &&
          a.minute == 0 &&
          a.second == 0 &&
          a.millisecond == 0
      ? DateTime.utc(a.year, a.month, a.day)
      : istanbulGunu(a);
  final gunB =
      b.isUtc &&
          b.hour == 0 &&
          b.minute == 0 &&
          b.second == 0 &&
          b.millisecond == 0
      ? DateTime.utc(b.year, b.month, b.day)
      : istanbulGunu(b);
  return gunA.difference(gunB).inDays;
}

/// Vade tarihine göre gecikme gününü döner (vade gelmemişse `0`).
int gecikmeGunuHesapla(DateTime sonOdeme, {DateTime? nowUtc}) {
  final fark = gunFarkiIstanbul(istanbulBugun(nowUtc: nowUtc), sonOdeme);
  return fark > 0 ? fark : 0;
}

/// Dönem anahtarı (`YYYY-AA`, ör. `2026-12`).
String donemAnahtari(DateTime dateTime) {
  final g = istanbulGunu(dateTime);
  final yil = g.year.toString().padLeft(4, '0');
  final ay = g.month.toString().padLeft(2, '0');
  return '$yil-$ay';
}
