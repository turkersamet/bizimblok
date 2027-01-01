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

    case "genelKurulYeterSayiHesapla": {
      const { data, error } = await adminClient.rpc("app_genel_kurul_yeter_sayi_hesapla", {
        p_yapi_id: String(body.yapiId ?? ""),
        p_katilan_bolum_sayisi: Number(body.katilanBolumSayisi ?? 0),
        p_katilan_arsa_payi: Number(body.katilanArsaPayi ?? 0),
        p_en_yuksek_vekalet_sayisi: Number(body.enYuksekVekaletSayisi ?? 0),
        p_karar_turu: String(body.kararTuru ?? "basit"),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "vekaletKaydet": {
      const { data, error } = await adminClient.rpc("app_vekalet_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_malik_adi: String(body.malikAdi ?? ""),
        p_vekil_adi: String(body.vekilAdi ?? ""),
        p_bolum_bilgisi: body.bolumBilgisi ? String(body.bolumBilgisi) : null,
        p_oy_talimati: body.oyTalimati ? String(body.oyTalimati) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "personelGorevKaydet": {
      const { data, error } = await adminClient.rpc("app_personel_gorev_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_gorev_alani: String(body.gorevAlani ?? "kapici"),
        p_baslik: String(body.baslik ?? ""),
        p_oncelik: String(body.oncelik ?? "normal"),
        p_aciklama: body.aciklama ? String(body.aciklama) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tedarikciIsEmriOlustur": {
      const { data, error } = await adminClient.rpc("app_tedarikci_is_emri_olustur", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tedarikci_adi: String(body.tedarikciAdi ?? ""),
        p_baslik: String(body.baslik ?? ""),
        p_tutar_kurus: Number(body.tutarKurus ?? 0),
        p_servis_notu: body.servisNotu ? String(body.servisNotu) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "sakinBorcuYokturKontrol": {
      const { data, error } = await adminClient.rpc("app_sakin_borcu_yoktur_kontrol", {
        p_yapi_id: String(body.yapiId ?? ""),
        p_hedef_id: String(body.hedefId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "personelGorevleriListele": {
      const { data, error } = await adminClient.rpc("app_personel_gorevleri_listele", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk({ items: data ?? [] }, origin);
    }

    case "personelGorevDurumGuncelle": {
      const { data, error } = await adminClient.rpc("app_personel_gorev_durum_guncelle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_gorev_id: String(body.gorevId ?? ""),
        p_durum: String(body.durum ?? "islemde"),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tedarikciIsEmirleriListele": {
      const { data, error } = await adminClient.rpc("app_tedarikci_is_emirleri_listele", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk({ items: data ?? [] }, origin);
    }

    case "tedarikciIsEmriDurumGuncelle": {
      const { data, error } = await adminClient.rpc("app_tedarikci_is_emri_durum_guncelle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_is_emri_id: String(body.isEmriId ?? ""),
        p_durum: String(body.durum ?? "kabulEdildi"),
        p_servis_notu: body.servisNotu ? String(body.servisNotu) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "davaDurusmalarListele": {
      const { data, error } = await adminClient.rpc("app_dava_durusmalar_listele", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk({ items: data ?? [] }, origin);
    }

    case "vekaletlerListele": {
      const { data, error } = await adminClient.rpc("app_vekaletler_listele", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk({ items: data ?? [] }, origin);
    }

    case "vekaletIptalEt": {
      const { data, error } = await adminClient.rpc("app_vekalet_iptal_et", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_vekalet_id: String(body.vekaletId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "hayatiBilgilerListele": {
      const { data, error } = await adminClient.rpc("app_hayati_bilgiler_listele", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk({ items: data ?? [] }, origin);
    }

    case "tasinmaTalepleriListele": {
      const { data, error } = await adminClient.rpc("app_tasinma_talepleri_listele", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk({ items: data ?? [] }, origin);
    }

    case "tasinmaDurumGuncelle": {
      const { data, error } = await adminClient.rpc("app_tasinma_durum_guncelle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_talep_id: String(body.talepId ?? ""),
        p_durum: String(body.durum ?? "onaylandi"),
        p_hasar_notu: body.hasarNotu ? String(body.hasarNotu) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "ortakAlanKurallariListele": {
      const { data, error } = await adminClient.rpc("app_ortak_alan_kurallari_listele", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk({ items: data ?? [] }, origin);
    }

    case "ortakAlanBakimDegistir": {
      const { data, error } = await adminClient.rpc("app_ortak_alan_bakim_degistir", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_kural_id: String(body.kuralId ?? ""),
        p_bakimda_kapali_mi: body.bakimdaKapaliMi === true,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "malikCokluBolumOzeti": {
      const { data, error } = await adminClient.rpc("app_malik_coklu_bolum_ozeti", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "malikKiraciBorcunuOde": {
      const { data, error } = await adminClient.rpc("app_malik_kiraci_borcunu_ode", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_tahakkuk_id: String(body.tahakkukId ?? ""),
        p_not: body.not ? String(body.not) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "sakinTuketimKirilimi": {
      const { data, error } = await adminClient.rpc("app_sakin_tuketim_kirilimi", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "sakinRezervasyonOncelikKontrol": {
      const { data, error } = await adminClient.rpc("app_sakin_rezervasyon_oncelik_kontrol", {
        p_yapi_id: String(body.yapiId ?? ""),
        p_bolum_id: String(body.bolumId ?? ""),
        p_rol_tipi: String(body.rolTipi ?? "malik"),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "sakinDonemMakbuzlariListele": {
      const { data, error } = await adminClient.rpc("app_sakin_donem_makbuzlari_listele", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk({ items: data ?? [] }, origin);
    }

    case "personelVardiyaDevirKaydet": {
      const { data, error } = await adminClient.rpc("app_personel_vardiya_devir_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_devreden_adi: String(body.devredenAdi ?? ""),
        p_devralan_adi: body.devralanAdi ? String(body.devralanAdi) : null,
        p_acik_olaylar: body.acikOlaylar ? String(body.acikOlaylar) : null,
        p_emanet_ozeti: body.emanetOzeti ? String(body.emanetOzeti) : null,
        p_arizali_ekipman: body.arizaliEkipman ? String(body.arizaliEkipman) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "kargoEmanetKaydet": {
      const { data, error } = await adminClient.rpc("app_kargo_emanet_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_hedef_daire: String(body.hedefDaire ?? ""),
        p_tur: String(body.tur ?? "kargo"),
        p_aciklama: String(body.aciklama ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "teknikOlcumKaydet": {
      const { data, error } = await adminClient.rpc("app_teknik_olcum_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_alan: String(body.alan ?? ""),
        p_olcum_tipi: String(body.olcumTipi ?? ""),
        p_deger: String(body.deger ?? ""),
        p_not_metni: body.notMetni ? String(body.notMetni) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "temizlikStokBildir": {
      const { data, error } = await adminClient.rpc("app_temizlik_stok_bildir", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_malzeme_adi: String(body.malzemeAdi ?? ""),
        p_miktar_notu: body.miktarNotu ? String(body.miktarNotu) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tedarikciCariEkstre": {
      const { data, error } = await adminClient.rpc("app_tedarikci_cari_ekstre", {
        p_yapi_id: String(body.yapiId ?? ""),
        p_firma_adi: String(body.firmaAdi ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tedarikciHatirlatmaGonder": {
      const { data, error } = await adminClient.rpc("app_tedarikci_hatirlatma_gonder", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_firma_adi: String(body.firmaAdi ?? ""),
        p_not: body.not ? String(body.not) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tedarikciSozlesmeleriListele": {
      const { data, error } = await adminClient.rpc("app_tedarikci_sozlesmeleri_listele", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk({ items: data ?? [] }, origin);
    }

    case "bolumHisseVeMuafiyetOzeti": {
      const { data, error } = await adminClient.rpc("app_bolum_hisse_ve_muafiyet_ozeti", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk({ items: data ?? [] }, origin);
    }

    case "sakinYaklasanVadeler": {
      const { data, error } = await adminClient.rpc("app_sakin_yaklasan_vadeler", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "avukatIcraMutabakatKaydet": {
      const { data, error } = await adminClient.rpc("app_avukat_icra_mutabakat_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_dava_id: String(body.davaId ?? ""),
        p_tutar_kurus: Number(body.tutarKurus ?? 0),
        p_aciklama: body.aciklama ? String(body.aciklama) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tedarikciEkIsTeklifSun": {
      const { data, error } = await adminClient.rpc("app_tedarikci_ek_is_teklif_sun", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_is_emri_id: String(body.isEmriId ?? ""),
        p_ek_tutar_kurus: Number(body.ekTutarKurus ?? 0),
        p_gerekce: String(body.gerekce ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "guvenlikOnayliMisafirKaydet": {
      const { data, error } = await adminClient.rpc("app_guvenlik_onayli_misafir_kaydet", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_daire: String(body.daire ?? ""),
        p_misafir_adi: String(body.misafirAdi ?? ""),
        p_plaka: body.plaka ? String(body.plaka) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "vekilOySerhOzeti": {
      const { data, error } = await adminClient.rpc("app_vekil_oy_serh_ozeti", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tedarikciIsEmriDetayGuncelle": {
      const { data, error } = await adminClient.rpc("app_tedarikci_is_emri_detay_guncelle", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
        p_is_emri_id: String(body.isEmriId ?? ""),
        p_konum_detay: body.konumDetay ? String(body.konumDetay) : null,
        p_iletisim_kisi: body.iletisimKisi ? String(body.iletisimKisi) : null,
        p_fotograf_url: body.fotografUrl ? String(body.fotografUrl) : null,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tedarikciGizlilikKontrol": {
      const { data, error } = await adminClient.rpc("app_tedarikci_gizlilik_kontrol", {
        p_actor_uid: actorUid,
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tedarikciCokluSitePaneli": {
      const { data, error } = await adminClient.rpc("app_tedarikci_coklu_site_paneli", {
        p_actor_uid: actorUid,
        p_firma_adi: String(body.firmaAdi ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk({ items: data ?? [] }, origin);
    }

    case "vekilGundemVeHazirunOzeti": {
      const { data, error } = await adminClient.rpc("app_vekil_gundem_ve_hazirun_ozeti", {
        p_yapi_id: String(body.yapiId ?? ""),
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    default:
      return null;
  }
}
