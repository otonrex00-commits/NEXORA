import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS"};
const json=(v:unknown,s=200)=>new Response(JSON.stringify(v),{status:s,headers:{...cors,"Content-Type":"application/json"}});
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return json({error:"Method not allowed"},405);
 try{
  const authorization=req.headers.get("Authorization");if(!authorization)return json({error:"Sign in to watch this video."},401);
  const url=Deno.env.get("SUPABASE_URL")!,anon=Deno.env.get("SUPABASE_ANON_KEY")!;
  const userClient=createClient(url,anon,{global:{headers:{Authorization:authorization}},auth:{persistSession:false,autoRefreshToken:false}});
  const {data:{user}}=await userClient.auth.getUser();if(!user)return json({error:"Session expired."},401);
  const {videoId}=await req.json();if(typeof videoId!=="string")return json({error:"Video ID is required."},400);
  const {data:video,error}=await userClient.from("video_library_items")
    .select("id,owner_user_id,visibility,status,cloudflare_stream_uid")
    .eq("id",videoId).eq("status","ready").maybeSingle();
  if(error||!video)return json({error:"Video is unavailable."},404);
  if(video.owner_user_id!==user.id && !["public","unlisted"].includes(video.visibility))return json({error:"You do not have access to this video."},403);
  const accountId=Deno.env.get("CLOUDFLARE_ACCOUNT_ID"),token=Deno.env.get("CLOUDFLARE_STREAM_API_TOKEN");
  if(!accountId||!token||!video.cloudflare_stream_uid)return json({error:"Secure playback is not configured."},503);
  const response=await fetch(`https://api.cloudflare.com/client/v4/accounts/${accountId}/stream/${video.cloudflare_stream_uid}/token`,{method:"POST",headers:{Authorization:`Bearer ${token}`,"Content-Type":"application/json"},body:JSON.stringify({exp:Math.floor(Date.now()/1000)+3600})});
  const payload=await response.json();
  if(!response.ok||!payload.success||!payload.result?.token){console.error("Stream token error",payload.errors??response.status);return json({error:"Unable to prepare secure video playback."},502);}
  const playbackToken=payload.result.token;
  return json({hlsUrl:`https://videodelivery.net/${playbackToken}/manifest/video.m3u8`,dashUrl:`https://videodelivery.net/${playbackToken}/manifest/video.mpd`,expiresIn:3600});
 }catch(e){console.error("nexora-video-playback",e);return json({error:"Unable to load video."},500);}
});
