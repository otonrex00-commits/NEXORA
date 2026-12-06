import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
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
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const authorization = req.headers.get("Authorization");
    if (!authorization) return json({ error: "Sign in to watch this video." }, 401);
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: authorization } }, auth: { persistSession: false, autoRefreshToken: false } },
    );
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return json({ error: "Session expired." }, 401);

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
      return json({ error: "A video ID is required." }, 400);
    }
    if (lookupError || !video) return json({ error: "Video is unavailable." }, 404);
    const isOwner = video.owner_user_id === user.id;
    if (video.status !== "ready" && !(isOwner && video.status === "processing")) {
      return json({ error: "Video is still processing or is not available." }, 404);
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
          return json({ error: "Follow this creator to watch this video." }, 403);
        }
      } else if (!["public", "unlisted"].includes(visibility)) {
        return json({ error: "You do not have access to this video." }, 403);
      }
    }
    const playbackId = String(video.mux_playback_id ?? "");
    if (!playbackId) return json({ error: "Mux playback is not ready." }, 503);
    const token = await signPlaybackToken(playbackId);
    const hlsUrl = `https://stream.mux.com/${playbackId}.m3u8?token=${token}`;
    return json({ hlsUrl, expiresIn: 8 * 60 * 60 });
  } catch (error) {
    console.error("nexora-video-playback", error);
    if (error instanceof Error && error.message === "Mux signing key is not configured.") {
      return json({
        error: "Mux playback signing is not configured. Add MUX_SIGNING_KEY_ID and MUX_SIGNING_KEY_PRIVATE to Supabase Edge Function secrets.",
      }, 503);
    }
    return json({ error: "Unable to prepare secure video playback." }, 503);
  }
});
