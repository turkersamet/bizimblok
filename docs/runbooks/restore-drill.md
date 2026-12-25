# Runbook — Restore Drill (`restore-drill.md`)

- **SLA:** Planlı çeyreklik tatbikat / DR hedefi: **RPO ≤ 15 dk**, **RTO ≤ 2 sa**.
- **Kapsam:** Supabase PostgreSQL PITR + KMS şifreli `pg_dump` ve Firebase Storage yedeklerinin ayrı staging/izole ortama geri yüklenmesi.

## 1. Hazırlık
1. Prod verisi **dev/staging'e kopyalanmaz**; ayrı izole DR projesi kullan.
2. KMS anahtar erişimini en az yetki ile geçici olarak aç.

## 2. Geri Yükleme Adımları
1. Hedef zaman noktasını (PITR) seç ve DB'yi izole ortama döndür.
2. `pg_dump` şifreli yedeğinden örnek doğrulama restore'u al.
3. Firebase Storage yedeklerini eşleşen object path yapısıyla doğrula (`15 dk` signed URL testi).
4. Finansal bütünlük sorgusunu (`mutabakat_uyarilari` = 0) ve kritik `pgTAP` kontrollerini çalıştır.

## 3. Kapanış & Kanıt
- Gerçekleşen `RPO`, `RTO` sürelerini ve doğrulama çıktısını Release Gate tablosuna kaydet.
- Geçici DR ortamını silmeden önce PII temizliğini ve KMS erişim iptalini doğrula.
