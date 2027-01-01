import { resolveRollupYapiIdleri, type RpcContext } from "./types.ts";
import { jsonError, jsonOk, mapRpcError } from "../../_shared/envelope.ts";
import {
  createV4SignedReadUrl,
  getFirebaseStorageBucket,
  isValidDekontPath,
  loadFirebaseServiceAccount,
  verifyObjectMagicBytes,
} from "../../_shared/firebase_storage.ts";

export async function handle_faz2_otomasyon(ctx: RpcContext): Promise<Response | null> {
  const { rpcAdi, body, adminClient, actorUid, kisiId, origin } = ctx;
  switch (rpcAdi) {
    case "odemeBildirimiOlustur": {
      const yapiId = String(body.yapiId ?? "");
      const dekontPath = body.dekontPath ? String(body.dekontPath).trim() : null;
      if (dekontPath) {
        if (!isValidDekontPath(dekontPath, yapiId)) {
          return jsonError("DOSYA_GECERSIZ", "Geçersiz dekont dosya yolu.", 422, origin);
        }
        const sa = loadFirebaseServiceAccount();
        if (sa) {
          const bucket = getFirebaseStorageBucket(firebaseProjectId);
          const check = await verifyObjectMagicBytes(sa, bucket, dekontPath);
          if (!check.ok) {
            return jsonError(
              "DOSYA_GECERSIZ",
              "Dekont dosyası bulunamadı veya imza doğrulamasından geçemedi (PDF/PNG/JPEG/WEBP).",
              422,
              origin,
            );
          }
        }
      }
      const { data, error } = await adminClient.rpc("app_odeme_bildirimi_olustur", {
        p_idempotency_key: String(body.idempotencyKey ?? ""),
        p_actor_uid: actorUid,
        p_yapi_id: yapiId,
        p_tutar_kurus: Number(body.tutarKurus ?? 0),
        p_islem_tarihi: body.islemTarihi ? String(body.islemTarihi) : null,
        p_bolum_id: body.bolumId ? String(body.bolumId) : null,
        p_dekont_path: dekontPath,
        p_aciklama: body.aciklama ? String(body.aciklama) : null,
        p_hedef_cuzdan_id: body.hedefCuzdanId ? String(body.hedefCuzdanId) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "dekontUrlGetir": {
      const yapiId = String(body.yapiId ?? "");
      const bildirimId = String(body.bildirimId ?? "");
      const { data: bildirim, error: bErr } = await adminClient
        .from("odeme_bildirimleri")
        .select("id, yapi_id, gonderen_kisi_id, dekont_path")
        .eq("id", bildirimId)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (bErr || !bildirim) {
        return jsonError("KAYIT_BULUNAMADI", "Ödeme bildirimi bulunamadı.", 404, origin);
      }
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      const { data: userRow } = await adminClient
        .from("kullanicilar")
        .select("kisi_id")
        .eq("id", actorUid)
        .maybeSingle();
      const isManager = yetki?.yonetici_aktif_mi === true;
      const isOwner = userRow?.kisi_id != null && userRow.kisi_id === bildirim.gonderen_kisi_id;
      if (!isManager && !isOwner) {
        return jsonError("YETKI_YOK", "Bu dekontu görüntüleme yetkiniz yok.", 403, origin);
      }
      const dekontPath = typeof bildirim.dekont_path === "string" ? bildirim.dekont_path : "";
      if (!dekontPath || !isValidDekontPath(dekontPath, yapiId)) {
        return jsonError("KAYIT_BULUNAMADI", "Bu bildirime bağlı geçerli bir dekont bulunamadı.", 404, origin);
      }
      const sa = loadFirebaseServiceAccount();
      if (!sa) {
        return jsonError(
          "BAKIM_MODU",
          "İmzalı dekont bağlantısı için sunucuda FIREBASE_SERVICE_ACCOUNT_JSON henüz tanımlanmadı.",
          503,
          origin,
        );
      }
      const bucket = getFirebaseStorageBucket(firebaseProjectId);
      const check = await verifyObjectMagicBytes(sa, bucket, dekontPath);
      if (!check.ok) {
        return jsonError(
          "DOSYA_GECERSIZ",
          "Dekont dosyası doğrulanamadı (PDF/PNG/JPEG/WEBP bekleniyor).",
          422,
          origin,
        );
      }
      const signedUrl = await createV4SignedReadUrl(sa, bucket, dekontPath, 900);
      return jsonOk(
        { ok: true, url: signedUrl, expiresInSeconds: 900, mimeType: check.mimeType },
        origin,
      );
    }

    case "odemeBildirimiOnayla": {
      const { data, error } = await adminClient.rpc("app_odeme_bildirimi_onayla", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_bildirim_id: String(body.bildirimId ?? ""),
        p_onayla_mi: body.onaylaMi === true,
        p_ret_nedeni: body.retNedeni ? String(body.retNedeni) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "odemeBildirimleriListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki || yetki.yonetici_aktif_mi !== true) {
        return jsonError("YETKI_YOK", "Ödeme bildirimlerini görüntüleme yetkiniz yok.", 403, origin);
      }
      const yapiIdleri = await resolveRollupYapiIdleri(adminClient, actorUid, yapiId, true);
      const { data, error } = await adminClient
        .from("odeme_bildirimleri")
        .select(
          "id, yapi_id, bolum_id, hedef_cuzdan_id, gonderen_kisi_id, tutar_kurus, dekont_path, aciklama, " +
          "durum, ret_nedeni, islem_tarihi, olusturulma_tarihi, " +
          "kisiler!inner(adi), bolumler(bolum_numarasi, kapi_numarasi), cuzdanlar(gorunen_ad)",
        )
        .in("yapi_id", yapiIdleri)
        .order("olusturulma_tarihi", { ascending: false });
      if (error) return mapRpcError(error.message, origin);
      const items = (data ?? []).map((row: Record<string, unknown>) => {
        const k = (row.kisiler as Record<string, unknown>) ?? {};
        const b = row.bolumler as Record<string, unknown> | null;
        const c = row.cuzdanlar as Record<string, unknown> | null;
        const bolumNo = b?.kapi_numarasi || b?.bolum_numarasi;
        return {
          ...row,
          gonderen_adi: String(k.adi ?? "Sakin"),
          bolum_etiketi: bolumNo ? `Daire ${bolumNo}` : null,
          hedef_cuzdan_adi: c?.gorunen_ad ? String(c.gorunen_ad) : null,
        };
      });
      return jsonOk({ items, nextCursor: null, hasMore: false }, origin);
    }

    case "periyodikSablonKaydet": {
      const { data, error } = await adminClient.rpc("app_periyodik_sablon_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tip: String(body.tip ?? "gelir"),
        p_kategori: String(body.kategori ?? "Aidat"),
        p_kategori_kodu: String(body.kategoriKodu ?? "aidat"),
        p_aciklama_sablonu: String(body.aciklamaSablonu ?? "Aylık Aidat"),
        p_periyot: String(body.periyot ?? "aylik"),
        p_baslangic_donemi: String(body.baslangicDonemi ?? "2026-12"),
        p_tetikleme_gunu: Number(body.tetiklemeGunu ?? 1),
        p_sabit_toplam_tutar_kurus: Number(body.sabitToplamTutarKurus ?? 0),
        p_fon_turu: String(body.fonTuru ?? "isletme"),
        p_dagitim_modeli: String(body.dagitimModeli ?? "esit"),
        p_sorumluluk_tipi: String(body.sorumlulukTipi ?? "malik"),
        p_son_odeme_musadesi: Number(body.sonOdemeMusadesi ?? 5),
        p_aktif_mi: body.aktifMi !== false,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "periyodikSablonlarListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki || yetki.yonetici_aktif_mi !== true) {
        return jsonError("YETKI_YOK", "Periyodik şablonları görüntüleme yetkiniz yok.", 403, origin);
      }
      const { data, error } = await adminClient
        .from("periyodik_tahakkuk_sablonlari")
        .select(
          "id, yapi_id, tip, fon_turu, kategori, aciklama_sablonu, periyot, " +
          "baslangic_donemi, tetikleme_gunu, sabit_toplam_tutar_kurus, aktif_mi, son_uretilen_donem",
        )
        .eq("yapi_id", yapiId)
        .order("olusturulma_tarihi", { ascending: false });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "periyodikEkUret": {
      const { data, error } = await adminClient.rpc("app_periyodik_ek_uret", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_sablon_id: String(body.sablonId ?? ""),
        p_donem_anahtari: String(body.donemAnahtari ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "mutabakatUyarilariListele": {
      const yapiId = body.yapiId ? String(body.yapiId) : null;
      let query = adminClient
        .from("mutabakat_uyarilari")
        .select("id, yapi_id, kontrol_tipi, detay, fark_kurus, durum, olusturulma_tarihi")
        .order("olusturulma_tarihi", { ascending: false })
        .limit(50);
      if (yapiId) {
        const { data: yetki } = await adminClient
          .from("yapi_yetkileri")
          .select("yonetici_aktif_mi")
          .eq("auth_uid", actorUid)
          .eq("yapi_id", yapiId)
          .maybeSingle();
        if (!yetki || yetki.yonetici_aktif_mi !== true) {
          return jsonError("YETKI_YOK", "Mutabakat uyarılarını görüntüleme yetkiniz yok.", 403, origin);
        }
        query = query.eq("yapi_id", yapiId);
      }
      const { data, error } = await query;
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "cronLogListele": {
      const { data, error } = await adminClient
        .from("cron_calisma_log")
        .select("id, gorev_adi, calisma_tarihi, durum, islenen_adet, hata_ozeti, baslangic_zamani, bitis_zamani")
        .order("baslangic_zamani", { ascending: false })
        .limit(50);
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "bankaSablonlariListele": {
      const { data, error } = await adminClient
        .from("banka_ekstre_sablonlari")
        .select("id, banka_adi, ayirici, kodlama")
        .order("banka_adi", { ascending: true });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "bankaHareketleriListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki || yetki.yonetici_aktif_mi !== true) {
        return jsonError("YETKI_YOK", "Banka hareketlerini görüntüleme yetkiniz yok.", 403, origin);
      }
      const { data, error } = await adminClient
        .from("banka_hareketleri")
        .select(
          "id, yapi_id, cuzdan_id, islem_tarihi, gun_ici_sira_no, tutar_kurus, " +
          "aciklama, gonderen_adi, durum, eslesen_tahakkuk_id",
        )
        .eq("yapi_id", yapiId)
        .order("islem_tarihi", { ascending: false })
        .limit(100);
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "bankaEkstresiIceAktar": {
      const { data, error } = await adminClient.rpc("app_banka_ekstresi_ice_aktar", {
        p_idempotency_key: String(body.idempotencyKey ?? ""),
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_cuzdan_id: String(body.cuzdanId ?? ""),
        p_satirlar: Array.isArray(body.satirlar) ? body.satirlar : [],
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "bankaEslestirmeOnayla": {
      const { data, error } = await adminClient.rpc("app_banka_eslestirme_onayla", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_hareket_id: String(body.hareketId ?? ""),
        p_tahakkuk_id: String(body.tahakkukId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "bankaHareketiYokSay": {
      const { data, error } = await adminClient.rpc("app_banka_hareketi_yok_say", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_hareket_id: String(body.hareketId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "yapiPosGetir": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki || yetki.yonetici_aktif_mi !== true) {
        return jsonError("YETKI_YOK", "Sanal POS ayarlarını görüntüleme yetkiniz yok.", 403, origin);
      }
      const { data, error } = await adminClient
        .from("yapi_pos_yapilandirmalari")
        .select("yapi_id, saglayici, mod, komisyon_yansitma, aktif_mi, guncellenme_tarihi")
        .eq("yapi_id", yapiId)
        .maybeSingle();
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ ok: true, pos: data ?? { yapi_id: yapiId, saglayici: "iyzico", mod: "kapali", komisyon_yansitma: "yapi", aktif_mi: false } }, origin);
    }

    case "yapiPosYapilandir": {
      const { data, error } = await adminClient.rpc("app_yapi_pos_yapilandir", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_saglayici: String(body.saglayici ?? "iyzico"),
        p_mod: String(body.mod ?? "kapali"),
        p_komisyon_yansitma: String(body.komisyonYansitma ?? "yapi"),
        p_aktif_mi: body.aktifMi === true,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "sanalPosOdemeBaslat": {
      const { data, error } = await adminClient.rpc("app_sanal_pos_odeme_baslat", {
        p_idempotency_key: String(body.idempotencyKey ?? ""),
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tahakkuk_idleri: Array.isArray(body.tahakkukIdleri) ? body.tahakkukIdleri : [],
        p_tutar_kurus: Number(body.tutarKurus ?? 0),
        p_taksit: Number(body.taksit ?? 1),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "odemeNiyetleriListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki || yetki.yonetici_aktif_mi !== true) {
        return jsonError("YETKI_YOK", "Ödeme niyetlerini görüntüleme yetkiniz yok.", 403, origin);
      }
      const { data, error } = await adminClient
        .from("odeme_niyetleri")
        .select("id, yapi_id, tutar_kurus, taksit, durum, saglayici_islem_id, olusturulma_tarihi")
        .eq("yapi_id", yapiId)
        .order("olusturulma_tarihi", { ascending: false })
        .limit(50);
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "bildirimKuyruguListele": {
      const yapiId = body.yapiId ? String(body.yapiId) : null;
      let query = adminClient
        .from("bildirim_kuyrugu")
        .select("id, yapi_id, olay, kanal, baslik, durum, deneme_sayisi, hata_mesaji, planlanan_zaman")
        .order("planlanan_zaman", { ascending: false })
        .limit(50);
      if (yapiId) query = query.eq("yapi_id", yapiId);
      const { data, error } = await query;
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "bildirimYenidenDene": {
      const { data, error } = await adminClient.rpc("app_bildirim_yeniden_dene", {
        p_actor_uid: actorUid,
        p_bildirim_id: String(body.bildirimId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "smsKontorYukle": {
      const { data, error } = await adminClient.rpc("app_sms_kontor_yukle", {
        p_actor_uid: actorUid,
        p_organizasyon_id: String(body.organizasyonId ?? ""),
        p_adet: Number(body.adet ?? 0),
        p_aciklama: body.aciklama ? String(body.aciklama) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "mutabakatCozulduIsaretle": {
      const { data, error } = await adminClient.rpc("app_mutabakat_cozuldu_isaretle", {
        p_actor_uid: actorUid,
        p_uyari_id: String(body.uyariId ?? ""),
        p_cozum_notu: String(body.cozumNotu ?? "Manuel inceleme tamamlandı"),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "odemeNiyetiDurumKontrolCron": {
      const { data, error } = await adminClient.rpc("app_odeme_niyeti_durum_kontrol_cron");
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "bildirimKuyruguIsle": {
      const { data, error } = await adminClient.rpc("app_bildirim_kuyrugu_isle_cron", {
        p_limit: body.limit != null ? Number(body.limit) : 50,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "bildirimWebhookIsle": {
      const { data, error } = await adminClient.rpc("app_bildirim_webhook_isle", {
        p_actor_uid: actorUid,
        p_kanal: String(body.kanal ?? "eposta"),
        p_hedef_adres: String(body.hedefAdres ?? ""),
        p_olay: String(body.olay ?? "hardBounce"),
        p_bildirim_id: body.bildirimId ? String(body.bildirimId) : null,
        p_aciklama: body.aciklama ? String(body.aciklama) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "iysSenderAyarKaydet": {
      const { data, error } = await adminClient.rpc("app_iys_sender_ayar_kaydet", {
        p_actor_uid: actorUid,
        p_organizasyon_id: String(body.organizasyonId ?? ""),
        p_sms_sender_id: String(body.smsSenderId ?? ""),
        p_iys_aktif_mi: body.iysAktifMi === true,
        p_eposta_gonderici: body.epostaGonderici ? String(body.epostaGonderici) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "iysSenderAyarGetir": {
      const orgId = String(body.organizasyonId ?? "");
      const { data, error } = await adminClient
        .from("bildirim_saglayici_ayarlari")
        .select("organizasyon_id, sms_sender_id, iys_aktif_mi, eposta_gonderici, guncellenme_tarihi")
        .eq("organizasyon_id", orgId)
        .maybeSingle();
      if (error) return mapRpcError(error.message, origin);
      return jsonOk({ ayar: data ?? null }, origin);
    }

    default:
      return null;
  }
}
