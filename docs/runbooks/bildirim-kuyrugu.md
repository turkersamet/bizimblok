# Runbook — Bildirim Kuyruğu & DLQ (`bildirim-kuyrugu.md`)

- **SLA:** Yüksek — `1 sa` (SMS/e-posta ani `basarisiz` artışında kritik `15 dk`).
- **Tetikleyici:** `bildirim_kuyrugu` üzerinde `durum = 'basarisiz'` veya `deneme_sayisi >= 8` (DLQ) artışı.

## 1. Hızlı Teşhis
```sql
SELECT kanal, durum, COUNT(*), MAX(planlanan_zaman)
FROM bildirim_kuyrugu
WHERE planlanan_zaman >= NOW() - INTERVAL '24 hours'
GROUP BY kanal, durum;
```

## 2. Müdahale Adımları
1. Sağlayıcı kesintisi varsa `smsGonderimAktif` veya `epostaGonderimAktif` kill-switch'ini geçici kapat (`push` FCM etkilenmez).
2. `5` ardışık hata → `5 dk` circuit breaker soğumasını doğrula.
3. SMS kontör bakiyesi iadesini (`sms_kontor_hareketleri`, `tip = 'iade'`) kontrol et.
4. Kalıcı olmayan hatalar için `/sistem/dlq` veya `bildirimYenidenDene` RPC'siyle kontrollü yeniden dene.

## 3. Geri Dönüş / Eskalasyon
- `hardBounce`/`complaint` kaynaklı hatalarda yeniden deneme yapma; ilgili `iletisimler` kaydının pasiflendiğini doğrula.
