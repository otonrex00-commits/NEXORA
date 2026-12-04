import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { ...cors, "Content-Type": "application/json" },
});

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) return json({ error: "Sign in to upload a video." }, 401);
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const supabase = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: { user }, error: authError } = await supabase.auth.getUser();
    if (authError || !user) return json({ error: "Your session is invalid. Sign in again." }, 401);

    const accountId = Deno.env.get("CLOUDFLARE_ACCOUNT_ID");
    const apiToken = Deno.env.get("CLOUDFLARE_STREAM_API_TOKEN");
    if (!accountId || !apiToken) {
      return json({
        error: "Video processing is not activated yet. Add CLOUDFLARE_ACCOUNT_ID and CLOUDFLARE_STREAM_API_TOKEN to Supabase Edge Function secrets.",
        requiredSecrets: ["CLOUDFLARE_ACCOUNT_ID", "CLOUDFLARE_STREAM_API_TOKEN"],
      }, 503);
    }
    const body = await req.json();
    const title = String(body.title ?? "").trim();
    const maxDurationSeconds = Number(body.maxDurationSeconds ?? 3600);
    if (title.length < 1 || title.length > 180) return json({ error: "Enter a video title (1–180 characters)." }, 400);
    if (!Number.isInteger(maxDurationSeconds) || maxDurationSeconds < 1 || maxDurationSeconds > 21600) {
      return json({ error: "Video duration limit must be between 1 second and 6 hours." }, 400);
    }

    const cfResponse = await fetch(
      `https://api.cloudflare.com/client/v4/accounts/${accountId}/stream/direct_upload`,
      {
        method: "POST",
        headers: { Authorization: `Bearer ${apiToken}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          maxDurationSeconds,
          requireSignedURLs: true,
          meta: { ownerUserId: user.id, title, app: "NEXORA Connect" },
        }),
      },
    );
    const cf = await cfResponse.json();
    if (!cfResponse.ok || !cf.success || !cf.result?.uid || !cf.result?.uploadURL) {
      console.error("Cloudflare Stream direct-upload request failed", cf.errors ?? cfResponse.status);
      return json({ error: "The video upload session could not be created. Please try again." }, 502);
    }
    return json({
      provider: "cloudflare_stream",
      uid: cf.result.uid,
      uploadURL: cf.result.uploadURL,
      requiresSignedPlayback: true,
      maxDurationSeconds,
    });
  } catch (error) {
    console.error("nexora-video-upload", error);
    return json({ error: "Unable to prepare this video upload." }, 500);
  }
});
