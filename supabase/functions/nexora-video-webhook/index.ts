import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
const hex=(bytes:Uint8Array)=>Array.from(bytes).map((b)=>b.toString(16).padStart(2,"0")).join("");
async function validSignature(raw:string,header:string,secret:string):Promise<boolean>{
 const parts=Object.fromEntries(header.split(",").map((part)=>{const [key,value]=part.trim().split("=",2);return[key,value];}));
 const timestamp=parts.time,signature=parts.sig1;
 if(!timestamp||!signature||Math.abs(Date.now()/1000-Number(timestamp))>300)return false;
 const key=await crypto.subtle.importKey("raw",new TextEncoder().encode(secret),{name:"HMAC",hash:"SHA-256"},false,["sign"]);
 const signed=await crypto.subtle.sign("HMAC",key,new TextEncoder().encode(`${timestamp}.${raw}`));
 return hex(new Uint8Array(signed))===signature;
}
Deno.serve(async(req:Request)=>{
 if(req.method!=="POST")return new Response("Method not allowed",{status:405});
 const secret=Deno.env.get("CLOUDFLARE_STREAM_WEBHOOK_SECRET");
 const signature=req.headers.get("Webhook-Signature")??"";
 const raw=await req.text();
 if(!secret||!await validSignature(raw,signature,secret))return new Response("Invalid webhook signature",{status:401});
 try{
  const event=JSON.parse(raw),uid=String(event.uid??"");
  if(!uid)return new Response("Missing video UID",{status:400});
  const supabase=createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const ready=event.readyToStream===true,failed=event.status?.state==="error";
  const update:Record<string,unknown>={status:"processing",processing_error:failed?String(event.status?.errorReasonCode??"Video processing failed"):null};
  if(ready){
   update.playback_hls_url=`https://videodelivery.net/${uid}/manifest/video.m3u8`;
   update.playback_dash_url=`https://videodelivery.net/${uid}/manifest/video.mpd`;
   update.thumbnail_url=`https://videodelivery.net/${uid}/thumbnails/thumbnail.jpg`;
   update.duration_seconds=Math.max(0,Math.round(Number(event.duration??0)));
   update.processed_at=new Date().toISOString();
  }
  if(failed)update.status="failed";
  const {data:video,error}=await supabase.from("video_library_items").update(update)
    .eq("cloudflare_stream_uid",uid).select("id").maybeSingle();
  if(error)throw error;
  if(!video)return new Response("Video record not found", {status:404});
  await supabase.from("video_stream_uploads").update({
   upload_status:ready?"ready":failed?"error":"processing",updated_at:new Date().toISOString()
  }).eq("provider_uid",uid);
  return new Response("ok",{status:200});
 }catch(error){console.error("nexora-video-webhook",error);return new Response("Webhook processing failed",{status:500});}
});
