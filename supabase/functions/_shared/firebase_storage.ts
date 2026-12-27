// Bizim Blok — Firebase Storage (GCS) magic-byte doğrulama ve 15 dk V4 signed URL yardımcıları.
// Sıfır harici bağımlılık; Deno Web Crypto API kullanır (`docs/04-rbac-security.md`).

export interface FirebaseServiceAccount {
  client_email: string;
  private_key: string;
  project_id?: string;
}

const DEKONT_PATH_RE = /^dekontlar\/[a-zA-Z0-9_-]+\/[a-zA-Z0-9_-]+\/[a-zA-Z0-9_.-]+$/;

export function isValidDekontPath(path: string, yapiId: string): boolean {
  if (!path || path.includes("..") || !DEKONT_PATH_RE.test(path)) return false;
  return path.startsWith(`dekontlar/${yapiId}/`);
}

/// İlk 16 bayt imzasına göre izinli MIME türünü döndürür; geçersizse `null`.
export function detectMagicByteMime(bytes: Uint8Array): string | null {
  if (bytes.length < 4) return null;
  // PDF: %PDF (25 50 44 46)
  if (bytes[0] === 0x25 && bytes[1] === 0x50 && bytes[2] === 0x44 && bytes[3] === 0x46) {
    return "application/pdf";
  }
  // PNG: 89 50 4E 47
  if (bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4e && bytes[3] === 0x47) {
    return "image/png";
  }
  // JPEG: FF D8 FF
  if (bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return "image/jpeg";
  }
  // WEBP: RIFF....WEBP
  if (
    bytes.length >= 12 &&
    bytes[0] === 0x52 && bytes[1] === 0x49 && bytes[2] === 0x46 && bytes[3] === 0x46 &&
    bytes[8] === 0x57 && bytes[9] === 0x45 && bytes[10] === 0x42 && bytes[11] === 0x50
  ) {
    return "image/webp";
  }
  return null;
}

export function loadFirebaseServiceAccount(): FirebaseServiceAccount | null {
  const raw = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON") ?? "";
  if (!raw.trim()) return null;
  try {
    const parsed = JSON.parse(raw) as Partial<FirebaseServiceAccount>;
    if (typeof parsed.client_email === "string" && typeof parsed.private_key === "string") {
      return {
        client_email: parsed.client_email,
        private_key: parsed.private_key.replace(/\\n/g, "\n"),
        project_id: typeof parsed.project_id === "string" ? parsed.project_id : undefined,
      };
    }
  } catch {
    console.error("Invalid FIREBASE_SERVICE_ACCOUNT_JSON");
  }
  return null;
}

export function getFirebaseStorageBucket(projectId: string): string {
  const configured = Deno.env.get("FIREBASE_STORAGE_BUCKET") ?? "";
  return configured.trim() || `${projectId}.firebasestorage.app`;
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const body = pem
    .replace(/-----BEGIN [A-Z ]+-----/g, "")
    .replace(/-----END [A-Z ]+-----/g, "")
    .replace(/\s+/g, "");
  const binary = atob(body);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes.buffer;
}

function bytesToHex(bytes: Uint8Array): string {
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

function base64UrlEncode(input: Uint8Array | string): string {
  const bytes = typeof input === "string" ? new TextEncoder().encode(input) : input;
  let binary = "";
  for (let i = 0; i < bytes.length; i++) binary += String.fromCharCode(bytes[i]);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

async function importPrivateKey(pem: string): Promise<CryptoKey> {
  return await crypto.subtle.importKey(
    "pkcs8",
    pemToArrayBuffer(pem),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
}

let cachedAccessToken: { token: string; expMs: number } | null = null;

async function getGcsAccessToken(sa: FirebaseServiceAccount): Promise<string> {
  if (cachedAccessToken && cachedAccessToken.expMs > Date.now() + 60_000) {
    return cachedAccessToken.token;
  }
  const nowSec = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claim = base64UrlEncode(JSON.stringify({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/devstorage.read_only",
    aud: "https://oauth2.googleapis.com/token",
    iat: nowSec,
    exp: nowSec + 3600,
  }));
  const signingInput = `${header}.${claim}`;
  const key = await importPrivateKey(sa.private_key);
  const sig = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(signingInput),
  );
  const assertion = `${signingInput}.${base64UrlEncode(new Uint8Array(sig))}`;
  const resp = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: `grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer&assertion=${assertion}`,
  });
  if (!resp.ok) {
    throw new Error(`OAuth token error: ${resp.status}`);
  }
  const data = (await resp.json()) as { access_token: string; expires_in?: number };
  cachedAccessToken = {
    token: data.access_token,
    expMs: Date.now() + ((data.expires_in ?? 3600) * 1000),
  };
  return data.access_token;
}

