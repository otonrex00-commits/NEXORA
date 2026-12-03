import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") {
    return Response.json({ error: "Method not allowed" }, { status: 405, headers: corsHeaders });
  }

  try {
    const url = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const secretKey = Deno.env.get("SUPABASE_SECRET_KEY") ??
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const authorization = req.headers.get("Authorization");
    if (!url || !anonKey || !secretKey || !authorization?.startsWith("Bearer ")) {
      return Response.json({ error: "Server authentication is not configured." }, {
        status: 500, headers: corsHeaders,
      });
    }

    const userClient = createClient(url, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: { user }, error: userError } = await userClient.auth.getUser();
    if (userError || !user) {
      return Response.json({ error: "A valid administrator session is required." }, {
        status: 401, headers: corsHeaders,
      });
    }

    const admin = createClient(url, secretKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: actor, error: actorError } = await admin
      .from("platform_admins").select("role,is_active")
      .eq("user_id", user.id).maybeSingle();
    if (actorError || actor?.is_active !== true ||
        !["owner", "admin", "moderator"].includes(actor.role)) {
      return Response.json({ error: "You do not have permission to remove reported content." }, {
        status: 403, headers: corsHeaders,
      });
    }

    const actorCheckTime = new Date().toISOString();
    const { data: actorSuspensions, error: actorSuspensionError } = await admin
      .from("user_restrictions")
      .select("id")
      .eq("user_id", user.id)
      .eq("restriction_type", "suspended")
      .is("revoked_at", null)
      .lte("starts_at", actorCheckTime)
      .or(`ends_at.is.null,ends_at.gt.${actorCheckTime}`);
    if (actorSuspensionError || (actorSuspensions?.length ?? 0) > 0) {
      return Response.json({ error: "Suspended administrator accounts cannot perform staff actions." }, {
        status: 403, headers: corsHeaders,
      });
    }

    const body = await req.json();
    const targetType = String(body?.target_type ?? "");
    const targetId = String(body?.target_id ?? "");
    const reportId = String(body?.report_id ?? "");
    const reason = String(body?.reason ?? "").trim();
    const supported = ["post", "comment", "message", "circle", "page", "video"];
    const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
    if (!supported.includes(targetType) || !uuid.test(targetId) ||
        !uuid.test(reportId) || reason.length < 3 || reason.length > 1000) {
      return Response.json({ error: "The report target or moderation reason is invalid." }, {
        status: 400, headers: corsHeaders,
      });
    }

    const { data: report, error: reportError } = await admin
      .from("content_reports").select("id,target_type,target_id,status")
      .eq("id", reportId).maybeSingle();
    if (reportError || !report || report.target_type !== targetType ||
        report.target_id !== targetId || report.status === "dismissed") {
      return Response.json({ error: "The selected report does not match this content." }, {
        status: 409, headers: corsHeaders,
      });
    }

    const removeStoredFiles = async (paths: unknown[]) => {
      const valid = paths.filter((p): p is string =>
        typeof p === "string" && p.length > 0 && !p.startsWith("/") && !p.includes("..")
      );
      if (valid.length) {
        const { error } = await admin.storage.from("nexora-media").remove(valid);
        if (error) throw error;
      }
    };

    switch (targetType) {
      case "post": {
        const { data, error } = await admin.from("posts")
          .select("media_paths").eq("id", targetId).maybeSingle();
        if (error || !data) throw new Error("The reported post could not be found.");
        await removeStoredFiles(Array.isArray(data.media_paths) ? data.media_paths : []);
        for (const table of ["post_comments", "post_reactions", "saved_posts"]) {
          const cleanup = await admin.from(table).delete().eq("post_id", targetId);
          if (cleanup.error) throw cleanup.error;
        }
        const result = await admin.from("posts").delete().eq("id", targetId);
        if (result.error) throw result.error;
        break;
      }
      case "comment": {
        const result = await admin.from("post_comments").delete().eq("id", targetId);
        if (result.error) throw result.error;
        break;
      }
      case "message": {
        // Only the media path is inspected; private message text is never read.
        const { data, error } = await admin.from("messages")
          .select("media_path").eq("id", targetId).maybeSingle();
        if (error || !data) throw new Error("The reported message could not be found.");
        if (data.media_path) await removeStoredFiles([data.media_path]);
        const result = await admin.from("messages").delete().eq("id", targetId);
        if (result.error) throw result.error;
        break;
      }
      case "circle": {
        const { data: posts, error } = await admin.from("circle_posts")
          .select("media_paths").eq("circle_id", targetId);
        if (error) throw error;
        await removeStoredFiles((posts ?? []).flatMap((p) =>
          Array.isArray(p.media_paths) ? p.media_paths : []
        ));
        const removePosts = await admin.from("circle_posts").delete().eq("circle_id", targetId);
        if (removePosts.error) throw removePosts.error;
        const removeMembers = await admin.from("circle_members").delete().eq("circle_id", targetId);
        if (removeMembers.error) throw removeMembers.error;
        const result = await admin.from("circles").delete().eq("id", targetId);
        if (result.error) throw result.error;
        break;
      }
      case "page": {
        const { data, error } = await admin.from("pages")
          .select("avatar_path,cover_path").eq("id", targetId).maybeSingle();
        if (error || !data) throw new Error("The reported Page could not be found.");
        await removeStoredFiles([data.avatar_path, data.cover_path]);
        const members = await admin.from("page_members").delete().eq("page_id", targetId);
        if (members.error) throw members.error;
        const result = await admin.from("pages").delete().eq("id", targetId);
        if (result.error) throw result.error;
        break;
      }
      case "video": {
        const { data, error } = await admin.from("video_library_items")
          .select("media_asset_id").eq("id", targetId).maybeSingle();
        if (error || !data) throw new Error("The reported video could not be found.");
        if (data.media_asset_id) {
          const { data: asset, error: assetError } = await admin.from("media_assets")
            .select("storage_path").eq("id", data.media_asset_id).maybeSingle();
          if (assetError) throw assetError;
          if (asset?.storage_path) await removeStoredFiles([asset.storage_path]);
        }
        const result = await admin.from("video_library_items").delete().eq("id", targetId);
        if (result.error) throw result.error;
        if (data.media_asset_id) {
          const removeAsset = await admin.from("media_assets")
            .delete().eq("id", data.media_asset_id);
          if (removeAsset.error) throw removeAsset.error;
        }
        break;
      }
    }

    const { error: actionError } = await admin.from("moderation_actions").insert({
      target_type: targetType,
      target_id: targetId,
      action: "content_removed",
      reason,
      related_report_id: reportId,
      admin_user_id: user.id,
    });
    if (actionError) throw actionError;

    const { error: reportUpdateError } = await admin.from("content_reports")
      .update({ status: "resolved" }).eq("id", reportId);
    if (reportUpdateError) throw reportUpdateError;

    const { error: auditError } = await admin.from("admin_audit_logs").insert({
      admin_user_id: user.id,
      action: "reported_content_removed",
      target_type: targetType,
      target_id: targetId,
      details: { report_id: reportId, reason },
    });
    if (auditError) throw auditError;

    return Response.json({ success: true, removed: true }, { headers: corsHeaders });
  } catch (error) {
    console.error("nexora-moderate-content failed", error);
    return Response.json({ error: "Unable to complete the moderation action. Review the report and try again." }, {
      status: 500, headers: corsHeaders,
    });
  }
});
