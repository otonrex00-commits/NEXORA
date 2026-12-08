import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

// Browser access is restricted to exact configured origins. Native clients omit Origin.
const defaultAllowedOrigins = [
  "https://nexora-ten-sandy.vercel.app",
  "https://nexora-rhexzy1.vercel.app",
  "https://nexora-git-main-rhexzy1.vercel.app",
  "https://nexora-preview-ten.vercel.app",
  "https://nexora-preview-rhexzy1.vercel.app",
  "https://nexora-preview-git-main-rhexzy1.vercel.app",
  "https://nexora-preview-git-app-functionality-audit-rhexzy1.vercel.app",
  "https://nexora-preview-6w668wzhq-rhexzy1.vercel.app",
];
const configuredOrigins = (Deno.env.get("NEXORA_WEB_ORIGINS") ?? "")
  .split(",")
  .map((value) => value.trim())
  .flatMap((value) => {
    try {
      const url = new URL(value);
      const configuredOrigin = value.replace(/\/$/, "");
      return (url.protocol === "https:" ||
          (url.protocol === "http:" && ["localhost", "127.0.0.1"].includes(url.hostname))) &&
          url.origin === configuredOrigin
        ? [url.origin]
        : [];
    } catch {
      return [];
    }
  });
const allowedOrigins = new Set([...defaultAllowedOrigins, ...configuredOrigins]);
const corsHeaders = (origin: string | null): HeadersInit => {
  const headers: Record<string, string> = {
    "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
  };
  if (origin && allowedOrigins.has(origin)) headers["Access-Control-Allow-Origin"] = origin;
  return headers;
};
const json = (body: unknown, status = 200, origin: string | null = null) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders(origin), "Content-Type": "application/json" },
  });
const base64url = (value: Uint8Array | string) => {
  const binary = typeof value === "string" ? value : Array.from(value).map((b) => String.fromCharCode(b)).join("");
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
};

function decodeBase64Bytes(value: string): Uint8Array {
  const normalized = value.replace(/\s/g, "").replace(/-/g, "+").replace(/_/g, "/");
  if (!/^[A-Za-z0-9+/]*={0,2}$/.test(normalized)) {
    throw new Error("Mux signing private key must be PEM or base64-encoded PKCS#8.");
  }
  const padded = normalized + "=".repeat((4 - normalized.length % 4) % 4);
  const binary = atob(padded);
  return Uint8Array.from(binary, (character) => character.charCodeAt(0));
}

function derLength(length: number): Uint8Array {
  if (length < 0x80) return new Uint8Array([length]);
  const bytes: number[] = [];
  let remaining = length;
  while (remaining > 0) { bytes.unshift(remaining & 0xff); remaining >>>= 8; }
  return new Uint8Array([0x80 | bytes.length, ...bytes]);
}
function derTlv(tag: number, value: Uint8Array): Uint8Array {
  return new Uint8Array([tag, ...derLength(value.length), ...value]);
}
function isPkcs1RsaDer(bytes: Uint8Array): boolean {
  if (bytes[0] !== 0x30) return false;
  let offset = 1;
  const lengthByte = bytes[offset++];
  if (lengthByte & 0x80) offset += lengthByte & 0x7f;
  if (bytes[offset] !== 0x02) return false;
  const integerLengthByte = bytes[offset + 1];
  offset += 2 + (integerLengthByte & 0x7f);
  return bytes[offset] === 0x02;
}
function wrapPkcs1RsaAsPkcs8(pkcs1: Uint8Array): Uint8Array {
  const algorithmIdentifier = new Uint8Array([
    0x30, 0x0d, 0x06, 0x09, 0x2a, 0x86, 0x48, 0x86,
    0xf7, 0x0d, 0x01, 0x01, 0x01, 0x05, 0x00,
  ]);
  const body = new Uint8Array([
    0x02, 0x01, 0x00, ...algorithmIdentifier, ...derTlv(0x04, pkcs1),
  ]);
  return derTlv(0x30, body);
}

