import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const authorization = req.headers.get("Authorization");
    if (!authorization) return json({ error: "Sign in to upload a video." }, 401);
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: authorization } }, auth: { persistSession: false, autoRefreshToken: false } },
    );
    const { data: { user }, error } = await supabase.auth.getUser();
    if (error || !user) return json({ error: "Your session is invalid. Sign in again." }, 401);

    const tokenId = Deno.env.get("MUX_TOKEN_ID");
    const tokenSecret = Deno.env.get("MUX_TOKEN_SECRET");
    if (!tokenId || !tokenSecret) return json({ error: "Mux is not configured. Add MUX_TOKEN_ID and MUX_TOKEN_SECRET to Supabase Edge Function secrets." }, 503);

    const body = await req.json();
    const title = String(body.title ?? "").trim();
    const videoKind = body.videoKind === "short" ? "short" : "full";
    const fileSize = Number(body.fileSize);
    if (title.length < 1 || title.length > 180) return json({ error: "Enter a video title (1–180 characters)." }, 400);
    if (!Number.isSafeInteger(fileSize) || fileSize < 1 || fileSize > 50 * 1024 * 1024 * 1024) {
      return json({ error: "Video must be between 1 byte and 50 GB." }, 400);
    }

    const credentials = btoa(`${tokenId}:${tokenSecret}`);
    const response = await fetch("https://api.mux.com/video/v1/uploads", {
      method: "POST",
      headers: { Authorization: `Basic ${credentials}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        cors_origin: "*",
        timeout: 86400,
        new_asset_settings: {
          playback_policies: ["signed"],
          video_quality: "basic",
          passthrough: user.id,
        },
      }),
    });
    const payload = await response.json().catch(() => ({}));
    if (!response.ok || !payload.data?.id || !payload.data?.url) {
      console.error("Mux direct upload creation failed", response.status, payload?.error?.type ?? payload?.error?.messages ?? "unknown");
      return json({ error: "Mux could not create the video upload. Check the Mux Video API token permissions and account status." }, 502);
    }
    return json({
      provider: "mux",
      uid: payload.data.id,
      uploadURL: payload.data.url,
      requiresSignedPlayback: true,
      expiresIn: payload.data.timeout ?? 3600,
    });
  } catch (error) {
    console.error("nexora-video-upload", error);
    return json({ error: "Unable to prepare this video upload." }, 500);
  }
});
