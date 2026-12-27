import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";

export interface RpcContext {
  rpcAdi: string;
  body: Record<string, unknown>;
  adminClient: SupabaseClient;
  actorUid: string;
  kisiId: string | null;
  origin: string | null;
}