async function signPlaybackToken(playbackId: string): Promise<string> {
  const keyId = Deno.env.get("MUX_SIGNING_KEY_ID");
  const configuredKey = Deno.env.get("MUX_SIGNING_KEY_PRIVATE");
  if (!keyId || !configuredKey) throw new Error("Mux signing key is not configured.");

  // Accept PEM with real or escaped newlines, base64-wrapped PEM, and raw
  // base64 PKCS#8 DER. Dashboard secrets are often pasted in either format.
  let keyText = configuredKey.trim().replace(/\\r?\\n/g, "\n");
  if ((keyText.startsWith('"') && keyText.endsWith('"')) ||
      (keyText.startsWith("'") && keyText.endsWith("'"))) {
    keyText = keyText.slice(1, -1).trim();
  }

  let keyBytes: Uint8Array;
  let pkcs1Pem = false;
  if (keyText.includes("-----BEGIN")) {
    pkcs1Pem = keyText.includes("-----BEGIN RSA PRIVATE KEY-----");
    const body = keyText.replace(/-----BEGIN [^-]+-----|-----END [^-]+-----|\\s/g, "");
    keyBytes = decodeBase64Bytes(body);
  } else {
    const decoded = decodeBase64Bytes(keyText);
    const decodedText = new TextDecoder().decode(decoded);
    if (decodedText.includes("-----BEGIN")) {
      pkcs1Pem = decodedText.includes("-----BEGIN RSA PRIVATE KEY-----");
      const body = decodedText.replace(/-----BEGIN [^-]+-----|-----END [^-]+-----|\\s/g, "");
      keyBytes = decodeBase64Bytes(body);
    } else {
      keyBytes = decoded;
    }
  }
  // Mux RSA PRIVATE KEY is PKCS#1; WebCrypto requires PKCS#8.
  if (pkcs1Pem || isPkcs1RsaDer(keyBytes)) keyBytes = wrapPkcs1RsaAsPkcs8(keyBytes);
  const keyData = new ArrayBuffer(keyBytes.byteLength);
  new Uint8Array(keyData).set(keyBytes);
  const privateKey = await crypto.subtle.importKey(
    "pkcs8", keyData, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"],
  );
  const header = base64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = base64url(JSON.stringify({
    sub: playbackId,
    aud: "v",
    exp: Math.floor(Date.now() / 1000) + 8 * 60 * 60,
    kid: keyId,
  }));
  const signingInput = `${header}.${claims}`;
  const signature = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", privateKey, new TextEncoder().encode(signingInput));
  return `${signingInput}.${base64url(new Uint8Array(signature))}`;
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("Origin");
  if (origin && !allowedOrigins.has(origin)) {
    return new Response("Origin not allowed", { status: 403, headers: { "Vary": "Origin" } });
  }
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders(origin) });
  const respond = (body: unknown, status = 200) => json(body, status, origin);
  if (req.method !== "POST") return respond({ error: "Method not allowed" }, 405);
  try {
    const authorization = req.headers.get("Authorization");
    if (!authorization) return respond({ error: "Sign in to watch this video." }, 401);
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: authorization } }, auth: { persistSession: false, autoRefreshToken: false } },
    );
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return respond({ error: "Session expired." }, 401);

    const { videoId, shortVideoId } = await req.json();
    let video: Record<string, unknown> | null = null;
    let lookupError: unknown = null;
    if (typeof videoId === "string") {
      const result = await supabase.from("video_library_items")
        .select("id,owner_user_id,visibility,status,mux_playback_id,duration_seconds")
        .eq("id", videoId).maybeSingle();
      video = result.data;
      lookupError = result.error;
    } else if (typeof shortVideoId === "string") {
      const result = await supabase.from("short_video_items")
        .select("id,owner_user_id,visibility,status,mux_playback_id,duration_seconds")
        .eq("id", shortVideoId).maybeSingle();
      video = result.data;
      lookupError = result.error;
    } else {
      return respond({ error: "A video ID is required." }, 400);
    }
    if (lookupError || !video) return respond({ error: "Video is unavailable." }, 404);
    const isOwner = video.owner_user_id === user.id;
    if (video.status !== "ready" && !(isOwner && video.status === "processing")) {
      return respond({ error: "Video is still processing or is not available." }, 404);
    }
    if (!isOwner) {
      const visibility = String(video.visibility);
      if (visibility === "followers") {
        const { data: follow, error: followError } = await supabase
          .from("follows")
          .select("follower_user_id")
          .eq("follower_user_id", user.id)
          .eq("followed_user_id", String(video.owner_user_id))
          .maybeSingle();
        if (followError || !follow) {
          return respond({ error: "Follow this creator to watch this video." }, 403);
        }
      } else if (!["public", "unlisted"].includes(visibility)) {
        return respond({ error: "You do not have access to this video." }, 403);
      }
    }
    const playbackId = String(video.mux_playback_id ?? "");
    if (!playbackId) return respond({ error: "Mux playback is not ready." }, 503);
    const token = await signPlaybackToken(playbackId);
    const hlsUrl = `https://stream.mux.com/${playbackId}.m3u8?token=${token}`;
    return respond({ hlsUrl, expiresIn: 8 * 60 * 60 });
  } catch (error) {
    console.error("nexora-video-playback", error);
    if (error instanceof Error && error.message === "Mux signing key is not configured.") {
      return respond({
        error: "Mux playback signing is not configured. Add MUX_SIGNING_KEY_ID and MUX_SIGNING_KEY_PRIVATE to Supabase Edge Function secrets.",
      }, 503);
    }
    return respond({ error: "Unable to prepare secure video playback." }, 503);
  }
});
