import type { RpcContext } from "./types.ts";
import { jsonError, jsonOk, mapRpcError } from "../../_shared/envelope.ts";
import {
  createV4SignedReadUrl,
  getFirebaseStorageBucket,
  isValidDekontPath,
  loadFirebaseServiceAccount,
  verifyObjectMagicBytes,
} from "../../_shared/firebase_storage.ts";

export async function handle_faz3_hukuk(ctx: RpcContext): Promise<Response | null> {
  const { rpcAdi, body, adminClient, actorUid, kisiId, origin } = ctx;
  switch (rpcAdi) {
    case "denetimKayitlariListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .maybeSingle();
      if (!yetki || yetki.yonetici_aktif_mi !== true) {
        return jsonError("YETKI_YOK", "Denetim kayıtlarını görüntüleme yetkiniz yok.", 403, origin);
      }
      const { data, error } = await adminClient
        .from("denetim_kayitlari")
        .select("id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yeni_ozet, olusturulma_tarihi")
        .eq("yapi_id", yapiId)
        .order("olusturulma_tarihi", { ascending: false })
        .limit(100);
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "donemKapatVeArsivle": {
      const { data, error } = await adminClient.rpc("app_donem_kapat_ve_arsivle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_uyari_onay_mi: body.uyariOnayMi === true,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "davalarListele": {
      const yapiId = body.yapiId ? String(body.yapiId) : null;
      let query = adminClient
        .from("davalar")
        .select(
          "id, yapi_id, bolum_id, dosya_no, mahkeme_adi, avukat_kisi_id, durum, hukuki_asama, dava_kategorisi, bagli_tahakkuk_idleri",
        )
        .limit(50);
      if (yapiId) {
        const { data: yetki } = await adminClient
          .from("yapi_yetkileri")
          .select("yonetici_aktif_mi")
          .eq("auth_uid", actorUid)
          .eq("yapi_id", yapiId)
          .maybeSingle();
        if (yetki && yetki.yonetici_aktif_mi === true) {
          query = query.eq("yapi_id", yapiId);
        } else {
          // Avukat veya dış vekil yalnızca kendisine atanan dosyaları görür
          const { data: uRow } = await adminClient
            .from("kullanicilar")
            .select("kisi_id")
            .eq("id", actorUid)
            .maybeSingle();
          if (!uRow?.kisi_id) return jsonOk({ items: [], nextCursor: null, hasMore: false }, origin);
          query = query.eq("yapi_id", yapiId).eq("avukat_kisi_id", String(uRow.kisi_id));
        }
      } else {
        const { data: uRow } = await adminClient.from("kullanicilar").select("kisi_id").eq("id", actorUid).maybeSingle();
        if (!uRow?.kisi_id) return jsonOk({ items: [], nextCursor: null, hasMore: false }, origin);
        query = query.eq("avukat_kisi_id", String(uRow.kisi_id));
      }
      const { data, error } = await query;
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "davaAcVeTahakkukBagla": {
      const { data, error } = await adminClient.rpc("app_dava_ac_ve_tahakkuk_bagla", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_bagli_tahakkuk_idleri: Array.isArray(body.bagliTahakkukIdleri) ? body.bagliTahakkukIdleri : [],
        p_dosya_no: body.dosyaNo ? String(body.dosyaNo) : null,
        p_mahkeme_adi: body.mahkemeAdi ? String(body.mahkemeAdi) : null,
        p_bolum_id: body.bolumId ? String(body.bolumId) : null,
        p_avukat_kisi_id: body.avukatKisiId ? String(body.avukatKisiId) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "davaDurumGuncelle": {
      const { data, error } = await adminClient.rpc("app_dava_durum_guncelle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_dava_id: String(body.davaId ?? ""),
        p_durum: String(body.durum ?? "icraTakibi"),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "devirTeslimListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data, error } = await adminClient
        .from("devir_teslim_tutanaklari")
        .select(
          "id, yapi_id, devreden_kullanici_id, devralan_kullanici_id, durum, " +
          "cuzdan_bakiyeleri_ozet_kurus, not_metni, itiraz_nedeni, olusturulma_tarihi",
        )
        .eq("yapi_id", yapiId)
        .order("olusturulma_tarihi", { ascending: false });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "devirTeslimOlustur": {
      const { data, error } = await adminClient.rpc("app_devir_teslim_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_devralan_kullanici_id: body.devralanKullaniciId ? String(body.devralanKullaniciId) : null,
        p_not_metni: body.notMetni ? String(body.notMetni) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "devirTeslimOnayla": {
      const { data, error } = await adminClient.rpc("app_devir_teslim_karar_ver", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tutanak_id: String(body.tutanakId ?? ""),
        p_onayla_mi: true,
        p_itiraz_nedeni: null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "devirTeslimItirazEt": {
      const { data, error } = await adminClient.rpc("app_devir_teslim_karar_ver", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tutanak_id: String(body.tutanakId ?? ""),
        p_onayla_mi: false,
        p_itiraz_nedeni: body.itirazNedeni ? String(body.itirazNedeni) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "eskiYoneticiDonemOzeti": {
      const { data, error } = await adminClient.rpc("app_eski_yonetici_donem_ozeti", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "eskiYoneticiFizikiTeslimKaydet": {
      const { data, error } = await adminClient.rpc("app_eski_yonetici_fiziki_teslim_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_teslim_kalemleri: Array.isArray(body.teslimKalemleri) ? body.teslimKalemleri : [],
        p_not: body.not ? String(body.not) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "eskiYoneticiBildirimKapat": {
      const { data, error } = await adminClient.rpc("app_eski_yonetici_bildirim_kapat", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "denetciOzetGetir": {
      const { data, error } = await adminClient.rpc("app_denetci_ozet_getir", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "denetciSupheliIslemler": {
      const { data, error } = await adminClient.rpc("app_denetci_supheli_islemler", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "denetciKararKaydet": {
      const { data, error } = await adminClient.rpc("app_denetci_karar_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_karar_tipi: String(body.kararTipi ?? "sartliIbra"),
        p_aciklama: String(body.aciklama ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "denetimSerhiEkle": {
      const { data, error } = await adminClient.rpc("app_denetim_serhi_ekle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_not_metni: String(body.notMetni ?? ""),
        p_hedef_koleksiyon: body.hedefKoleksiyon ? String(body.hedefKoleksiyon) : null,
        p_hedef_id: body.hedefId ? String(body.hedefId) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "denetimSerhleriListele": {
      const yapiId = String(body.yapiId ?? "");
      const { data, error } = await adminClient
        .from("denetim_serhleri")
        .select("id, yapi_id, not_metni, hedef_koleksiyon, hedef_id, olusturulma_tarihi")
        .eq("yapi_id", yapiId)
        .order("olusturulma_tarihi", { ascending: false });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "tedarikciIsleriListele": {
      const { data: uRow } = await adminClient.from("kullanicilar").select("kisi_id").eq("id", actorUid).maybeSingle();
      if (!uRow?.kisi_id) return jsonOk({ items: [], nextCursor: null, hasMore: false }, origin);
      const { data, error } = await adminClient
        .from("talepler")
        .select("id, yapi_id, baslik, aciklama, durum, olusturulma_tarihi")
        .eq("atanan_gorevli_id", String(uRow.kisi_id))
        .order("olusturulma_tarihi", { ascending: false });
      return error
        ? mapRpcError(error.message, origin)
        : jsonOk({ items: data ?? [], nextCursor: null, hasMore: false }, origin);
    }

    case "davaKapat": {
      const { data, error } = await adminClient.rpc("app_dava_kapat", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_dava_id: String(body.davaId ?? ""),
        p_durum: String(body.durum ?? "sonuclandi"),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "davayaTahakkukEkle": {
      const { data, error } = await adminClient.rpc("app_davaya_tahakkuk_ekle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_dava_id: String(body.davaId ?? ""),
        p_tahakkuk_id: String(body.tahakkukId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "avukatDavaOneriKararVer": {
      const { data, error } = await adminClient.rpc("app_avukat_dava_oneri_karar_ver", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_dava_id: String(body.davaId ?? ""),
        p_onayla_mi: body.onaylaMi === true,
        p_aciklama: body.aciklama ? String(body.aciklama) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "avukatDavaOzetGetir": {
      const { data, error } = await adminClient.rpc("app_avukat_dava_ozet_getir", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_dava_id: String(body.davaId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "denetciHareketGetir": {
      const { data, error } = await adminClient.rpc("app_denetci_hareket_getir", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "davaMasrafEkle": {
      const { data, error } = await adminClient.rpc("app_dava_masraf_ekle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_dava_id: String(body.davaId ?? ""),
        p_aciklama: String(body.aciklama ?? "Dava masrafı"),
        p_tutar_kurus: Number(body.tutarKurus ?? 0),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "davaMasrafKararVer": {
      const { data, error } = await adminClient.rpc("app_dava_masraf_karar_ver", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_masraf_id: String(body.masrafId ?? ""),
        p_onayla_mi: body.onaylaMi === true,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "davaMasraflariListele": {
      const yapiId = String(body.yapiId ?? "");
      const davaId = String(body.davaId ?? "");
      const { data: yetki } = await adminClient
        .from("yapi_yetkileri")
        .select("yonetici_aktif_mi")
        .eq("auth_uid", actorUid)
        .eq("yapi_id", yapiId)
        .eq("yonetici_aktif_mi", true)
        .maybeSingle();
      if (!yetki) {
        return jsonError("YETKI_YOK", "Dava masraflarını görüntüleme yetkiniz yok.", 403, origin);
      }
      const { data, error } = await adminClient
        .from("dava_masraflari")
        .select("id, dava_id, aciklama, tutar_kurus, durum, olusturulma_tarihi, karar_tarihi")
        .eq("yapi_id", yapiId)
        .eq("dava_id", davaId)
        .order("olusturulma_tarihi", { ascending: false });
      if (error) return mapRpcError(error.message, origin);
      return jsonOk({ items: data ?? [], nextCursor: null }, origin);
    }

    case "eskiYoneticiIbraPaketi": {
      const { data, error } = await adminClient.rpc("app_eski_yonetici_ibra_paketi", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_baslangic: String(body.baslangic ?? ""),
        p_bitis: String(body.bitis ?? new Date().toISOString()),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "eskiYoneticiTedarikciDekontDogrula": {
      const { data, error } = await adminClient.rpc("app_eski_yonetici_tedarikci_dekont_dogrula", {
        p_yapi_id: String(body.yapiId ?? ""),
        p_arama: String(body.arama ?? ""),
        p_baslangic: String(body.baslangic ?? ""),
        p_bitis: String(body.bitis ?? new Date().toISOString()),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk({ items: data ?? [] }, origin);
    }

    case "eskiYoneticiIletisimTemizleOnay": {
      const { data, error } = await adminClient.rpc("app_eski_yonetici_iletisim_temizle_onay", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_not: body.not ? String(body.not) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "denetciDonemDengeKontrol": {
      const { data, error } = await adminClient.rpc("app_denetci_donem_denge_kontrol", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "davaDurusmaEkle": {
      const { data, error } = await adminClient.rpc("app_dava_durusma_ekle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_dava_id: String(body.davaId ?? ""),
        p_tarih: String(body.tarih ?? ""),
        p_baslik: String(body.baslik ?? ""),
        p_not_metni: body.notMetni ? String(body.notMetni) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "avukatMuteselsilVeHissedarOzeti": {
      const { data, error } = await adminClient.rpc("app_avukat_muteselsil_ve_hissedar_ozeti", {
        p_yapi_id: String(body.yapiId ?? ""),
        p_bolum_id: String(body.bolumId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "avukatCokluSiteOzeti": {
      const { data, error } = await adminClient.rpc("app_avukat_coklu_site_ozeti", {
        p_actor_uid: actorUid,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "vekilTutanakDogrulamaOzeti": {
      const { data, error } = await adminClient.rpc("app_vekil_tutanak_dogrulama_ozeti", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "ozelHukukKaydiEkle": {
      const { data, error } = await adminClient.rpc("app_ozel_hukuk_kaydi_ekle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tur: String(body.tur ?? "mirasIntikal"),
        p_bolum_bilgisi: body.bolumBilgisi ? String(body.bolumBilgisi) : null,
        p_aciklama: String(body.aciklama ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "denetciUcTeklifKontrol": {
      const { data, error } = await adminClient.rpc("app_denetci_uc_teklif_kontrol", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "denetciDonemOzetRaporu": {
      const { data, error } = await adminClient.rpc("app_denetci_donem_ozet_raporu", {
        p_yapi_id: String(body.yapiId ?? ""),
        p_ay_sayisi: Number(body.aySayisi ?? 6),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "yapiTamVeriDisaAktar": {
      const { data, error } = await adminClient.rpc("app_yapi_tam_veri_disa_aktar", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "davaAsamaVeKategoriGuncelle": {
      const { data, error } = await adminClient.rpc("app_dava_asama_ve_kategori_guncelle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_dava_id: String(body.davaId ?? ""),
        p_hukuki_asama: body.hukukiAsama ? String(body.hukukiAsama) : null,
        p_dava_kategorisi: body.davaKategorisi ? String(body.davaKategorisi) : null,
        p_not: body.not ? String(body.not) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "avukatIkiZincirMasrafOzeti": {
      const { data, error } = await adminClient.rpc("app_avukat_iki_zincir_masraf_ozeti", {
        p_yapi_id: String(body.yapiId ?? ""),
        p_dava_id: String(body.davaId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "avukatHukukiGorusKaydet": {
      const { data, error } = await adminClient.rpc("app_avukat_hukuki_gorus_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tur: String(body.tur ?? "hukukiGorus"),
        p_aciklama: String(body.aciklama ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "avukatVekaletDurumOzeti": {
      const { data, error } = await adminClient.rpc("app_avukat_vekalet_durum_ozeti", {
        p_yapi_id: String(body.yapiId ?? ""),
        p_avukat_kisi_id: String(body.avukatKisiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    default:
      return null;
  }
}
