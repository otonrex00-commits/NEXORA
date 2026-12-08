import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

// Set NEXORA_WEB_ORIGINS to a comma-separated list of exact HTTPS origins.
// Example: https://nexora.example,https://staging.nexora.example
// Native clients normally omit Origin and continue to use bearer-token auth.
const defaultAllowedOrigins = [
  "https://nexora-ten-sandy.vercel.app",
  "https://nexora-rhexzy1.vercel.app",
  "https://nexora-git-main-rhexzy1.vercel.app",
  "https://nexora-preview-ten.vercel.app",
  "https://nexora-preview-rhexzy1.vercel.app",
  "https://nexora-preview-git-main-rhexzy1.vercel.app",
  "https://nexora-preview-git-app-functionality-audit-rhexzy1.vercel.app",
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
  if (origin && allowedOrigins.has(origin)) {
    headers["Access-Control-Allow-Origin"] = origin;
  }
  return headers;
};

const json = (body: unknown, status = 200, origin: string | null = null) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders(origin), "Content-Type": "application/json" },
  });

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("Origin");
  // Reject browser-originated requests unless the exact origin is configured.
  // Requests from native clients without an Origin header remain supported.
  if (origin && !allowedOrigins.has(origin)) {
    return new Response("Origin not allowed", {
      status: 403,
      headers: { "Vary": "Origin" },
    });
  }
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders(origin) });
  }
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405, origin);
  try {
    const authorization = req.headers.get("Authorization");
    if (!authorization) return json({ error: "Sign in to upload a video." }, 401, origin);
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: authorization } }, auth: { persistSession: false, autoRefreshToken: false } },
    );
    const { data: { user }, error } = await supabase.auth.getUser();
    if (error || !user) return json({ error: "Your session is invalid. Sign in again." }, 401, origin);

    const tokenId = Deno.env.get("MUX_TOKEN_ID");
    const tokenSecret = Deno.env.get("MUX_TOKEN_SECRET");
    if (!tokenId || !tokenSecret) return json({ error: "Mux is not configured. Add MUX_TOKEN_ID and MUX_TOKEN_SECRET to Supabase Edge Function secrets." }, 503, origin);

    const body = await req.json();
    const title = String(body.title ?? "").trim();
    const fileSize = Number(body.fileSize);
    if (title.length < 1 || title.length > 180) return json({ error: "Enter a video title (1–180 characters)." }, 400, origin);
    if (!Number.isSafeInteger(fileSize) || fileSize < 1 || fileSize > 50 * 1024 * 1024 * 1024) {
      return json({ error: "Video must be between 1 byte and 50 GB." }, 400, origin);
    }

    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!serviceRoleKey) {
      return json({ error: "Upload protection is not configured. Contact support." }, 503, origin);
    }
    const admin = createClient(
      Deno.env.get("SUPABASE_URL")!,
      serviceRoleKey,
      { auth: { persistSession: false, autoRefreshToken: false } },
    );
    const { error: quotaError } = await admin.rpc("reserve_video_upload", {
      p_owner_user_id: user.id,
      p_file_size_bytes: fileSize,
    });
    if (quotaError) {
      const message = quotaError.message ?? "";
      const limited = /rate limit|daily upload|daily upload size/i.test(message);
      return json({
        error: limited ? message : "Upload could not be reserved. Please retry shortly.",
      }, limited ? 429 : 503, origin);
    }

    const credentials = btoa(`${tokenId}:${tokenSecret}`);
    const muxUploadRequest: Record<string, unknown> = {
      timeout: 86400,
      new_asset_settings: {
        playback_policies: ["signed"],
        video_quality: "basic",
        passthrough: user.id,
      },
    };
    // Mux needs the browser's concrete origin for its direct-upload CORS check.
    // For native clients, omit cors_origin because there is no browser origin.
    if (origin) muxUploadRequest.cors_origin = origin;

    const response = await fetch("https://api.mux.com/video/v1/uploads", {
      method: "POST",
      headers: { Authorization: `Basic ${credentials}`, "Content-Type": "application/json" },
      body: JSON.stringify(muxUploadRequest),
    });
    const payload = await response.json().catch(() => ({}));
    if (!response.ok || !payload.data?.id || !payload.data?.url) {
      console.error("Mux direct upload creation failed", response.status, payload?.error?.type ?? payload?.error?.messages ?? "unknown");
      return json({ error: "Mux could not create the video upload. Check the Mux Video API token permissions and account status." }, 502, origin);
    }
    return json({
      provider: "mux",
      uid: payload.data.id,
      uploadURL: payload.data.url,
      requiresSignedPlayback: true,
      expiresIn: payload.data.timeout ?? 3600,
    }, 200, origin);
  } catch (error) {
    console.error("nexora-video-upload", error);
    return json({ error: "Unable to prepare this video upload." }, 500, origin);
  }
});
