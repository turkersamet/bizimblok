# Runbook — Mutabakat Sapması (`mutabakat-sapmasi.md`)

- **SLA:** Kritik — `15 dk`.
- **Tetikleyici:** `mutabakat_uyarilari` tablosunda yeni `durum = 'acik'` kayıt (`fark_kurus <> 0`).

## 1. Hızlı Teşhis
```sql
SELECT id, yapi_id, tip, ilgili_tablo, ilgili_kayit_id, beklenen_deger_kurus, bulunan_deger_kurus, fark_kurus, olusturulma_tarihi
FROM mutabakat_uyarilari
WHERE durum IN ('acik', 'inceleniyor')
ORDER BY olusturulma_tarihi ASC;
```

## 2. Müdahale Adımları
1. **Asla otomatik/manuel SQL `UPDATE` ile `tahakkuklar`/`tahsilatlar` düzeltme.**
2. `tip` alanına göre ilgili 5 değişmezden hangisinin bozulduğunu tespit et (`tahakkukBakiye`, `tahsilatDagilim`, `cuzdanBakiye`, `avansBakiye`, `butceOzet`).
3. İlgili `idempotency_key` ve `denetim_kayitlari` izini incele (`REPLAY_LIMIT_ASILDI` kaynaklıysa `tahsilatManuelMutabakatOnayla` kullan).
4. Kök neden düzeltildikten sonra `mutabakatCozulduIsaretle` RPC'si ile kapat ve açıklama ekle.

## 3. Geri Dönüş / Eskalasyon
- Aktif sürüm sonrası `mutabakat_uyarilari` sapması `> 0` ise release rollback tetikleyicisi çalışır; `bakimModu` açılıp finansal yazma durdurulur.
