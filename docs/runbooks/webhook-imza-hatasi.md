# Runbook — Webhook İmza / Tutar Hatası (`webhook-imza-hatasi.md`)

- **SLA:** Kritik — `15 dk`.
- **Tetikleyici:** `POST /v1/webhooks/sanal-pos/{saglayici}` üzerinde `≥ 3` imza, timestamp veya `5xx` hatası ya da `422 TUTAR_UYUSMAZLIGI`.

## 1. Hızlı Teşhis
1. Structured JSON loglarda `requestId`, `saglayici`, `hataKodu`, `timestamp` alanlarını kontrol et.
2. Sistem saati kayması (`±300 sn` replay penceresi) veya secret rotasyonu olup olmadığını doğrula.

## 2. Müdahale Adımları
1. `HMAC-SHA256` imza anahtarı rotasyona girdiyse Supabase Vault / Secret Manager'da `SANAL_POS_ADAPTER_CONFIG` değerini güncelle ve Edge Function'ı redeploy et.
2. `TUTAR_UYUSMAZLIGI` durumunda `beklenenCekimKurus = tutarKurus + (komisyonYapidanKesilsinMi ? 0 : komisyonKurus) + vadeFarkiKurus` farkını sağlayıcı paneliyle karşılaştır.
3. Takılı `odeme_niyetleri` kayıtları `odemeNiyetiDurumKontrolCron` (`durumSorgula`) ile netleştirilir.

## 3. Geri Dönüş / Eskalasyon
- Şüpheli/sahte webhook saldırısında `sanalPosAktif = false` kill-switch'ini aç ve sağlayıcı IP allowlist'ini sıkılaştır.