/// GCS'den dosyanın ilk 16 baytını okuyup magic-byte imzasını doğrular.
export async function verifyObjectMagicBytes(
  sa: FirebaseServiceAccount,
  bucket: string,
  objectPath: string,
): Promise<{ ok: boolean; mimeType: string | null }> {
  const token = await getGcsAccessToken(sa);
  const encodedPath = encodeURIComponent(objectPath);
  const resp = await fetch(
    `https://storage.googleapis.com/storage/v1/b/${bucket}/o/${encodedPath}?alt=media`,
    {
      headers: {
        authorization: `Bearer ${token}`,
        range: "bytes=0-15",
      },
    },
  );
  if (!resp.ok) {
    return { ok: false, mimeType: null };
  }
  const bytes = new Uint8Array(await resp.arrayBuffer());
  const mimeType = detectMagicByteMime(bytes);
  return { ok: mimeType !== null, mimeType };
}

function encodeCanonicalPath(path: string): string {
  return path.split("/").map((seg) => encodeURIComponent(seg)).join("/");
}

/// Pure Web Crypto GCS V4 signed read URL üretir (varsayılan: 15 dk = 900 sn).
export async function createV4SignedReadUrl(
  sa: FirebaseServiceAccount,
  bucket: string,
  objectPath: string,
  expiresSeconds = 900,
): Promise<string> {
  const now = new Date();
  const pad = (n: number) => String(n).padStart(2, "0");
  const dateStamp = `${now.getUTCFullYear()}${pad(now.getUTCMonth() + 1)}${pad(now.getUTCDate())}`;
  const amzDate = `${dateStamp}T${pad(now.getUTCHours())}${pad(now.getUTCMinutes())}${pad(now.getUTCSeconds())}Z`;
  const credentialScope = `${dateStamp}/auto/storage/goog4_request`;
  const credential = `${sa.client_email}/${credentialScope}`;
  const host = "storage.googleapis.com";
  const canonicalUri = `/${bucket}/${encodeCanonicalPath(objectPath)}`;

  const queryParams: Array<[string, string]> = [
    ["X-Goog-Algorithm", "GOOG4-RSA-SHA256"],
    ["X-Goog-Credential", credential],
    ["X-Goog-Date", amzDate],
    ["X-Goog-Expires", String(expiresSeconds)],
    ["X-Goog-SignedHeaders", "host"],
  ];
  queryParams.sort((a, b) => a[0].localeCompare(b[0]));
  const canonicalQuery = queryParams
    .map(([k, v]) => `${encodeURIComponent(k)}=${encodeURIComponent(v)}`)
    .join("&");

  const canonicalRequest = [
    "GET",
    canonicalUri,
    canonicalQuery,
    `host:${host}\n`,
    "host",
    "UNSIGNED-PAYLOAD",
  ].join("\n");

  const hashBuf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(canonicalRequest));
  const stringToSign = [
    "GOOG4-RSA-SHA256",
    amzDate,
    credentialScope,
    bytesToHex(new Uint8Array(hashBuf)),
  ].join("\n");

  const key = await importPrivateKey(sa.private_key);
  const sigBuf = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(stringToSign),
  );
  const signature = bytesToHex(new Uint8Array(sigBuf));
  return `https://${host}${canonicalUri}?${canonicalQuery}&X-Goog-Signature=${signature}`;
}
