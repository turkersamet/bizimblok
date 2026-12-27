/// İzinli origin listesi (`ALLOWED_ORIGINS` env) ile CORS başlıkları üretir.
export function buildCorsHeaders(origin: string | null): HeadersInit {
  const allowedRaw = Deno.env.get("ALLOWED_ORIGINS") ?? "";
  const allowed = allowedRaw
    .split(",")
    .map((o) => o.trim())
    .filter((o) => o.length > 0);

  const allowOrigin =
    origin && (allowed.includes(origin) || allowed.length === 0)
      ? origin
      : allowed[0] ?? "";

  return {
    "Access-Control-Allow-Origin": allowOrigin,
    "Access-Control-Allow-Headers":
      "authorization, x-client-info, apikey, content-type, x-app-version",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
  };
}
