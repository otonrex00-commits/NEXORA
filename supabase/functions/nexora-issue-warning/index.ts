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
    const { data: actor, error: actorError } = await admin.from("platform_admins")
      .select("role,is_active").eq("user_id", user.id).maybeSingle();
    if (actorError || actor?.is_active !== true ||
        !["owner", "admin", "moderator"].includes(actor.role)) {
      return Response.json({ error: "You do not have permission to issue warnings." }, {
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
    const targetUserId = String(body?.user_id ?? "");
    const reportId = String(body?.report_id ?? "");
    const reason = String(body?.reason ?? "").trim();
    const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
    if (!uuid.test(targetUserId) || !uuid.test(reportId) ||
        reason.length < 3 || reason.length > 1000) {
      return Response.json({ error: "The target, report or warning reason is invalid." }, {
        status: 400, headers: corsHeaders,
      });
    }
    const { data: report } = await admin.from("content_reports")
      .select("id,target_type,target_id,status").eq("id", reportId).maybeSingle();
    if (!report || report.target_type !== "user" || report.target_id !== targetUserId ||
        report.status === "dismissed") {
      return Response.json({ error: "The selected report does not match this user." }, {
        status: 409, headers: corsHeaders,
      });
    }

    const { error: actionError } = await admin.from("moderation_actions").insert({
      target_type: "user",
      target_id: targetUserId,
      action: "warning_issued",
      reason,
      related_report_id: reportId,
      admin_user_id: user.id,
    });
    if (actionError) throw actionError;

    const { error: notificationError } = await admin.from("notifications").insert({
      recipient_user_id: targetUserId,
      actor_user_id: user.id,
      notification_type: "moderation_warning",
      entity_id: reportId,
      title: "NEXORA Community Guidelines Reminder",
      body: reason,
    });
    if (notificationError) throw notificationError;

    const { error: reportUpdateError } = await admin.from("content_reports")
      .update({ status: "resolved" }).eq("id", reportId);
    if (reportUpdateError) throw reportUpdateError;

    const { error: auditError } = await admin.from("admin_audit_logs").insert({
      admin_user_id: user.id,
      action: "moderation_warning_issued",
      target_type: "user",
      target_id: targetUserId,
      details: { report_id: reportId, reason },
    });
    if (auditError) throw auditError;

    return Response.json({ success: true, warningIssued: true }, { headers: corsHeaders });
  } catch (error) {
    console.error("nexora-issue-warning failed", error);
    return Response.json({ error: "Unable to issue the warning. The moderation record was not confirmed." }, {
      status: 500, headers: corsHeaders,
    });
  }
});
