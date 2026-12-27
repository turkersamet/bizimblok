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

    case "yapilarListele": {
      const { data, error } = await adminClient
        .from("yapilar")
        .select(
          "id, ad, tip, tur, ust_yapi_id, iletisim_kisi_adi, blok_sayisi, toplam_bolum_sayisi, " +
          "aktif_proje_bitis_tarihi, aktif_proje_gecici_mi, gecikmis_alacak_kurus, " +
          "gecikmis_borc_kurus, acik_talep_sayisi, gorevli_idleri, aktif_dava_sayisi, " +
          "yapi_yetkileri!inner(auth_uid)",
        )
        .eq("yapi_yetkileri.auth_uid", actorUid)
        .neq("tur", "blok")
        .is("silinme_tarihi", null)
        .order("olusturulma_tarihi", { ascending: false });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "altBloklarListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("auth_uid")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki) {
        return jsonError("YETKI_YOK", "Bu yapının bloklarını görüntüleme yetkiniz yok.", 403, origin);
      }
      const { data, error } = await adminClient
        .from("yapilar")
        .select(
          "id, ad, tip, tur, ust_yapi_id, iletisim_kisi_adi, blok_sayisi, toplam_bolum_sayisi, " +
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

      const items = (data ?? []).map((b: Record<string, unknown>) => ({
        ...b,
        harici_yonetim_mi: !managedSet.has(String(b.id)),
      }));
      return jsonOk({ items, nextCursor: null, hasMore: false }, origin);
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
          "id, yapi_id, bolum_numarasi, kapi_numarasi, arsa_payi, tip, iletisim_kisi_adi, " +
          "doluluk_durumu, gecikmis_bakiye_kurus, en_eski_gecikmis_son_odeme, " +
          "acik_talep_sayisi, aktif_dava_sayisi",
        )
        .eq("yapi_id", yapiId)
        .is("silinme_tarihi", null)
        .order("bolum_numarasi", { ascending: true });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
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

    default:
      return null;
  }
}
