import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";

export interface RpcContext {
  rpcAdi: string;
  body: Record<string, unknown>;
  adminClient: SupabaseClient;
  actorUid: string;
  kisiId: string | null;
  origin: string | null;
}

/// Seçili yapı + kullanıcının yetkili olduğu (Harici Yönetim OLMAYAN) alt birimlerin ID listesini döner.
export async function resolveRollupYapiIdleri(
  adminClient: SupabaseClient,
  actorUid: string,
  yapiId: string,
  requireYonetici = false,
): Promise<string[]> {
  if (!yapiId) return [];
  const { data: altYapilar } = await adminClient
    .from("yapilar")
    .select("id, ayarlar")
    .eq("ust_yapi_id", yapiId)
    .eq("aktif_mi", true);

  const adayIdler = (altYapilar ?? [])
    .filter((y: Record<string, unknown>) => {
      const ayarlar = (y.ayarlar as Record<string, unknown> | null) ?? {};
      return ayarlar.hariciYonetim !== true;
    })
    .map((y: Record<string, unknown>) => String(y.id));

  if (adayIdler.length === 0) return [yapiId];

  const { data: sis } = await adminClient
    .from("sistem_yoneticileri")
    .select("auth_uid")
    .eq("auth_uid", actorUid)
    .eq("aktif_mi", true)
    .maybeSingle();
  if (sis) {
    return [yapiId, ...adayIdler];
  }

  let q = adminClient
    .from("yapi_yetkileri")
    .select("yapi_id")
    .eq("auth_uid", actorUid)
    .in("yapi_id", adayIdler);
  if (requireYonetici) {
    q = q.eq("yonetici_aktif_mi", true);
  }
  const { data: yetkiler } = await q;
  const yetkiliAlt = (yetkiler ?? []).map((r: { yapi_id: string }) => String(r.yapi_id));
  return [yapiId, ...yetkiliAlt];
}
