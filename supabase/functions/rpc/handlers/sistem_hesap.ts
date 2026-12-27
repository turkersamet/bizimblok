import type { RpcContext } from "./types.ts";
import { jsonError, jsonOk, mapRpcError } from "../../_shared/envelope.ts";
import {
  createV4SignedReadUrl,
  getFirebaseStorageBucket,
  isValidDekontPath,
  loadFirebaseServiceAccount,
  verifyObjectMagicBytes,
} from "../../_shared/firebase_storage.ts";

export async function handle_sistem_hesap(ctx: RpcContext): Promise<Response | null> {
  const { rpcAdi, body, adminClient, actorUid, kisiId, origin } = ctx;
  switch (rpcAdi) {
    case "profilGetir": {
      const { data: userRow, error: uErr } = await adminClient
        .from("kullanicilar")
        .select("id, kisi_id, ana_tanimlayici, durum, kisiler(id, adi, birincil_iletisim)")
        .eq("id", actorUid)
        .maybeSingle();
      if (uErr) {
        console.error("profilGetir error:", uErr);
        return mapRpcError(uErr.message, origin);
      }
      if (!userRow) {
        return jsonError("KAYIT_BULUNAMADI", "Kullanıcı profili bulunamadı.", 404, origin);
      }
      const k = (userRow.kisiler as Record<string, unknown> | null) ?? {};
      const anaTanim = typeof userRow.ana_tanimlayici === "string" ? userRow.ana_tanimlayici : null;
      const isEmail = anaTanim != null && anaTanim.includes("@");
      return jsonOk(
        {
          ok: true,
          uid: String(userRow.id),
          kisiId: userRow.kisi_id ? String(userRow.kisi_id) : null,
          adi: String(k.adi ?? "Yönetici"),
          birincilIletisim: (k.birincil_iletisim as string | null) ?? (!isEmail ? anaTanim : null),
          eposta: isEmail ? anaTanim : null,
        },
        origin,
      );
    }

    case "profilGuncelle": {
      const { data, error } = await adminClient.rpc("app_profil_guncelle", {
        p_actor_uid: actorUid,
        p_adi: String(body.adi ?? ""),
        p_birincil_iletisim: body.birincilIletisim ? String(body.birincilIletisim) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "kararOlustur": {
      const { data, error } = await adminClient.rpc("app_karar_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tur: String(body.tur ?? "yonetimKurulu"),
        p_karar_no: String(body.kararNo ?? ""),
        p_baslik: String(body.baslik ?? ""),
        p_ozet: String(body.ozet ?? ""),
        p_karar_tarihi: body.kararTarihi ? String(body.kararTarihi) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "kararlarListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("auth_uid")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki) return jsonError("YETKI_YOK", "Kararları görüntüleme yetkiniz yok.", 403, origin);
      const { data, error } = await adminClient
        .from("kararlar")
        .select("id, yapi_id, tur, karar_no, baslik, ozet, karar_tarihi, olusturulma_tarihi")
        .eq("yapi_id", yapiId)
        .order("karar_tarihi", { ascending: false });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "duyuruOlustur": {
      const { data, error } = await adminClient.rpc("app_duyuru_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_baslik: String(body.baslik ?? ""),
        p_icerik: String(body.icerik ?? ""),
        p_karar_id: body.kararId ? String(body.kararId) : null,
        p_gecerlilik_bitisi: body.gecerlilikBitisi ? String(body.gecerlilikBitisi) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "duyurularListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("auth_uid")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki) return jsonError("YETKI_YOK", "Duyuruları görüntüleme yetkiniz yok.", 403, origin);
      const { data, error } = await adminClient
        .from("duyurular")
        .select("id, yapi_id, baslik, icerik, karar_id, yayin_tarihi, gecerlilik_bitisi")
        .eq("yapi_id", yapiId)
        .order("yayin_tarihi", { ascending: false });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "belgeOlustur": {
      const { data, error } = await adminClient.rpc("app_belge_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tur: String(body.tur ?? "diger"),
        p_baslik: String(body.baslik ?? ""),
        p_dosya_path: String(body.dosyaPath ?? ""),
        p_aciklama: body.aciklama ? String(body.aciklama) : null,
        p_son_gecerlilik_tarihi: body.sonGecerlilikTarihi ? String(body.sonGecerlilikTarihi) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "belgelerListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("auth_uid")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki) return jsonError("YETKI_YOK", "Belgeleri görüntüleme yetkiniz yok.", 403, origin);
      const { data, error } = await adminClient
        .from("belgeler")
        .select("id, yapi_id, tur, baslik, aciklama, dosya_path, son_gecerlilik_tarihi, olusturulma_tarihi")
        .eq("yapi_id", yapiId)
        .order("olusturulma_tarihi", { ascending: false });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "talepOlustur": {
      const { data, error } = await adminClient.rpc("app_talep_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_baslik: String(body.baslik ?? ""),
        p_aciklama: String(body.aciklama ?? ""),
        p_kategori: String(body.kategori ?? "ariza"),
        p_oncelik: String(body.oncelik ?? "normal"),
        p_bolum_id: body.bolumId ? String(body.bolumId) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "talepDurumGuncelle": {
      const { data, error } = await adminClient.rpc("app_talep_durum_guncelle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_talep_id: String(body.talepId ?? ""),
        p_durum: String(body.durum ?? "inceleniyor"),
        p_yanit_metni: body.yanitMetni ? String(body.yanitMetni) : null,
        p_mazeret_notu: body.mazeretNotu ? String(body.mazeretNotu) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "taleplerListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("auth_uid")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki) return jsonError("YETKI_YOK", "Talepleri görüntüleme yetkiniz yok.", 403, origin);
      const { data, error } = await adminClient
        .from("talepler")
        .select(
          "id, yapi_id, bolum_id, baslik, aciklama, kategori, oncelik, durum, " +
          "yanit_metni, olusturulma_tarihi",
        )
        .eq("yapi_id", yapiId)
        .order("olusturulma_tarihi", { ascending: false });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "yasalRaporOlustur": {
      const yapiId = String(body.yapiId ?? "");
      const raporTipi = String(body.raporTipi ?? "kmkIsletmeDefteri");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki || yetki.yonetici_aktif_mi !== true) {
        return jsonError("YETKI_YOK", "Yasal rapor oluşturma yetkiniz yok.", 403, origin);
      }

      const [{ data: yapi }, { data: cuzdanlar }, { data: tahakkuklar }, { data: tahsilatlar }] =
        await Promise.all([
          adminClient.from("yapilar").select("id, ad, vergi_no").eq("id", yapiId).maybeSingle(),
          adminClient
            .from("cuzdanlar")
            .select("id, gorunen_ad, tip, guncel_bakiye_kurus")
            .eq("yapi_id", yapiId)
            .neq("tip", "genel"),
          adminClient
            .from("tahakkuklar")
            .select("id, kategori, aciklama, tutar_kurus, guncel_bakiye_kurus, fon_turu, zamani, ters_kayit_mi")
            .eq("yapi_id", yapiId)
            .order("zamani", { ascending: true })
            .limit(500),
          adminClient
            .from("tahsilatlar")
            .select("id, tutar_kurus, yontem, aciklama, kaynak_cuzdan_adi, hedef_cuzdan_adi, zamani, ters_kayit_mi")
            .eq("yapi_id", yapiId)
            .order("zamani", { ascending: true })
            .limit(500),
        ]);

      const kasaToplamKurus = (cuzdanlar ?? [])
        .filter((c: Record<string, unknown>) => c.tip === "banka" || c.tip === "nakit")
        .reduce((s: number, c: Record<string, unknown>) => s + Number(c.guncel_bakiye_kurus ?? 0), 0);
      const tahakkukToplamKurus = (tahakkuklar ?? []).reduce(
        (s: number, t: Record<string, unknown>) => s + Number(t.tutar_kurus ?? 0),
        0,
      );
      const tahsilatToplamKurus = (tahsilatlar ?? []).reduce(
        (s: number, t: Record<string, unknown>) => s + Number(t.tutar_kurus ?? 0),
        0,
      );

      // Formula Injection nötralizasyonu (`=`, `+`, `-`, `@` öneklerine tek tırnak)
      const csvCell = (val: unknown): string => {
        const s = String(val ?? "").replace(/"/g, '""');
        const safe = /^[=+\-@\t\r]/.test(s) ? `'${s}` : s;
        return `"${safe}"`;
      };

      const csvLines = ["Tarih,Tur,Kategori,Aciklama,TutarTL"];
      for (const t of tahakkuklar ?? []) {
        csvLines.push([
          csvCell(t.zamani),
          csvCell("Tahakkuk"),
          csvCell(t.kategori),
          csvCell(t.aciklama),
          csvCell((Number(t.tutar_kurus ?? 0) / 100).toFixed(2)),
        ].join(","));
      }
      for (const t of tahsilatlar ?? []) {
        csvLines.push([
          csvCell(t.zamani),
          csvCell("Tahsilat"),
          csvCell(t.yontem),
          csvCell(t.aciklama),
          csvCell((Number(t.tutar_kurus ?? 0) / 100).toFixed(2)),
        ].join(","));
      }

      const rawDigest = new TextEncoder().encode(
        `${yapiId}|${raporTipi}|${kasaToplamKurus}|${tahakkukToplamKurus}|${tahsilatToplamKurus}`,
      );
      const hashBuf = await crypto.subtle.digest("SHA-256", rawDigest);
      const dogrulamaKodu = Array.from(new Uint8Array(hashBuf))
        .slice(0, 6)
        .map((b) => b.toString(16).padStart(2, "0"))
        .join("")
        .toUpperCase();

      const raporId = `rp_${crypto.randomUUID()}`;
      const nowIso = new Date().toISOString();
      const expiresIso = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000).toISOString();
      await adminClient.from("rapor_isleri").insert({
        id: raporId,
        yapi_id: yapiId,
        olusturan_kullanici_id: actorUid,
        rapor_tipi: raporTipi,
        format: "pdf",
        durum: "tamamlandi",
        dosya_path: `qr:${dogrulamaKodu}`,
        tamamlanma_tarihi: nowIso,
        expires_at: expiresIso,
      });

      return jsonOk(
        {
          ok: true,
          raporId,
          raporTipi,
          yapiAdi: yapi?.ad ?? "Yapı",
          vergiNo: yapi?.vergi_no ?? null,
          uretilmeTarihi: nowIso,
          dogrulamaKodu,
          ozet: {
            kasaToplamKurus,
            tahakkukToplamKurus,
            tahsilatToplamKurus,
            tahakkukAdet: (tahakkuklar ?? []).length,
            tahsilatAdet: (tahsilatlar ?? []).length,
          },
          csv: csvLines.join("\n"),
        },
        origin,
      );
    }

    case "raporGecmisiListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki || yetki.yonetici_aktif_mi !== true) {
        return jsonError("YETKI_YOK", "Geçmiş raporları görüntüleme yetkiniz yok.", 403, origin);
      }
      const { data, error } = await adminClient
        .from("rapor_isleri")
        .select("id, rapor_tipi, format, durum, dosya_path, olusturulma_tarihi, expires_at")
        .eq("yapi_id", yapiId)
        .order("olusturulma_tarihi", { ascending: false })
        .limit(30);
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "kvkkVeriDisaAktar": {
      const { data, error } = await adminClient.rpc("app_kvkk_veri_disa_aktar", {
        p_actor_uid: actorUid,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "kvkkVeriSilmeIsle": {
      const { data, error } = await adminClient.rpc("app_kvkk_veri_silme_isle", {
        p_actor_uid: actorUid,
        p_gerekce: body.gerekce ? String(body.gerekce) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "kvkkTalepleriListele": {
      const { data, error } = await adminClient
        .from("kvkk_talepleri")
        .select("id, tip, durum, hukuki_saklama, gerekce, olusturulma_tarihi, tamamlanma_tarihi")
        .eq("auth_uid", actorUid)
        .order("olusturulma_tarihi", { ascending: false });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "organizasyonlarListele": {
      const { data: yetkiler } = await adminClient
        .from("organizasyon_yetkileri")
        .select("organizasyon_id")
        .eq("auth_uid", actorUid);
      const ids = (yetkiler ?? []).map((r: Record<string, unknown>) => String(r.organizasyon_id));
      if (ids.length === 0) return jsonOk({ items: [], nextCursor: null, hasMore: false }, origin);
      const { data, error } = await adminClient
        .from("organizasyonlar")
        .select(
          "id, ad, vergi_dairesi, vergi_numarasi, paket_kodu, max_yapi_sayisi, " +
          "max_bolum_sayisi, abonelik_bitis_tarihi, aktif_mi",
        )
        .in("id", ids)
        .order("olusturulma_tarihi", { ascending: false });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "organizasyonOlustur": {
      const { data, error } = await adminClient.rpc("app_organizasyon_olustur", {
        p_actor_uid: actorUid,
        p_ad: String(body.ad ?? ""),
        p_vergi_dairesi: String(body.vergiDairesi ?? ""),
        p_vergi_numarasi: String(body.vergiNumarasi ?? ""),
        p_paket_kodu: String(body.paketKodu ?? "standart"),
        p_max_yapi_sayisi: Number(body.maxYapiSayisi ?? 10),
        p_max_bolum_sayisi: Number(body.maxBolumSayisi ?? 500),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "abonelikUzat": {
      const { data, error } = await adminClient.rpc("app_abonelik_uzat", {
        p_actor_uid: actorUid,
        p_organizasyon_id: String(body.organizasyonId ?? ""),
        p_gun_sayisi: Number(body.gunSayisi ?? 365),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "isletmeProjesiKaydet": {
      const { data, error } = await adminClient.rpc("app_isletme_projesi_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_donem_baslangici: String(body.donemBaslangici ?? ""),
        p_donem_bitisi: String(body.donemBitisi ?? ""),
        p_faiz_orani: Number(body.faizOrani ?? 5.0),
        p_aidat_gunu: Number(body.aidatGunu ?? 1),
        p_son_odeme_musadesi: Number(body.sonOdemeMusadesi ?? 5),
        p_detaylar: body.detaylar ? String(body.detaylar) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "topluBorclandirmaOlustur": {
      const { data, error } = await adminClient.rpc("app_toplu_borclandirma_olustur", {
        p_idempotency_key: String(body.idempotencyKey ?? ""),
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_toplam_tutar_kurus: Number(body.toplamTutarKurus ?? 0),
        p_kategori_kodu: String(body.kategoriKodu ?? "aidat"),
        p_aciklama: String(body.aciklama ?? "Toplu Borçlandırma"),
        p_son_odeme: body.sonOdeme ? String(body.sonOdeme) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "blokOlustur": {
      const { data, error } = await adminClient.rpc("app_blok_olustur", {
        p_actor_uid: actorUid,
        p_ust_yapi_id: String(body.ustYapiId ?? body.yapiId ?? ""),
        p_ad: String(body.ad ?? ""),
        p_arsa_alani: Number(body.arsaAlani ?? 500),
        p_harici_yonetim_mi: body.hariciYonetimMi === true,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "blokOzet": {
      const { data, error } = await adminClient.rpc("app_blok_ozet_getir", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "blokNotuEkle": {
      const { data, error } = await adminClient.rpc("app_blok_notu_ekle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_not_metni: String(body.notMetni ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "cihazKaydet": {
      const { data, error } = await adminClient.rpc("app_cihaz_kaydet", {
        p_actor_uid: actorUid,
        p_cihaz_id: String(body.cihazId ?? ""),
        p_fcm_token: String(body.fcmToken ?? ""),
        p_platform: String(body.platform ?? "web"),
        p_cihaz_modeli: body.cihazModeli ? String(body.cihazModeli) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tumCihazlardanCikisYap": {
      const { data, error } = await adminClient.rpc("app_tum_cihazlardan_cikis_yap", {
        p_actor_uid: actorUid,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "abonelikYenilemeTalepEt": {
      const { data, error } = await adminClient.rpc("app_abonelik_yenileme_talep_et", {
        p_actor_uid: actorUid,
        p_organizasyon_id: String(body.organizasyonId ?? ""),
        p_aciklama: body.aciklama ? String(body.aciklama) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "asenkronRaporTalepEt": {
      const { data, error } = await adminClient.rpc("app_asenkron_rapor_talep_et", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_rapor_tipi: String(body.raporTipi ?? "kmkIsletmeDefteri"),
        p_format: String(body.format ?? "pdf"),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "raporIsleriIsleCron": {
      const { data, error } = await adminClient.rpc("app_rapor_isleri_isle_cron", {
        p_limit: body.limit != null ? Number(body.limit) : 20,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    default:
      return null;
  }
}
