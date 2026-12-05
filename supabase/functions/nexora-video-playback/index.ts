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

    const { videoId } = await req.json();
    if (typeof videoId !== "string") return json({ error: "Video ID is required." }, 400);
    const { data: video, error } = await supabase.from("video_library_items")
      .select("id,owner_user_id,visibility,status,mux_playback_id,duration_seconds")
      .eq("id", videoId).eq("status", "ready").maybeSingle();
    if (error || !video) return json({ error: "Video is unavailable." }, 404);
    if (video.owner_user_id !== user.id && !["public", "unlisted"].includes(video.visibility)) {
      return json({ error: "You do not have access to this video." }, 403);
    }
    if (!video.mux_playback_id) return json({ error: "Mux playback is not ready." }, 503);
    const token = await signPlaybackToken(video.mux_playback_id);
    const hlsUrl = `https://stream.mux.com/${video.mux_playback_id}.m3u8?token=${token}`;
    return json({ hlsUrl, expiresIn: 8 * 60 * 60 });
  } catch (error) {
    console.error("nexora-video-playback", error);
    return json({ error: "Unable to prepare secure video playback." }, 503);
  }
});
