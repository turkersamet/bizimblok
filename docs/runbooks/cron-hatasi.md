# Runbook — Cron Hatası (`cron-hatasi.md`)

- **SLA:** Kritik — `15 dk` (birincil + yedek on-call).
- **Tetikleyici:** `cron_calisma_log.durum IN ('basarisiz', 'kismiBasarili')` veya `pg_cron` görev zaman aşımı.

## 1. Hızlı Teşhis
```sql
SELECT gorev_adi, yapi_id, durum, islenen_adet, hata_ozeti, baslangic_zamani, bitis_zamani
FROM cron_calisma_log
WHERE durum IN ('basarisiz', 'kismiBasarili')
ORDER BY baslangic_zamani DESC
LIMIT 50;
```

## 2. Müdahale Adımları
1. `pg_advisory_lock` takılı kalmışsa `pg_stat_activity` üzerinden kilidi tutan sorguyu doğrula.
2. Edge Function loglarında `requestId`, `yapiId`, `hataKodu` değerlerini incele (PII maskeli olmalı).
3. `kismiBasarili` ise yalnızca başarısız `yapi_id` listesi için `/sistem/cron-log` ekranından veya Edge Function'dan yeniden tetikle.
4. `periyodikTahakkukUretCron` hatasında çift üretim endişesi yoktur (`uq_tahakkuk_periyodik` ve `periyodik_uretim_log` korur).

## 3. Geri Dönüş / Eskalasyon
- `lock_timeout` veya `statement_timeout` artışı varsa geçici olarak `periyodikUretimAktif = false` kill-switch'ini aç.
- `geceFaizHesaplaCron` başarısızsa aynı gün `finansalMutabakatKontrolCron` sonucunu elle doğrula.
