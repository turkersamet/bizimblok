import type { RpcContext } from "./types.ts";
import { jsonError, jsonOk, mapRpcError } from "../../_shared/envelope.ts";
import {
  createV4SignedReadUrl,
  getFirebaseStorageBucket,
  isValidDekontPath,
  loadFirebaseServiceAccount,
  verifyObjectMagicBytes,
} from "../../_shared/firebase_storage.ts";

export async function handle_faz4_moduller(ctx: RpcContext): Promise<Response | null> {
  const { rpcAdi, body, adminClient, actorUid, kisiId, origin } = ctx;
  switch (rpcAdi) {
    case "guvenlikKayitlariListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data, error } = await adminClient
        .from("guvenlik_kayitlari")
        .select("id, yapi_id, ziyaretci_adi, plaka, giris_zamani, cikis_zamani")
        .eq("yapi_id", yapiId)
        .order("giris_zamani", { ascending: false })
        .limit(50);
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "guvenlikKaydiOlustur": {
      const { data, error } = await adminClient.rpc("app_guvenlik_kaydi_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_ziyaretci_adi: String(body.ziyaretciAdi ?? ""),
        p_plaka: body.plaka ? String(body.plaka) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "guvenlikCikisYap": {
      const { data, error } = await adminClient.rpc("app_guvenlik_cikis_yap", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_kayit_id: String(body.kayitId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "anketlerListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data, error } = await adminClient
        .from("anketler")
        .select("id, yapi_id, baslik, secenekler, aktif_mi, olusturulma_tarihi")
        .eq("yapi_id", yapiId)
        .order("olusturulma_tarihi", { ascending: false });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "anketOlustur": {
      const { data, error } = await adminClient.rpc("app_anket_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_baslik: String(body.baslik ?? ""),
        p_secenekler: Array.isArray(body.secenekler) ? body.secenekler : ["Evet", "Hayır"],
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "anketOyVer": {
      const { data, error } = await adminClient.rpc("app_anket_oy_ver", {
        p_actor_uid: actorUid,
        p_anket_id: String(body.anketId ?? ""),
        p_secenek_index: Number(body.secenekIndex ?? 0),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "rezervasyonlarListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data, error } = await adminClient
        .from("ortak_alan_rezervasyonlari")
        .select("id, yapi_id, alan_adi, baslangic, bitis, durum")
        .eq("yapi_id", yapiId)
        .order("baslangic", { ascending: false });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "rezervasyonOlustur": {
      const { data, error } = await adminClient.rpc("app_rezervasyon_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_alan_adi: String(body.alanAdi ?? "Toplantı Salonu"),
        p_baslangic: String(body.baslangic ?? ""),
        p_bitis: String(body.bitis ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "rezervasyonKararVer": {
      const { data, error } = await adminClient.rpc("app_rezervasyon_karar_ver", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_rezervasyon_id: String(body.rezervasyonId ?? ""),
        p_durum: String(body.durum ?? "onaylandi"),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "sayacDonemleriListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data, error } = await adminClient
        .from("sayac_dagitim_donemleri")
        .select("id, yapi_id, donem_anahtari, sayac_tipi, toplam_tutar_kurus, durum")
        .eq("yapi_id", yapiId)
        .order("donem_anahtari", { ascending: false });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "sayacDonemiOlustur": {
      const { data, error } = await adminClient.rpc("app_sayac_donemi_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_donem_anahtari: String(body.donemAnahtari ?? ""),
        p_sayac_tipi: String(body.sayacTipi ?? "su"),
        p_toplam_tutar_kurus: Number(body.toplamTutarKurus ?? 0),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "genelKurullarListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data, error } = await adminClient
        .from("genel_kurullar")
        .select("id, yapi_id, baslik, toplanti_tarihi, durum")
        .eq("yapi_id", yapiId)
        .order("toplanti_tarihi", { ascending: false });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "genelKurulOlustur": {
      const { data, error } = await adminClient.rpc("app_genel_kurul_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_baslik: String(body.baslik ?? ""),
        p_toplanti_tarihi: String(body.toplantiTarihi ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "plakaSorgula": {
      const { data, error } = await adminClient.rpc("app_plaka_sorgula", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_plaka: String(body.plaka ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "genelKurulOzetGetir": {
      const { data, error } = await adminClient.rpc("app_genel_kurul_ozet_getir", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "sayacOzetGetir": {
      const { data, error } = await adminClient.rpc("app_sayac_ozet_getir", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "sayacCsvDagit": {
      const { data, error } = await adminClient.rpc("app_sayac_csv_dagit", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_donem_id: String(body.donemId ?? ""),
        p_satirlar: Array.isArray(body.satirlar) ? body.satirlar : [],
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    default:
      return null;
  }
}
