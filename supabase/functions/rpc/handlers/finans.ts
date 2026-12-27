import type { RpcContext } from "./types.ts";
import { jsonError, jsonOk, mapRpcError } from "../../_shared/envelope.ts";
import {
  createV4SignedReadUrl,
  getFirebaseStorageBucket,
  isValidDekontPath,
  loadFirebaseServiceAccount,
  verifyObjectMagicBytes,
} from "../../_shared/firebase_storage.ts";

export async function handle_finans(ctx: RpcContext): Promise<Response | null> {
  const { rpcAdi, body, adminClient, actorUid, kisiId, origin } = ctx;
  switch (rpcAdi) {
    case "finansOzetGetir": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki || yetki.yonetici_aktif_mi !== true) {
        return jsonError("YETKI_YOK", "Bu yapının finans verilerini görüntüleme yetkiniz yok.", 403, origin);
      }

      // Teknik `genel` cüzdanları UI listelerinde ve kasa toplamında gizlenir.
      const [{ data: cuzdanData }, { data: tahData }, { data: tshData }] = await Promise.all([
        adminClient
          .from("cuzdanlar")
          .select("id, yapi_id, gorunen_ad, tip, tur, fon_turu, guncel_bakiye_kurus, aktif_mi")
          .eq("yapi_id", yapiId)
          .neq("tip", "genel")
          .order("gorunen_ad", { ascending: true }),
        adminClient
          .from("tahakkuklar")
          .select(
            "id, yapi_id, bolum_id, kaynak_id, kaynak_adi, hedef_id, hedef_adi, tutar_kurus, " +
            "guncel_anapara_kurus, guncel_bakiye_kurus, faiz_guncel_bakiye_kurus, " +
            "faiz_guncel_temerrut_bakiye_kurus, kategori, kategori_kodu, aciklama, fon_turu, " +
            "zamani, son_odeme, aktif_mi, ters_kayit_mi, ters_kayitla_kapatildi_mi, acilis_devri_mi, butce_disi_mi",
          )
          .eq("yapi_id", yapiId)
          .order("olusturulma_tarihi", { ascending: false })
          .limit(50),
        adminClient
          .from("tahsilatlar")
          .select(
            "id, yapi_id, tahakkuk_id, kaynak_cuzdan_adi, hedef_cuzdan_adi, tutar_kurus, " +
            "anaparadan_dusen_kurus, faizden_dusen_kurus, temerrut_faizden_dusen_kurus, " +
            "avansa_aktarilan_kurus, yontem, aciklama, ters_kayit_mi, duzeltildi_mi, zamani",
          )
          .eq("yapi_id", yapiId)
          .order("zamani", { ascending: false })
          .limit(50),
      ]);

      const cuzdanlar = cuzdanData ?? [];
      const kasaBankaToplamKurus = cuzdanlar
        .filter((c: Record<string, unknown>) => c.tip === "nakit" || c.tip === "banka")
        .reduce((sum: number, c: Record<string, unknown>) => sum + Number(c.guncel_bakiye_kurus ?? 0), 0);

      return jsonOk(
        {
          kasaBankaToplamKurus,
          cuzdanlar,
          tahakkuklar: tahData ?? [],
          tahsilatlar: tshData ?? [],
        },
        origin,
      );
    }

    case "cuzdanOlustur": {
      const { data, error } = await adminClient.rpc("app_cuzdan_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_gorunen_ad: String(body.gorunenAd ?? ""),
        p_tip: String(body.tip ?? "banka"),
        p_tur: String(body.tur ?? "varlik"),
        p_fon_turu: String(body.fonTuru ?? "isletme"),
        p_acilis_bakiye_kurus: Number(body.acilisBakiyeKurus ?? 0),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tahakkukOlustur": {
      const { data, error } = await adminClient.rpc("app_tahakkuk_olustur", {
        p_idempotency_key: String(body.idempotencyKey ?? ""),
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_kaynak_id: String(body.kaynakId ?? ""),
        p_kaynak_turu: String(body.kaynakTuru ?? "anaYapi"),
        p_kaynak_adi: String(body.kaynakAdi ?? ""),
        p_hedef_id: String(body.hedefId ?? ""),
        p_hedef_turu: String(body.hedefTuru ?? "kisi"),
        p_hedef_adi: String(body.hedefAdi ?? ""),
        p_tutar_kurus: Number(body.tutarKurus ?? 0),
        p_kategori: String(body.kategori ?? "Aidat"),
        p_kategori_kodu: String(body.kategoriKodu ?? "aidat"),
        p_aciklama: String(body.aciklama ?? ""),
        p_fon_turu: String(body.fonTuru ?? "isletme"),
        p_bolum_id: body.bolumId ? String(body.bolumId) : null,
        p_sorumlu_kisi_id: body.sorumluKisiId ? String(body.sorumluKisiId) : null,
        p_sorumluluk_tipi: body.sorumlulukTipi ? String(body.sorumlulukTipi) : null,
        p_son_odeme: body.sonOdeme ? String(body.sonOdeme) : null,
        p_karar_id: body.kararId ? String(body.kararId) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tahsilatOlustur": {
      const { data, error } = await adminClient.rpc("app_tahsilat_olustur", {
        p_idempotency_key: String(body.idempotencyKey ?? ""),
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tahakkuk_id: String(body.tahakkukId ?? ""),
        p_cuzdan_id: String(body.cuzdanId ?? ""),
        p_tutar_kurus: Number(body.tutarKurus ?? 0),
        p_yontem: String(body.yontem ?? "bankaHavale"),
        p_aciklama: body.aciklama ? String(body.aciklama) : null,
        p_dekont_path: body.dekontPath ? String(body.dekontPath) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "giderKaydetVeOde": {
      const { data, error } = await adminClient.rpc("app_gider_kaydet_ve_ode", {
        p_idempotency_key: String(body.idempotencyKey ?? ""),
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_karsi_taraf_adi: String(body.karsiTarafAdi ?? ""),
        p_kategori_kodu: String(body.kategoriKodu ?? "diger_gider"),
        p_tutar_kurus: Number(body.tutarKurus ?? 0),
        p_cuzdan_id: String(body.cuzdanId ?? ""),
        p_yontem: String(body.yontem ?? "bankaHavale"),
        p_aciklama: String(body.aciklama ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "gelirKaydetVeTahsilEt": {
      const { data, error } = await adminClient.rpc("app_gelir_kaydet_ve_tahsil_et", {
        p_idempotency_key: String(body.idempotencyKey ?? ""),
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_karsi_taraf_adi: String(body.karsiTarafAdi ?? ""),
        p_kategori_kodu: String(body.kategoriKodu ?? "diger_gelir"),
        p_tutar_kurus: Number(body.tutarKurus ?? 0),
        p_cuzdan_id: String(body.cuzdanId ?? ""),
        p_yontem: String(body.yontem ?? "bankaHavale"),
        p_aciklama: String(body.aciklama ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tersKayitOlustur": {
      const { data, error } = await adminClient.rpc("app_ters_kayit_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tahakkuk_id: String(body.tahakkukId ?? ""),
        p_aciklama: String(body.aciklama ?? "Düzeltme / ters kayıt"),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "cuzdanTransferOlustur": {
      const { data, error } = await adminClient.rpc("app_cuzdan_transfer_olustur", {
        p_idempotency_key: String(body.idempotencyKey ?? ""),
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_kaynak_cuzdan_id: String(body.kaynakCuzdanId ?? ""),
        p_hedef_cuzdan_id: String(body.hedefCuzdanId ?? ""),
        p_tutar_kurus: Number(body.tutarKurus ?? 0),
        p_transfer_tipi: String(body.transferTipi ?? "virman"),
        p_aciklama: body.aciklama ? String(body.aciklama) : null,
        p_karar_id: body.kararId ? String(body.kararId) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "avansMahsupUygula": {
      const { data, error } = await adminClient.rpc("app_avans_mahsup_uygula", {
        p_idempotency_key: String(body.idempotencyKey ?? ""),
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_avans_bakiye_id: String(body.avansBakiyeId ?? ""),
        p_tahakkuk_id: String(body.tahakkukId ?? ""),
        p_tutar_kurus: Number(body.tutarKurus ?? 0),
        p_aciklama: body.aciklama ? String(body.aciklama) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "avansIadeEt": {
      const { data, error } = await adminClient.rpc("app_avans_iade_et", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_avans_bakiye_id: String(body.avansBakiyeId ?? ""),
        p_tutar_kurus: Number(body.tutarKurus ?? 0),
        p_aciklama: body.aciklama ? String(body.aciklama) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "avansBakiyeleriListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki || yetki.yonetici_aktif_mi !== true) {
        return jsonError("YETKI_YOK", "Avans bakiyelerini görüntüleme yetkiniz yok.", 403, origin);
      }
      const { data, error } = await adminClient
        .from("avans_bakiyeleri")
        .select("id, yapi_id, aktor_id, bakiye_kurus, guncellenme_tarihi")
        .eq("yapi_id", yapiId)
        .order("guncellenme_tarihi", { ascending: false });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "cuzdanTransferleriListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki || yetki.yonetici_aktif_mi !== true) {
        return jsonError("YETKI_YOK", "Transfer kayıtlarını görüntüleme yetkiniz yok.", 403, origin);
      }
      const { data, error } = await adminClient
        .from("cuzdan_transferleri")
        .select("id, yapi_id, kaynak_cuzdan_id, hedef_cuzdan_id, tutar_kurus, transfer_tipi, aciklama, olusturulma_tarihi")
        .eq("yapi_id", yapiId)
        .order("olusturulma_tarihi", { ascending: false })
        .limit(50);
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "faizIndirimiUygula": {
      const { data, error } = await adminClient.rpc("app_faiz_indirimi_uygula", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tahakkuk_id: String(body.tahakkukId ?? ""),
        p_tip: String(body.tip ?? "tamaminiSilVeDurdur"),
        p_neden: String(body.neden ?? "genelKurulAffi"),
        p_deger: Number(body.deger ?? 0),
        p_karar_id: body.kararId ? String(body.kararId) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tahsilatDuzelt": {
      const { data, error } = await adminClient.rpc("app_tahsilat_duzelt", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tahsilat_id: String(body.tahsilatId ?? ""),
        p_grup_modu: String(body.grupModu ?? "tekilSatir"),
        p_yeni_aciklama: body.yeniAciklama ? String(body.yeniAciklama) : null,
        p_yeni_dekont_path: body.yeniDekontPath ? String(body.yeniDekontPath) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "kistelyevmDuzelt": {
      const { data, error } = await adminClient.rpc("app_kistelyevm_duzelt", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tahakkuk_id: String(body.tahakkukId ?? ""),
        p_gun_sayisi: Number(body.gunSayisi ?? 15),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "acilisDevriOlustur": {
      const { data, error } = await adminClient.rpc("app_acilis_devri_olustur", {
        p_idempotency_key: String(body.idempotencyKey ?? ""),
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_bolum_id: body.bolumId ? String(body.bolumId) : null,
        p_tutar_kurus: Number(body.tutarKurus ?? 0),
        p_devir_faiz_kurus: Number(body.devirFaizKurus ?? 0),
        p_devir_tarihi: body.devirTarihi ? String(body.devirTarihi) : undefined,
        p_aciklama: body.aciklama ? String(body.aciklama) : undefined,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "cuzdanGuncelle": {
      const { data, error } = await adminClient.rpc("app_cuzdan_guncelle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_cuzdan_id: String(body.cuzdanId ?? ""),
        p_gorunen_ad: String(body.gorunenAd ?? ""),
        p_aktif_mi: typeof body.aktifMi === "boolean" ? body.aktifMi : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "cuzdanOzetGetir": {
      const { data, error } = await adminClient.rpc("app_cuzdan_ozet_getir", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "butceGuncelle": {
      const { data, error } = await adminClient.rpc("app_butce_guncelle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_proje_id: String(body.projeId ?? ""),
        p_faiz_orani: body.faizOrani !== undefined ? Number(body.faizOrani) : null,
        p_aidat_gunu: body.aidatGunu !== undefined ? Number(body.aidatGunu) : null,
        p_son_odeme_musadesi: body.sonOdemeMusadesi !== undefined ? Number(body.sonOdemeMusadesi) : null,
        p_ek_butce_limiti: body.ekButceLimiti !== undefined ? Number(body.ekButceLimiti) : null,
        p_detaylar: body.detaylar ? String(body.detaylar) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "topluTersKayitOlustur": {
      const { data, error } = await adminClient.rpc("app_toplu_ters_kayit_olustur", {
        p_idempotency_key: String(body.idempotencyKey ?? ""),
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_toplu_islem_id: String(body.topluIslemId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tahsilatManuelMutabakatOnayla": {
      const { data, error } = await adminClient.rpc("app_tahsilat_manuel_mutabakat_onayla", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tahsilat_id: String(body.tahsilatId ?? ""),
        p_aciklama: body.aciklama ? String(body.aciklama) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "malikKiraciGecikmisOzetGetir": {
      const { data, error } = await adminClient.rpc("app_malik_kiraci_gecikmis_ozet_getir", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_bolum_id: String(body.bolumId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "dayanakKararTalepEt": {
      const { data, error } = await adminClient.rpc("app_dayanak_karar_talep_et", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tahakkuk_id: String(body.tahakkukId ?? ""),
        p_aciklama: body.aciklama ? String(body.aciklama) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    default:
      return null;
  }
}
