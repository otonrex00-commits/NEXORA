import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const hex = (bytes: Uint8Array) => Array.from(bytes).map((b) => b.toString(16).padStart(2, "0")).join("");
async function verifyMuxSignature(raw: string, header: string, secret: string): Promise<boolean> {
  const parts = Object.fromEntries(header.split(",").map((part) => {
    const [key, value] = part.trim().split("=", 2);
    return [key, value];
  }));
  const timestamp = parts.t;
  const signature = parts.v1;
  if (!timestamp || !signature || !/^\d+$/.test(timestamp) || Math.abs(Date.now() / 1000 - Number(timestamp)) > 300) return false;
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const signed = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(`${timestamp}.${raw}`));
  const expected = hex(new Uint8Array(signed));
  if (expected.length !== signature.length) return false;
  let mismatch = 0;
  for (let i = 0; i < expected.length; i++) mismatch |= expected.charCodeAt(i) ^ signature.charCodeAt(i);
  return mismatch === 0;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });
  const secret = Deno.env.get("MUX_WEBHOOK_SECRET");
  const signature = req.headers.get("mux-signature") ?? "";
  const raw = await req.text();
  if (!secret || !await verifyMuxSignature(raw, signature, secret)) return new Response("Invalid webhook signature", { status: 401 });

  try {
    const event = JSON.parse(raw);
    const data = event.data ?? {};
    const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    const now = new Date().toISOString();

    if (event.type === "video.upload.asset_created") {
      const uploadId = String(data.id ?? "");
      const assetId = String(data.asset_id ?? "");
      if (!uploadId || !assetId) return new Response("Missing upload or asset ID", { status: 400 });
      const { data: fullVideo, error: fullError } = await supabase.from("video_library_items")
        .update({ mux_asset_id: assetId })
        .eq("mux_upload_id", uploadId).select("id").maybeSingle();
      if (fullError) throw fullError;
      if (fullVideo) {
        await supabase.from("video_stream_uploads")
          .update({ upload_status: "processing", updated_at: now })
          .eq("provider", "mux").eq("provider_uid", uploadId);
      } else {
        const { data: shortVideo, error: shortError } = await supabase.from("short_video_items")
          .update({ mux_asset_id: assetId })
          .eq("mux_upload_id", uploadId).select("id").maybeSingle();
        if (shortError) throw shortError;
        if (!shortVideo) return new Response("Video upload record not found", { status: 404 });
      }
      return new Response("ok");
    }

    if (event.type === "video.asset.ready") {
      const assetId = String(data.id ?? "");
      const playback = Array.isArray(data.playback_ids)
        ? data.playback_ids.find((item: Record<string, unknown>) => item.policy === "signed")
        : null;
      if (!assetId || !playback?.id) return new Response("Missing signed playback ID", { status: 400 });
      const duration = Number(data.duration ?? 0);
      const playbackId = String(playback.id);
      const update = {
        mux_playback_id: playbackId,
        playback_hls_url: `https://stream.mux.com/${playbackId}.m3u8`,
        thumbnail_url: `https://image.mux.com/${playbackId}/thumbnail.jpg`,
        duration_seconds: Number.isFinite(duration) ? Math.max(0, Math.round(duration)) : null,
        processed_at: now,
        processing_error: null,
        status: "ready",
      };
      const { data: fullVideo, error: fullError } = await supabase.from("video_library_items")
        .update(update).eq("mux_asset_id", assetId).select("id").maybeSingle();
      if (fullError) throw fullError;
      if (fullVideo) {
        await supabase.from("video_stream_uploads")
          .update({ upload_status: "ready", updated_at: now })
          .eq("video_id", fullVideo.id).eq("provider", "mux");
      } else {
        const { data: shortVideo, error: shortError } = await supabase.from("short_video_items")
          .update({
            mux_playback_id: playbackId,
            duration_seconds: Number.isFinite(duration) ? Math.max(0, Math.round(duration)) : null,
            processing_error: null,
            status: "ready",
          })
          .eq("mux_asset_id", assetId).select("id").maybeSingle();
        if (shortError) throw shortError;
        if (!shortVideo) return new Response("Video asset record not found", { status: 404 });
      }
      return new Response("ok");
    }

    if (event.type === "video.asset.errored") {
      const assetId = String(data.id ?? "");
      const reason = String(data.errors?.messages?.[0] ?? data.errors?.type ?? "Mux video processing failed").slice(0, 500);
      const { data: fullVideo, error: fullError } = await supabase.from("video_library_items")
        .update({ status: "failed", processing_error: reason })
        .eq("mux_asset_id", assetId).select("id").maybeSingle();
      if (fullError) throw fullError;
      if (fullVideo) {
        await supabase.from("video_stream_uploads")
          .update({ upload_status: "error", updated_at: now })
          .eq("video_id", fullVideo.id).eq("provider", "mux");
      } else {
        const { error: shortError } = await supabase.from("short_video_items")
          .update({ status: "failed", processing_error: reason })
          .eq("mux_asset_id", assetId);
        if (shortError) throw shortError;
      }
      return new Response("ok");
    }

    if (event.type === "video.upload.errored") {
      const uploadId = String(data.id ?? "");
      const reason = String(data.errors?.messages?.[0] ?? data.errors?.type ?? data.error?.message ?? "Mux upload failed").slice(0, 500);
      const { data: fullVideo, error: fullError } = await supabase.from("video_library_items")
        .update({ status: "failed", processing_error: reason })
        .eq("mux_upload_id", uploadId).select("id").maybeSingle();
      if (fullError) throw fullError;
      if (fullVideo) {
        await supabase.from("video_stream_uploads")
          .update({ upload_status: "error", updated_at: now })
          .eq("video_id", fullVideo.id).eq("provider", "mux");
      } else {
        const { error: shortError } = await supabase.from("short_video_items")
          .update({ status: "failed", processing_error: reason })
          .eq("mux_upload_id", uploadId);
        if (shortError) throw shortError;
      }
      return new Response("ok");
    }

    return new Response("ignored", { status: 200 });
  } catch (error) {
    console.error("nexora-video-webhook", error);
    return new Response("Webhook processing failed", { status: 500 });
  }
});
