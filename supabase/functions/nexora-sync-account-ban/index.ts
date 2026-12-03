import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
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

    const adminClient = createClient(url, secretKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: actorRole, error: actorError } = await adminClient
      .from("platform_admins")
      .select("role,is_active")
      .eq("user_id", user.id)
      .maybeSingle();

    if (actorError || actorRole?.is_active !== true ||
        !["owner", "admin", "moderator"].includes(actorRole.role)) {
      return Response.json({ error: "You do not have permission to manage account access." }, {
        status: 403, headers: corsHeaders,
      });
    }

    const actorCheckTime = new Date().toISOString();
    const { data: actorSuspensions, error: actorSuspensionError } = await adminClient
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
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(targetUserId)) {
      return Response.json({ error: "A valid target user ID is required." }, {
        status: 400, headers: corsHeaders,
      });
    }

    const { data: targetRole } = await adminClient
      .from("platform_admins")
      .select("role,is_active")
      .eq("user_id", targetUserId)
      .maybeSingle();
    if (targetRole?.is_active === true &&
        (targetRole.role === "owner" || actorRole.role !== "owner")) {
      return Response.json({ error: "Only the platform owner may manage another active administrator, and an owner account cannot be restricted here." }, {
        status: 403, headers: corsHeaders,
      });
    }

    const now = new Date();
    const { data: activeRestrictions, error: restrictionError } = await adminClient
      .from("user_restrictions")
      .select("ends_at")
      .eq("user_id", targetUserId)
      .eq("restriction_type", "suspended")
      .is("revoked_at", null)
      .lte("starts_at", now.toISOString())
      .or(`ends_at.is.null,ends_at.gt.${now.toISOString()}`);

    if (restrictionError) throw restrictionError;

    let banDuration = "0s";
    if (activeRestrictions?.length) {
      if (activeRestrictions.some((r) => r.ends_at === null)) {
        banDuration = "876000h";
      } else {
        const latestEnd = Math.max(...activeRestrictions.map((r) =>
          new Date(r.ends_at).getTime()
        ));
        const seconds = Math.max(1, Math.ceil((latestEnd - now.getTime()) / 1000));
        banDuration = `${seconds}s`;
      }
    }

    const { error: updateError } = await adminClient.auth.admin.updateUserById(
      targetUserId,
      { ban_duration: banDuration },
    );
    if (updateError) throw updateError;

    return Response.json({
      success: true,
      suspended: activeRestrictions?.length > 0,
      banDuration,
      databaseLockout: true,
    }, { headers: corsHeaders });
  } catch (error) {
    console.error("nexora-sync-account-ban failed", error);
    return Response.json({ error: "Unable to synchronise account access. The database restriction remains enforced." }, {
      status: 500, headers: corsHeaders,
    });
  }
});
