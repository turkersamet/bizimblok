import type { RpcContext } from "./types.ts";
import { jsonError, jsonOk, mapRpcError } from "../../_shared/envelope.ts";
import {
  createV4SignedReadUrl,
  getFirebaseStorageBucket,
  isValidDekontPath,
  loadFirebaseServiceAccount,
  verifyObjectMagicBytes,
} from "../../_shared/firebase_storage.ts";

export async function handle_kurulum_yapi(ctx: RpcContext): Promise<Response | null> {
  const { rpcAdi, body, adminClient, actorUid, kisiId, origin } = ctx;
  switch (rpcAdi) {
    case "hizliKurulumTamamla": {
      const { data, error } = await adminClient.rpc("app_hizli_kurulum_tamamla", {
        p_idempotency_key: String(body.idempotencyKey ?? ""),
        p_actor_uid: actorUid,
        p_yapi_adi: String(body.yapiAdi ?? ""),
        p_daire_sayisi: Number(body.daireSayisi ?? 0),
        p_aidat_kurus: Number(body.aidatKurus ?? 0),
        p_iban: body.iban ? String(body.iban) : null,
        p_kisi_id: kisiId,
        p_yapi_turu: body.yapiTuru ? String(body.yapiTuru) : "apartman",
        p_blok_sayisi: body.blokSayisi != null ? Number(body.blokSayisi) : 1,
        p_tum_bloklari_yonet: body.tumBloklariYonet !== false,
        p_ozellikler: body.ozellikler ?? {},
        p_harici_blok_indeksleri: Array.isArray(body.hariciBlokIndeksleri)
          ? body.hariciBlokIndeksleri.map((n) => Number(n)).filter((n) => Number.isInteger(n) && n >= 1)
          : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "proaktifRehberGetir": {
      const { data, error } = await adminClient.rpc("app_proaktif_rehber_getir", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "proaktifRehberIsaretle": {
      const { data, error } = await adminClient.rpc("app_proaktif_rehber_isaretle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_madde_kodu: String(body.maddeKodu ?? ""),
        p_durum: String(body.durum ?? "aktif"),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "hariciBlokCariOzet": {
      const { data, error } = await adminClient.rpc("app_harici_blok_cari_ozet", {
        p_actor_uid: actorUid,
        p_blok_id: String(body.blokId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "hariciBlokItirazEt": {
      const { data, error } = await adminClient.rpc("app_harici_blok_itiraz_et", {
        p_actor_uid: actorUid,
        p_blok_id: String(body.blokId ?? ""),
        p_tahakkuk_id: String(body.tahakkukId ?? ""),
        p_gerekce: String(body.gerekce ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "hariciBlokSiteyeTalepIlet": {
      const { data, error } = await adminClient.rpc("app_harici_blok_siteye_talep_ilet", {
        p_actor_uid: actorUid,
        p_blok_id: String(body.blokId ?? ""),
        p_baslik: String(body.baslik ?? ""),
        p_aciklama: String(body.aciklama ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "hariciBlokTemsilciBildir": {
      const { data, error } = await adminClient.rpc("app_harici_blok_temsilci_bildir", {
        p_actor_uid: actorUid,
        p_blok_id: String(body.blokId ?? ""),
        p_temsilci_adi: String(body.temsilciAdi ?? ""),
        p_karar_no: body.kararNo ? String(body.kararNo) : null,
        p_not: body.not ? String(body.not) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "hariciBlokOyKullan": {
      const { data, error } = await adminClient.rpc("app_harici_blok_oy_kullan", {
        p_actor_uid: actorUid,
        p_blok_id: String(body.blokId ?? ""),
        p_gundem_maddesi: String(body.gundemMaddesi ?? ""),
        p_oy: String(body.oy ?? "kabul"),
        p_arsa_payi_agirligi: Number(body.arsaPayiAgirligi ?? 1),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "hariciBlokDelilPaketi": {
      const { data, error } = await adminClient.rpc("app_harici_blok_delil_paketi", {
        p_actor_uid: actorUid,
        p_blok_id: String(body.blokId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "hariciBlokStatuGecis": {
      const { data, error } = await adminClient.rpc("app_harici_blok_statu_gecis", {
        p_actor_uid: actorUid,
        p_blok_id: String(body.blokId ?? ""),
        p_yeni_statu: String(body.yeniStatu ?? "siteYonetimli"),
        p_gecis_tarihi: String(body.gecisTarihi ?? ""),
        p_karar_no: body.kararNo ? String(body.kararNo) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "hariciBlokTesisKuraliKaydet": {
      const { data, error } = await adminClient.rpc("app_harici_blok_tesis_kurali_kaydet", {
        p_actor_uid: actorUid,
        p_blok_id: String(body.blokId ?? ""),
        p_kural_metni: String(body.kuralMetni ?? ""),
        p_aylik_katki_kurus: Number(body.aylikKatkiKurus ?? 0),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "yapiOlustur": {
      const { data, error } = await adminClient.rpc("app_yapi_olustur", {
        p_actor_uid: actorUid,
        p_ad: String(body.ad ?? ""),
        p_tip: String(body.tip ?? "ana"),
        p_tur: String(body.tur ?? "apartman"),
        p_arsa_alani: Number(body.arsaAlani ?? 1000),
        p_ust_yapi_id: body.ustYapiId ? String(body.ustYapiId) : null,
        p_vergi_numarasi: body.vergiNumarasi ? String(body.vergiNumarasi) : null,
        p_vergi_dairesi: body.vergiDairesi ? String(body.vergiDairesi) : null,
        p_kisi_id: kisiId,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "bolumOlustur": {
      const { data, error } = await adminClient.rpc("app_bolum_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_bolum_numarasi: Number(body.bolumNumarasi ?? 0),
        p_arsa_payi: Number(body.arsaPayi ?? 100),
        p_tip: String(body.tip ?? "daire"),
        p_kapi_numarasi: body.kapiNumarasi ? String(body.kapiNumarasi) : null,
        p_kat: body.kat != null ? Number(body.kat) : null,
        p_alan_net: body.alanNet != null ? Number(body.alanNet) : null,
        p_aidat_bedeli_kurus: Number(body.aidatBedeliKurus ?? 0),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "bolumDetayGetir": {
      const { data, error } = await adminClient.rpc("app_bolum_detay_getir", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_bolum_id: String(body.bolumId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "bolumGuncelle": {
      const { data, error } = await adminClient.rpc("app_bolum_guncelle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_bolum_id: String(body.bolumId ?? ""),
        p_tip: body.tip ? String(body.tip) : null,
        p_kapi_numarasi: body.kapiNumarasi ? String(body.kapiNumarasi) : null,
        p_tasinmaz_no: body.tasinmazNo ? String(body.tasinmazNo) : null,
        p_kat: body.kat != null ? Number(body.kat) : null,
        p_alan_net: body.alanNet != null ? Number(body.alanNet) : null,
        p_alan_brut: body.alanBrut != null ? Number(body.alanBrut) : null,
        p_oda_sayisi: body.odaSayisi ? String(body.odaSayisi) : null,
        p_arsa_payi: body.arsaPayi != null ? Number(body.arsaPayi) : null,
        p_arsa_payda: body.arsaPayda != null ? Number(body.arsaPayda) : null,
        p_doluluk_durumu: body.dolulukDurumu ? String(body.dolulukDurumu) : null,
        p_aidat_bedeli_kurus: body.aidatBedeliKurus != null ? Number(body.aidatBedeliKurus) : null,
        p_plaka_bilgileri: Array.isArray(body.plakaBilgileri) ? body.plakaBilgileri : null,
        p_eklentiler: body.eklentiler ?? null,
        p_muafiyetler: Array.isArray(body.muafiyetler) ? body.muafiyetler : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "rolBitir": {
      const { data, error } = await adminClient.rpc("app_rol_bitir", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_kisi_id: String(body.kisiId ?? ""),
        p_bolum_id: String(body.bolumId ?? ""),
        p_rol_tipi: String(body.rolTipi ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "kisiOlustur": {
      const { data, error } = await adminClient.rpc("app_kisi_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tipi: String(body.tipi ?? "gercek"),
        p_adi: String(body.adi ?? ""),
        p_birincil_iletisim: body.birincilIletisim ? String(body.birincilIletisim) : null,
        p_tckn: body.tckn ? String(body.tckn) : null,
        p_resmi_adi: body.resmiAdi ? String(body.resmiAdi) : null,
        p_vergi_numarasi: body.vergiNumarasi ? String(body.vergiNumarasi) : null,
        p_vergi_dairesi: body.vergiDairesi ? String(body.vergiDairesi) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "kisiDetayGetir": {
      const { data, error } = await adminClient.rpc("app_kisi_detay_getir", {
        p_actor_uid: actorUid,
        p_kisi_id: String(body.kisiId ?? ""),
        p_yapi_id: body.yapiId ? String(body.yapiId) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "kisiGuncelle": {
      const { data, error } = await adminClient.rpc("app_kisi_guncelle", {
        p_actor_uid: actorUid,
        p_kisi_id: String(body.kisiId ?? ""),
        p_adi: String(body.adi ?? ""),
        p_birincil_iletisim: body.birincilIletisim ? String(body.birincilIletisim) : null,
        p_vergi_dairesi: body.vergiDairesi ? String(body.vergiDairesi) : null,
        p_vergi_numarasi: body.vergiNumarasi ? String(body.vergiNumarasi) : null,
        p_aktif_mi: typeof body.aktifMi === "boolean" ? body.aktifMi : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "kisiOzetGetir": {
      const yapiId = body.yapiId ? String(body.yapiId).trim() : "";
      if (yapiId) {
        const { data, error } = await adminClient.rpc("app_kisi_ozet_getir", {
          p_actor_uid: actorUid,
          p_yapi_id: yapiId,
        });
        return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
      }

      // yapiId yoksa: kullanıcının aktif yönetici olduğu TÜM yapı ve blokların kişilerini birleştir.
      const { data: yetkiler } = await adminClient
        .from("yapi_yetkileri")
        .select("yapi_id")
        .eq("auth_uid", actorUid)
        .eq("yonetici_aktif_mi", true);
      const yapiIdleri = (yetkiler ?? []).map((y: { yapi_id: string }) => y.yapi_id);
      if (yapiIdleri.length === 0) {
        return jsonOk({ items: [], nextCursor: null, hasMore: false }, origin);
      }

      const { data: kisiler, error } = await adminClient
        .from("kisiler")
        .select("id, tipi, adi, birincil_iletisim, yetkili_yapi_idleri")
        .overlaps("yetkili_yapi_idleri", yapiIdleri)
        .is("silinme_tarihi", null)
        .order("adi", { ascending: true });
      if (error) return mapRpcError(error.message, origin);

      const items = (kisiler ?? []).map((k: Record<string, unknown>) => ({
        id: String(k.id ?? ""),
        tipi: String(k.tipi ?? "gercek"),
        adi: String(k.adi ?? ""),
        birincilIletisim: (k.birincil_iletisim as string | null) ?? null,
        ibanlari: [],
        maskeliMi: false,
      }));
      return jsonOk({ items, nextCursor: null, hasMore: false }, origin);
    }

    case "davetOlustur": {
      const { data, error } = await adminClient.rpc("app_davet_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_kisi_id: String(body.kisiId ?? ""),
        p_hedef_tip: String(body.hedefTip ?? "telefon"),
        p_hedef_deger: String(body.hedefDeger ?? ""),
        p_davet_kodu: String(body.davetKodu ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "davetDogrulaVeSahiplen": {
      const { data, error } = await adminClient.rpc("app_davet_dogrula_ve_sahiplen", {
        p_actor_uid: actorUid,
        p_davet_kodu: String(body.davetKodu ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "davetKoduSorgula": {
      const { data, error } = await adminClient.rpc("app_davet_kodu_sorgula", {
        p_actor_uid: actorUid,
        p_davet_kodu: String(body.davetKodu ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "davetReddet": {
      const { data, error } = await adminClient.rpc("app_davet_reddet", {
        p_actor_uid: actorUid,
        p_davet_kodu: String(body.davetKodu ?? ""),
        p_gerekce: body.gerekce ? String(body.gerekce) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "kvkkOnayKaydet": {
      const { data, error } = await adminClient.rpc("app_kvkk_onay_kaydet", {
        p_actor_uid: actorUid,
        p_aydinlatma_versiyonu: String(body.aydinlatmaVersiyonu ?? ""),
        p_kullanim_versiyonu: String(body.kullanimVersiyonu ?? ""),
        p_pazarlama_izni: body.pazarlamaIzni === true,
        p_hesap_tipi: String(body.hesapTipi ?? "bireysel"),
        p_ad_soyad: body.adSoyad ? String(body.adSoyad) : null,
        p_iletisim: body.iletisim ? String(body.iletisim) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "yapiAyarlariGuncelle": {
      const { data, error } = await adminClient.rpc("app_yapi_ayarlari_guncelle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_ayarlar: body.ayarlar ?? null,
        p_vergi_numarasi: body.vergiNumarasi ? String(body.vergiNumarasi) : null,
        p_vergi_dairesi: body.vergiDairesi ? String(body.vergiDairesi) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "demirbasKaydet": {
      const { data, error } = await adminClient.rpc("app_demirbas_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_alan_adi: String(body.alanAdi ?? "Ortak Alan"),
        p_ad: String(body.ad ?? ""),
        p_marka_model: body.markaModel ? String(body.markaModel) : null,
        p_seri_no: body.seriNo ? String(body.seriNo) : null,
        p_garanti_bitis: body.garantiBitis ? String(body.garantiBitis) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "demirbasListele": {
      const { data, error } = await adminClient.rpc("app_demirbas_listele", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "bolumBirlestirPlan": {
      const { data, error } = await adminClient.rpc("app_bolum_birlestir_plan", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_kaynak_bolum_id: String(body.kaynakBolumId ?? ""),
        p_hedef_bolum_id: String(body.hedefBolumId ?? ""),
        p_not: body.not ? String(body.not) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "yaklasanZamanlarGetir": {
      const { data, error } = await adminClient.rpc("app_yaklasan_zamanlar_getir", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "yapilarListele": {
      const { data, error } = await adminClient
        .from("yapilar")
        .select(
          "id, ad, tip, tur, ust_yapi_id, yonetici_id, iletisim_kisi_adi, blok_sayisi, toplam_bolum_sayisi, " +
          "aktif_proje_bitis_tarihi, aktif_proje_gecici_mi, gecikmis_alacak_kurus, " +
          "gecikmis_borc_kurus, acik_talep_sayisi, gorevli_idleri, aktif_dava_sayisi, " +
          "yapi_yetkileri!inner(auth_uid, yonetici_aktif_mi)",
        )
        .eq("yapi_yetkileri.auth_uid", actorUid)
        .eq("yapi_yetkileri.yonetici_aktif_mi", true)
        .is("silinme_tarihi", null)
        .order("olusturulma_tarihi", { ascending: false });
      if (error) return mapRpcError(error.message, origin);

      const allRows = (data ?? []) as Array<Record<string, unknown>>;
      const managedRootIds = new Set<string>(
        allRows
          .filter((r) => r.ust_yapi_id === null || r.ust_yapi_id === undefined)
          .map((r) => String(r.id)),
      );
      // Kök yapıları ve üst sitesinde yetkisi OLMAYAN bağımsız/harici blokları listele.
      // Böylece harici blok yöneticisi kendi bloğunu normal yapı olarak görür,
      // site yöneticisi ise zaten site altında göreceği için çift kart görmez.
      const rows = allRows.filter(
        (r) =>
          r.ust_yapi_id === null ||
          r.ust_yapi_id === undefined ||
          !managedRootIds.has(String(r.ust_yapi_id)),
      );
      const yapiIdleri = rows.map((r) => String(r.id));
      const alacakMap = new Map<string, number>();
      if (yapiIdleri.length > 0) {
        const { data: alacakRows } = await adminClient.rpc(
          "app_yapilar_gecikmis_alacak_hesapla",
          { p_actor_uid: actorUid, p_yapi_idleri: yapiIdleri },
        );
        for (const row of (alacakRows ?? []) as Array<Record<string, unknown>>) {
          alacakMap.set(
            String(row.yapi_id),
            Number(row.gecikmis_alacak_kurus ?? 0),
          );
        }
      }
      const items = rows.map((r) => ({
        ...r,
        gecikmis_alacak_kurus: alacakMap.get(String(r.id)) ??
          Number(r.gecikmis_alacak_kurus ?? 0),
      }));
      return jsonOk({ items, nextCursor: null, hasMore: false }, origin);
    }

    case "altBloklarListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki || yetki.yonetici_aktif_mi !== true) {
        return jsonError("YETKI_YOK", "Bu yapının bloklarını görüntüleme yetkiniz yok.", 403, origin);
      }
      const { data, error } = await adminClient
        .from("yapilar")
        .select(
          "id, ad, tip, tur, ust_yapi_id, yonetici_id, iletisim_kisi_adi, blok_sayisi, toplam_bolum_sayisi, " +
          "aktif_proje_bitis_tarihi, aktif_proje_gecici_mi, gecikmis_alacak_kurus, " +
          "gecikmis_borc_kurus, acik_talep_sayisi, gorevli_idleri, aktif_dava_sayisi",
        )
        .eq("ust_yapi_id", yapiId)
        .is("silinme_tarihi", null)
        .order("ad", { ascending: true });
      if (error) return mapRpcError(error.message, origin);

      const blokIdleri = (data ?? []).map((b: Record<string, unknown>) => String(b.id));
      let managedSet = new Set<string>();
      if (blokIdleri.length > 0) {
        const { data: blokYetkiler } = await adminClient
          .from("yapi_yetkileri")
          .select("yapi_id")
          .eq("auth_uid", actorUid)
          .eq("yonetici_aktif_mi", true)
          .in("yapi_id", blokIdleri);
        managedSet = new Set<string>(
          (blokYetkiler ?? []).map((r: { yapi_id: string }) => r.yapi_id),
        );
      }

      const yonetilenBlokIdleri = blokIdleri.filter((id) => managedSet.has(id));
      const hariciBlokIdleri = blokIdleri.filter((id) => !managedSet.has(id));
      const blokAlacakMap = new Map<string, number>();

      if (yonetilenBlokIdleri.length > 0) {
        const { data: alacakRows } = await adminClient.rpc(
          "app_yapilar_gecikmis_alacak_hesapla",
          { p_actor_uid: actorUid, p_yapi_idleri: yonetilenBlokIdleri },
        );
        for (const row of (alacakRows ?? []) as Array<Record<string, unknown>>) {
          blokAlacakMap.set(
            String(row.yapi_id),
            Number(row.gecikmis_alacak_kurus ?? 0),
          );
        }
      }

      // P0 Harici Yönetim izolasyonu: harici bloklarda bloğun İÇ borcu değil,
      // yalnızca site yönetiminin o bloktan olan gecikmiş SİTE AİDATI alacağı döner.
      if (hariciBlokIdleri.length > 0) {
        const { data: siteAlacakRows } = await adminClient.rpc(
          "app_site_blok_gecikmis_alacak_hesapla",
          {
            p_actor_uid: actorUid,
            p_site_id: yapiId,
            p_blok_idleri: hariciBlokIdleri,
          },
        );
        for (const row of (siteAlacakRows ?? []) as Array<Record<string, unknown>>) {
          blokAlacakMap.set(
            String(row.blok_id),
            Number(row.gecikmis_alacak_kurus ?? 0),
          );
        }
      }

      const items = (data ?? []).map((b: Record<string, unknown>) => {
        const id = String(b.id);
        const harici = !managedSet.has(id);
        return {
          ...b,
          harici_yonetim_mi: harici,
          // Harici blokların iç gider borcu, talep, görevli, dava ve bölüm detayları gizlenir.
          gecikmis_borc_kurus: harici ? 0 : Number(b.gecikmis_borc_kurus ?? 0),
          acik_talep_sayisi: harici ? 0 : Number(b.acik_talep_sayisi ?? 0),
          gorevli_idleri: harici ? [] : (b.gorevli_idleri ?? []),
          aktif_dava_sayisi: harici ? 0 : Number(b.aktif_dava_sayisi ?? 0),
          gecikmis_alacak_kurus: blokAlacakMap.get(id) ?? 0,
        };
      });
      return jsonOk({ items, nextCursor: null, hasMore: false }, origin);
    }

    case "hariciBlokSiteOzeti": {
      const siteId = String(body.siteId ?? body.yapiId ?? "");
      const blokId = String(body.blokId ?? "");
      const { data, error } = await adminClient.rpc(
        "app_harici_blok_site_ozeti",
        {
          p_actor_uid: actorUid,
          p_site_id: siteId,
          p_blok_id: blokId,
        },
      );
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk(data as Record<string, unknown>, origin);
    }

    case "bolumlerListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki || yetki.yonetici_aktif_mi !== true) {
        return jsonError("YETKI_YOK", "Bu yapının bölümlerini görüntüleme yetkiniz yok.", 403, origin);
      }
      const { data, error } = await adminClient
        .from("bolumler")
        .select(
          "id, yapi_id, bolum_numarasi, kapi_numarasi, arsa_payi, tip, iletisim_kisisi_id, iletisim_kisi_adi, " +
          "doluluk_durumu, gecikmis_bakiye_kurus, en_eski_gecikmis_son_odeme, " +
          "acik_talep_sayisi, aktif_dava_sayisi",
        )
        .eq("yapi_id", yapiId)
        .is("silinme_tarihi", null)
        .order("bolum_numarasi", { ascending: true });
      if (error) return mapRpcError(error.message, origin);

      const rows = (data ?? []) as Array<Record<string, unknown>>;
      const bolumIdleri = rows.map((r) => String(r.id));
      const kisiIdleri = Array.from(
        new Set(
          rows
            .map((r) => (r.iletisim_kisisi_id ? String(r.iletisim_kisisi_id) : ""))
            .filter((id) => id.length > 0),
        ),
      );
      const iletisimMap = new Map<string, string>();
      const talepSayimMap = new Map<string, number>();
      const davaSayimMap = new Map<string, number>();

      const [kisilerRes, taleplerRes, davalarRes] = await Promise.all([
        kisiIdleri.length > 0
          ? adminClient
            .from("kisiler")
            .select("id, birincil_iletisim")
            .in("id", kisiIdleri)
          : Promise.resolve({ data: [] }),
        bolumIdleri.length > 0
          ? adminClient
            .from("talepler")
            .select("bolum_id")
            .eq("yapi_id", yapiId)
            .in("bolum_id", bolumIdleri)
          : Promise.resolve({ data: [] }),
        bolumIdleri.length > 0
          ? adminClient
            .from("davalar")
            .select("bolum_id")
            .eq("yapi_id", yapiId)
            .in("bolum_id", bolumIdleri)
          : Promise.resolve({ data: [] }),
      ]);

      for (const k of (kisilerRes.data ?? []) as Array<Record<string, unknown>>) {
        if (k.birincil_iletisim) {
          iletisimMap.set(String(k.id), String(k.birincil_iletisim));
        }
      }
      for (const t of (taleplerRes.data ?? []) as Array<Record<string, unknown>>) {
        if (t.bolum_id) {
          const bid = String(t.bolum_id);
          talepSayimMap.set(bid, (talepSayimMap.get(bid) ?? 0) + 1);
        }
      }
      for (const d of (davalarRes.data ?? []) as Array<Record<string, unknown>>) {
        if (d.bolum_id) {
          const bid = String(d.bolum_id);
          davaSayimMap.set(bid, (davaSayimMap.get(bid) ?? 0) + 1);
        }
      }

      const items = rows.map((r) => {
        const bid = String(r.id);
        return {
          ...r,
          iletisim_bilgisi: r.iletisim_kisisi_id
            ? (iletisimMap.get(String(r.iletisim_kisisi_id)) ?? null)
            : null,
          toplam_talep_sayisi: talepSayimMap.get(bid) ?? 0,
          toplam_dava_sayisi: davaSayimMap.get(bid) ?? 0,
        };
      });
      return jsonOk({ items, nextCursor: null, hasMore: false }, origin);
    }

    case "bolumAidatAkisiGetir": {
      const yapiId = String(body.yapiId ?? "");
      const bolumId = String(body.bolumId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki || yetki.yonetici_aktif_mi !== true) {
        return jsonError("YETKI_YOK", "Bu bölümün aidat akışını görüntüleme yetkiniz yok.", 403, origin);
      }

      const [tahRes, tshRes, cuzRes] = await Promise.all([
        adminClient
          .from("tahakkuklar")
          .select(
            "id, yapi_id, bolum_id, kaynak_id, kaynak_adi, hedef_id, hedef_adi, tutar_kurus, " +
            "guncel_anapara_kurus, guncel_bakiye_kurus, faiz_guncel_bakiye_kurus, " +
            "faiz_guncel_temerrut_bakiye_kurus, kategori, kategori_kodu, aciklama, " +
            "zamani, son_odeme, aktif_mi, ters_kayit_mi, ters_kayitla_kapatildi_mi",
          )
          .eq("yapi_id", yapiId)
          .or(`bolum_id.eq.${bolumId},hedef_id.eq.${bolumId},kaynak_id.eq.${bolumId}`)
          .order("zamani", { ascending: false })
          .limit(100),
        adminClient
          .from("tahsilatlar")
          .select(
            "id, tahakkuk_id, kaynak_cuzdan_adi, hedef_cuzdan_adi, tutar_kurus, " +
            "anaparadan_dusen_kurus, faizden_dusen_kurus, temerrut_faizden_dusen_kurus, " +
            "avansa_aktarilan_kurus, yontem, aciklama, zamani",
          )
          .eq("yapi_id", yapiId)
          .eq("bolum_id", bolumId)
          .order("zamani", { ascending: false })
          .limit(100),
        adminClient
          .from("cuzdanlar")
          .select("id, gorunen_ad, tip")
          .eq("yapi_id", yapiId)
          .in("tip", ["banka", "nakit"])
          .eq("aktif_mi", true)
          .order("tip", { ascending: true }),
      ]);

      if (tahRes.error) return mapRpcError(tahRes.error.message, origin);
      if (tshRes.error) return mapRpcError(tshRes.error.message, origin);

      const tahakkuklar = (tahRes.data ?? []) as Array<Record<string, unknown>>;
      const tahsilatlar = (tshRes.data ?? []) as Array<Record<string, unknown>>;
      let acikBorcKurus = 0;
      let acikAlacakKurus = 0;
      for (const t of tahakkuklar) {
        if (t.aktif_mi === true && t.ters_kayit_mi !== true && t.ters_kayitla_kapatildi_mi !== true) {
          const bakiye = Number(t.guncel_bakiye_kurus ?? 0);
          if (String(t.kaynak_id) === yapiId) {
            acikBorcKurus += bakiye;
          } else {
            acikAlacakKurus += bakiye;
          }
        }
      }
      const toplamTahsilatKurus = tahsilatlar.reduce(
        (sum, x) => sum + Number(x.tutar_kurus ?? 0),
        0,
      );

      return jsonOk(
        {
          ok: true,
          acikBorcKurus,
          acikAlacakKurus,
          toplamTahsilatKurus,
          tahakkuklar,
          tahsilatlar,
          cuzdanlar: cuzRes.data ?? [],
        },
        origin,
      );
    }

    case "bolumTalepleriListele": {
      const yapiId = String(body.yapiId ?? "");
      const bolumId = String(body.bolumId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki || yetki.yonetici_aktif_mi !== true) {
        return jsonError("YETKI_YOK", "Bu bölümün taleplerini görüntüleme yetkiniz yok.", 403, origin);
      }
      const { data, error } = await adminClient
        .from("talepler")
        .select("id, baslik, aciklama, kategori, oncelik, durum, olusturulma_tarihi")
        .eq("yapi_id", yapiId)
        .eq("bolum_id", bolumId)
        .order("olusturulma_tarihi", { ascending: false })
        .limit(100);
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [] }, origin);
    }

    case "bolumDavalariListele": {
      const yapiId = String(body.yapiId ?? "");
      const bolumId = String(body.bolumId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki || yetki.yonetici_aktif_mi !== true) {
        return jsonError("YETKI_YOK", "Bu bölümün dava kayıtlarını görüntüleme yetkiniz yok.", 403, origin);
      }
      const { data, error } = await adminClient
        .from("davalar")
        .select("id, dosya_no, mahkeme_adi, durum, bagli_tahakkuk_idleri, olusturulma_tarihi")
        .eq("yapi_id", yapiId)
        .eq("bolum_id", bolumId)
        .order("olusturulma_tarihi", { ascending: false })
        .limit(100);
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [] }, origin);
    }

    case "yapiGorevliEkle": {
      const { data, error } = await adminClient.rpc("app_yapi_gorevli_ekle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_adi: String(body.adi ?? ""),
        p_rol_tipi: String(body.rolTipi ?? "temsilci"),
        p_gorev_alani: body.gorevAlani ? String(body.gorevAlani) : null,
        p_birincil_iletisim: body.birincilIletisim ? String(body.birincilIletisim) : null,
        p_tckn: body.tckn ? String(body.tckn) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "bolumSakinEkle": {
      const { data, error } = await adminClient.rpc("app_bolum_sakin_ekle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_bolum_id: String(body.bolumId ?? ""),
        p_adi: String(body.adi ?? ""),
        p_rol_tipi: String(body.rolTipi ?? "malik"),
        p_birincil_iletisim: body.birincilIletisim ? String(body.birincilIletisim) : null,
        p_tckn: body.tckn ? String(body.tckn) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "bolumSakinleriListele": {
      const yapiId = String(body.yapiId ?? "");
      const bolumId = String(body.bolumId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("auth_uid")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki) {
        return jsonError("YETKI_YOK", "Bu bölümün sakinlerini görüntüleme yetkiniz yok.", 403, origin);
      }
      const { data, error } = await adminClient
        .from("kisi_roller")
        .select("id, rol_tipi, aktif_mi, kisiler!kisi_roller_kisi_id_fkey!inner(id, adi, tipi, birincil_iletisim)")
        .eq("yapi_id", yapiId)
        .eq("birim_id", bolumId)
        .eq("aktif_mi", true);
      if (error) return mapRpcError(error.message, origin);
      const items = (data ?? []).map((row: Record<string, unknown>) => {
        const k = (row.kisiler as Record<string, unknown>) ?? {};
        return {
          id: String(k.id ?? ""),
          adi: String(k.adi ?? ""),
          tipi: String(k.tipi ?? "gercek"),
          birincilIletisim: (k.birincil_iletisim as string | null) ?? null,
          rolTipi: String(row.rol_tipi ?? ""),
        };
      });
      return jsonOk({ items, nextCursor: null, hasMore: false }, origin);
    }

    case "onboardingIceAktar": {
      const { data, error } = await adminClient.rpc("app_onboarding_ice_aktar", {
        p_idempotency_key: String(body.idempotencyKey ?? ""),
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_satirlar: Array.isArray(body.satirlar) ? body.satirlar : [],
        p_dry_run: body.dryRun !== false,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "iletisimGuncelle": {
      const { data, error } = await adminClient.rpc("app_iletisim_guncelle", {
        p_actor_uid: actorUid,
        p_kisi_id: String(body.kisiId ?? ""),
        p_birincil_iletisim: String(body.birincilIletisim ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "bolumSakinDetayliEkle": {
      const { data, error } = await adminClient.rpc("app_bolum_sakin_detayli_ekle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_bolum_id: String(body.bolumId ?? ""),
        p_adi: String(body.adi ?? ""),
        p_rol_tipi: String(body.rolTipi ?? "malik"),
        p_birincil_iletisim: body.birincilIletisim ? String(body.birincilIletisim) : null,
        p_tckn: body.tckn ? String(body.tckn) : null,
        p_hisse_orani: body.hisseOrani != null ? Number(body.hisseOrani) : null,
        p_baslangic_tarihi: body.baslangicTarihi ? String(body.baslangicTarihi) : null,
        p_bitis_tarihi: body.bitisTarihi ? String(body.bitisTarihi) : null,
        p_iletisim_sorumlusu_mu: body.iletisimSorumlusuMu === true,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "bolumDevirTamamla": {
      const { data, error } = await adminClient.rpc("app_bolum_devir_tamamla", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_bolum_id: String(body.bolumId ?? ""),
        p_eski_kisi_id: String(body.eskiKisiId ?? ""),
        p_rol_tipi: String(body.rolTipi ?? "malik"),
        p_devir_tarihi: String(body.devirTarihi ?? new Date().toISOString()),
        p_yeni_adi: String(body.yeniAdi ?? ""),
        p_yeni_iletisim: body.yeniIletisim ? String(body.yeniIletisim) : null,
        p_hisse_orani: body.hisseOrani != null ? Number(body.hisseOrani) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "davetKabulOzeti": {
      const { data, error } = await adminClient.rpc("app_davet_kabul_ozeti", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "sssKaydet": {
      const { data, error } = await adminClient.rpc("app_sss_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_soru: String(body.soru ?? ""),
        p_cevap: String(body.cevap ?? ""),
        p_sira: Number(body.sira ?? 0),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "sssListele": {
      const { data, error } = await adminClient.rpc("app_sss_listele", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk({ items: data ?? [] }, origin);
    }

    case "talepBirlestir": {
      const { data, error } = await adminClient.rpc("app_talep_birlestir", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_ust_talep_id: String(body.ustTalepId ?? ""),
        p_alt_talep_id: String(body.altTalepId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "hariciBlokOdemeMutabakat": {
      const { data, error } = await adminClient.rpc("app_harici_blok_odeme_mutabakat", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_blok_id: String(body.blokId ?? ""),
        p_tutar_kurus: Number(body.tutarKurus ?? 0),
        p_referans_no: String(body.referansNo ?? ""),
        p_aciklama: body.aciklama ? String(body.aciklama) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "hariciBlokGiderOzeti": {
      const { data, error } = await adminClient.rpc("app_harici_blok_gider_ozeti", {
        p_yapi_id: String(body.yapiId ?? ""),
        p_blok_id: String(body.blokId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "hariciBlokOzelFonAc": {
      const { data, error } = await adminClient.rpc("app_harici_blok_ozel_fon_ac", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_blok_id: String(body.blokId ?? ""),
        p_fon_adi: String(body.fonAdi ?? ""),
        p_acilis_kurus: Number(body.acilisKurus ?? 0),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "hariciBlokCokluOzet": {
      const { data, error } = await adminClient.rpc("app_harici_blok_coklu_ozet", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk({ items: data ?? [] }, origin);
    }

    case "hayatiBilgiKaydet": {
      const { data, error } = await adminClient.rpc("app_hayati_bilgi_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_bilgi_tipi: String(body.bilgiTipi ?? "aracPlaka"),
        p_deger: String(body.deger ?? ""),
        p_bolum_id: body.bolumId ? String(body.bolumId) : null,
        p_aciklama: body.aciklama ? String(body.aciklama) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tasinmaTalebiKaydet": {
      const { data, error } = await adminClient.rpc("app_tasinma_talebi_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_kisi_adi: String(body.kisiAdi ?? ""),
        p_tasinma_tarihi: String(body.tasinmaTarihi ?? ""),
        p_saat_araligi: String(body.saatAraligi ?? "09:00-17:00"),
        p_depozito_kurus: Number(body.depozitoKurus ?? 0),
        p_hasar_notu: body.hasarNotu ? String(body.hasarNotu) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "ortakAlanKuraliKaydet": {
      const { data, error } = await adminClient.rpc("app_ortak_alan_kurali_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_alan_adi: String(body.alanAdi ?? ""),
        p_kullanim_saatleri: String(body.kullanimSaatleri ?? "09:00-22:00"),
        p_kisi_siniri: Number(body.kisiSiniri ?? 10),
        p_depozito_kurus: Number(body.depozitoKurus ?? 0),
        p_bakimda_kapali_mi: body.bakimdaKapaliMi === true,
        p_bakim_notu: body.bakimNotu ? String(body.bakimNotu) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "kisiYatirimciOzet": {
      const { data, error } = await adminClient.rpc("app_kisi_yatirimci_ozet", {
        p_yapi_id: String(body.yapiId ?? ""),
        p_kisi_id: String(body.kisiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "duyuruHedefliOlustur": {
      const { data, error } = await adminClient.rpc("app_duyuru_hedefli_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_baslik: String(body.baslik ?? ""),
        p_icerik: String(body.icerik ?? ""),
        p_hedef_kitle: String(body.hedefKitle ?? "tum"),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "cokluYapiOlustur": {
      const { data, error } = await adminClient.rpc("app_coklu_yapi_olustur", {
        p_actor_uid: actorUid,
        p_yapilar: Array.isArray(body.yapilar) ? body.yapilar : [],
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "hariciBlokDenetciAta": {
      const { data, error } = await adminClient.rpc("app_harici_blok_denetci_ata", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_blok_id: String(body.blokId ?? ""),
        p_kisi_adi: String(body.kisiAdi ?? ""),
        p_iletisim: body.iletisim ? String(body.iletisim) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "hariciBlokAcilDuyuruIlet": {
      const { data, error } = await adminClient.rpc("app_harici_blok_acil_duyuru_ilet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_blok_id: String(body.blokId ?? ""),
        p_baslik: String(body.baslik ?? ""),
        p_icerik: String(body.icerik ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    default:
      return null;
  }
}
