import { buildCorsHeaders } from "./cors.ts";

export function jsonOk(
  data: Record<string, unknown>,
  origin: string | null,
  status = 200,
): Response {
  return new Response(JSON.stringify({ ok: true, ...data }), {
    status,
    headers: {
      ...buildCorsHeaders(origin),
      "Content-Type": "application/json; charset=utf-8",
    },
  });
}

export function jsonError(
  code: string,
  message: string,
  status: number,
  origin: string | null,
  details: Record<string, unknown> = {},
  requestId: string = crypto.randomUUID(),
): Response {
  return new Response(
    JSON.stringify({
      ok: false,
      code,
      message,
      requestId,
      details,
    }),
    {
      status,
      headers: {
        ...buildCorsHeaders(origin),
        "Content-Type": "application/json; charset=utf-8",
      },
    },
  );
}

function compareSemver(a: string, b: string): number {
  const parse = (v: string) =>
    v.split(/[-+]/)[0]
      .trim()
      .split(".")
      .slice(0, 3)
      .map((p) => Number.parseInt(p, 10) || 0);
  const pa = parse(a);
  const pb = parse(b);
  for (let i = 0; i < 3; i++) {
    const diff = (pa[i] ?? 0) - (pb[i] ?? 0);
    if (diff !== 0) return diff;
  }
  return 0;
}

/// `X-App-Version` başlığı `MIN_SUPPORTED_VERSION` altındaysa `426` yanıtı döner.
export function checkAppVersion(
  req: Request,
  origin: string | null,
): Response | null {
  const minVersion = Deno.env.get("MIN_SUPPORTED_VERSION") ?? "1.0.0";
  const clientVersion = req.headers.get("x-app-version") ?? "1.0.0";
  if (compareSemver(clientVersion, minVersion) < 0) {
    return jsonError(
      "GUNCELLEME_GEREKLI",
      "Devam etmek için uygulamayı güncelleyin.",
      426,
      origin,
      { minSupportedVersion: minVersion, clientVersion },
    );
  }
  return null;
}

/// PostgreSQL RPC hata mesajını standart HTTP durum kodu ve zarfa eşler.
/// `requestId` ile sunucu logları istemcideki `(Ref: ...)` ile birebir eşleşir.
export function mapRpcError(errorMessage: string, origin: string | null): Response {
  const requestId = crypto.randomUUID();
  const [rawCode] = errorMessage.split(":", 1);
  const code = (rawCode ?? "").trim();

  const statusMap: Record<string, number> = {
    KIMLIK_DOGRULANMADI: 401,
    YETKI_YOK: 403,
    KAYIT_BULUNAMADI: 404,
    DOSYA_GECERSIZ: 400,
    IDEMPOTENCY_CAKISMA: 409,
    GECERSIZ_DURUM_GECISI: 409,
    DONEM_KAPATILMADI: 409,
    DONEM_KAPALI: 409,
    YETERSIZ_BAKIYE: 409,
    KOTA_ASILDI: 409,
    REPLAY_LIMIT_ASILDI: 409,
    AVANS_DEVRE_DISI: 422,
    TUTAR_UYUSMAZLIGI: 422,
    EKSIK_SAYAC_OKUMASI: 422,
    RATE_LIMIT_ASILDI: 429,
    BAKIM_MODU: 503,
  };

  const status = statusMap[code] ?? 500;
  const resolvedCode = status === 500 ? "BILINMEYEN_HATA" : code;
  console.error("[RPC_ERROR]", JSON.stringify({ requestId, code: resolvedCode, status, errorMessage }));

  const isProd = (Deno.env.get("APP_ENV") ?? "dev") === "prod";
  const clientMessage = status === 500 && isProd
    ? "Beklenmeyen bir sunucu hatası oluştu."
    : errorMessage;

  return jsonError(resolvedCode, clientMessage, status, origin, {}, requestId);
}
