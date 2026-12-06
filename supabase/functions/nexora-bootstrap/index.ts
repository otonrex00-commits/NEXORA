import { createClient } from "npm:@supabase/supabase-js@2";
const cors = { "Access-Control-Allow-Origin":"*", "Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type", "Access-Control-Allow-Methods":"POST, OPTIONS" };
const reply = (body: unknown, status=200) => new Response(JSON.stringify(body), { status, headers:{...cors,"Content-Type":"application/json"} });
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok",{headers:cors});
  if (req.method !== "POST") return reply({error:"Method not allowed"},405);
  const authorization = req.headers.get("Authorization");
  if (!authorization) return reply({error:"Authorization required"},401);
  const url=Deno.env.get("SUPABASE_URL")!, anon=Deno.env.get("SUPABASE_ANON_KEY")!, service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const userClient=createClient(url,anon,{global:{headers:{Authorization:authorization}}});
  const {data:{user},error:authError}=await userClient.auth.getUser();
  if(authError||!user) return reply({error:"Invalid session"},401);
  const admin=createClient(url,service);
  const displayName=String(user.user_metadata?.display_name||user.user_metadata?.full_name||user.email?.split("@")[0]||"NEXORA member").slice(0,80);
  // Bootstrap is called after every sign-in. Never overwrite a user's
  // existing display name or reset an active/restricted wallet to pending.
  const {error:profileError}=await admin.from("profiles").upsert(
    {id:user.id,display_name:displayName},
    {onConflict:"id",ignoreDuplicates:true},
  );
  if(profileError) return reply({error:"Could not initialize profile"},500);

  // Idempotent under repeated and concurrent sign-ins. If an account has
  // an active business identity but its personal identity was removed, create
  // the personal identity inactive rather than violating the one-active rule.
  const {data:activeIdentity,error:activeIdentityError}=await admin.from("identities")
    .select("id").eq("owner_user_id",user.id).eq("is_active",true).maybeSingle();
  if(activeIdentityError) return reply({error:"Could not check active identity"},500);
  const {error:identityCreateError}=await admin.from("identities").upsert(
    {
      owner_user_id:user.id,
      identity_type:"personal",
      display_name:displayName,
      is_active:activeIdentity == null,
    },
    {onConflict:"owner_user_id,identity_type",ignoreDuplicates:true},
  );
  if(identityCreateError) return reply({error:"Could not initialize personal identity"},500);
  const {data:identity,error:identityReadError}=await admin.from("identities")
    .select("id,identity_type,display_name,is_active")
    .eq("owner_user_id",user.id).eq("identity_type","personal").maybeSingle();
  if(identityReadError||!identity) return reply({error:"Could not read personal identity"},500);

  const {error:walletError}=await admin.from("wallet_accounts").upsert(
    {owner_user_id:user.id,currency:"NGN",status:"pending"},
    {onConflict:"owner_user_id",ignoreDuplicates:true},
  );
  if(walletError) return reply({error:"Could not initialize wallet profile"},500);
  return reply({ok:true,profile:{id:user.id,display_name:displayName},identity,wallet:{status:"pending",currency:"NGN"}});
});