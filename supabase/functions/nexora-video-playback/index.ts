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

async function signPlaybackToken(playbackId: string): Promise<string> {
  const keyId = Deno.env.get("MUX_SIGNING_KEY_ID");
  const encodedPrivateKey = Deno.env.get("MUX_SIGNING_KEY_PRIVATE");
  if (!keyId || !encodedPrivateKey) throw new Error("Mux signing key is not configured.");
  const pem = encodedPrivateKey.includes("-----BEGIN") ? encodedPrivateKey : atob(encodedPrivateKey.trim());
  const body = pem.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, "");
  const binary = atob(body);
  const keyBytes = Uint8Array.from(binary, (char) => char.charCodeAt(0));
  const privateKey = await crypto.subtle.importKey(
    "pkcs8", keyBytes, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"],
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
