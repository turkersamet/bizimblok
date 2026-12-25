# Runbook — Supabase Kesintisi (`supabase-kesintisi.md`)

- **SLA:** Kritik — `15 dk`.
- **Tetikleyici:** API `5xx > %2` (5 dk), DB bağlantı havuzu `> %80` veya Supavisor/PostgreSQL erişim kaybı.

## 1. Hızlı Teşhis
1. Supabase Status Page ve proje dashboard sağlığını kontrol et.
2. Supavisor `transaction` pooling doluluk ve `pg_stat_activity` bekleyen kilitleri incele.

## 2. Müdahale Adımları
1. İstemci yazma hatalarını önlemek için `bakimModu = true` aç (istemci *"Finans servisi geçici olarak bakımda."* mesajını gösterir).
2. `lock_timeout = '5s'` / `statement_timeout = '30s'` aşan sorguları `pg_stat_statements` ile tespit edip gerekirse sonlandır.
3. Edge Function dağıtım hatası varsa önceki kararlı sürüme redeploy yap; şema hatasında `forward-fix` uygula.

## 3. Geri Dönüş / Eskalasyon
- Hizmet döndüğünde 5 dakikalık smoke test (`giriş → yapı listesi → bakiye → test tahakkuk/ters kayıt → PDF → FCM`) tamamlanmadan `bakimModu` kapatılmaz.
