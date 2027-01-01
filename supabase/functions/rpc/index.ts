import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { createRemoteJWKSet, jwtVerify } from "https://deno.land/x/jose@v5.9.6/index.ts";
import { buildCorsHeaders } from "../_shared/cors.ts";
import { checkAppVersion, jsonError } from "../_shared/envelope.ts";
import { handle_faz2_otomasyon } from "./handlers/faz2_otomasyon.ts";
import { handle_faz3_hukuk } from "./handlers/faz3_hukuk.ts";
import { handle_faz4_moduller } from "./handlers/faz4_moduller.ts";
import { handle_finans } from "./handlers/finans.ts";
import { handle_kurulum_yapi } from "./handlers/kurulum_yapi.ts";
import { handle_paneller } from "./handlers/paneller.ts";
import { handle_sistem_hesap } from "./handlers/sistem_hesap.ts";
import type { RpcContext } from "./handlers/types.ts";

const FIREBASE_JWKS = createRemoteJWKSet(
  new URL("https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com"),
);

async function verifyFirebaseJwt(token: string, projectId: string): Promise<{ uid: string; kisiId: string | null }> {
  const { payload } = await jwtVerify(token, FIREBASE_JWKS, {
    issuer: `https://securetoken.google.com/${projectId}`,
    audience: projectId,
  });
  const uid = typeof payload.sub === "string" ? payload.sub : "";
  if (!uid) throw new Error("Missing sub claim");
  const kisiId = typeof payload.kisiId === "string" && payload.kisiId.length > 0
    ? payload.kisiId
    : null;
  return { uid, kisiId };
}

const HANDLERS = [
  handle_paneller,
  handle_kurulum_yapi,
  handle_finans,
  handle_faz2_otomasyon,
  handle_faz3_hukuk,
  handle_faz4_moduller,
  handle_sistem_hesap,
];

/// Tek girişli Edge Function yönlendiricisi:
/// `POST /functions/v1/rpc/{rpcAdi}` (`docs/05-api-contracts.md` ile birebir).
/// Alan modülleri: `./handlers/*.ts`
Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");

  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: buildCorsHeaders(origin) });
  }
  if (req.method !== "POST") {
    return jsonError("GECERSIZ_DURUM_GECISI", "Yalnızca POST desteklenir.", 405, origin);
  }

  const versionBlock = checkAppVersion(req, origin);
  if (versionBlock) return versionBlock;

  const url = new URL(req.url);
  const parts = url.pathname.split("/").filter((p) => p.length > 0);
  const rpcIdx = parts.lastIndexOf("rpc");
  const rpcAdi = rpcIdx >= 0 && rpcIdx + 1 < parts.length ? parts[rpcIdx + 1] : "";

  if (!rpcAdi) {
    return jsonError("KAYIT_BULUNAMADI", "RPC adı belirtilmedi.", 404, origin);
  }

  const authHeader = req.headers.get("authorization") ?? "";
  const token = authHeader.replace(/^Bearer\s+/i, "").trim();
  if (!token) {
    return jsonError("KIMLIK_DOGRULANMADI", "Oturum anahtarı eksik.", 401, origin);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const firebaseProjectId = Deno.env.get("FIREBASE_PROJECT_ID") ?? "bizimblok-37cc5";
  if (!supabaseUrl || !serviceRoleKey) {
    return jsonError("BAKIM_MODU", "Sunucu yapılandırması eksik.", 503, origin);
  }

  let actorUid = "";
  let kisiId: string | null = null;
  try {
    const verified = await verifyFirebaseJwt(token, firebaseProjectId);
    actorUid = verified.uid;
    kisiId = verified.kisiId;
  } catch (err) {
    console.error("JWT verification failed:", err);
    return jsonError("KIMLIK_DOGRULANMADI", "Geçersiz veya süresi dolmuş oturum.", 401, origin);
  }

  let body: Record<string, unknown>;
  try {
    body = (await req.json()) as Record<string, unknown>;
  } catch {
    return jsonError("DOSYA_GECERSIZ", "Geçersiz JSON gövdesi.", 400, origin);
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false },
  });

  const ctx: RpcContext = { rpcAdi, body, adminClient, actorUid, kisiId, origin };
  for (const handler of HANDLERS) {
    const res = await handler(ctx);
    if (res) return res;
  }

  return jsonError("KAYIT_BULUNAMADI", `Tanımsız RPC: ${rpcAdi}`, 404, origin);
});
