import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS"};
const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{...cors,"Content-Type":"application/json"}});
const b64=(value:string)=>btoa(value);
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return json({error:"Method not allowed"},405);
 try{
  const auth=req.headers.get("Authorization");if(!auth)return json({error:"Sign in to upload a video."},401);
  const supabase=createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_ANON_KEY")!,{global:{headers:{Authorization:auth}},auth:{persistSession:false,autoRefreshToken:false}});
  const {data:{user},error}=await supabase.auth.getUser();if(error||!user)return json({error:"Your session is invalid. Sign in again."},401);
  const accountId=Deno.env.get("CLOUDFLARE_ACCOUNT_ID"),apiToken=Deno.env.get("CLOUDFLARE_STREAM_API_TOKEN");
  if(!accountId||!apiToken)return json({error:"Video processing is not activated. Add CLOUDFLARE_ACCOUNT_ID and CLOUDFLARE_STREAM_API_TOKEN to Supabase Edge Function secrets."},503);
  const body=await req.json(),title=String(body.title??"").trim(),fileSize=Number(body.fileSize),fileName=String(body.fileName??"video.mp4").slice(0,180);
  const maxDurationSeconds=Number(body.maxDurationSeconds??3600);
  if(title.length<1||title.length>180)return json({error:"Enter a video title (1–180 characters)."},400);
  if(!Number.isSafeInteger(fileSize)||fileSize<1||fileSize>50*1024*1024*1024)return json({error:"Video must be between 1 byte and 50 GB."},400);
  if(!Number.isInteger(maxDurationSeconds)||maxDurationSeconds<1||maxDurationSeconds>21600)return json({error:"Video duration limit must be between 1 second and 6 hours."},400);
  const metadata=[
    `name ${b64(title)}`,
    `requiresignedurls ${b64("true")}`,
    `maxdurationseconds ${b64(String(maxDurationSeconds))}`,
  ].join(",");
  const cf=await fetch(`https://api.cloudflare.com/client/v4/accounts/${accountId}/stream?direct_user=true`,{
    method:"POST",
    headers:{
      Authorization:`Bearer ${apiToken}`,
      "Tus-Resumable":"1.0.0",
      "Upload-Length":String(fileSize),
      "Upload-Metadata":metadata,
      "Upload-Creator":user.id,
    },
  });
  if(!cf.ok){const detail=await cf.text();console.error("Cloudflare TUS provisioning failed",cf.status,detail);return json({error:"Could not create a resumable video upload. Check the Cloudflare Stream account and upload allowance."},502);}
  const uploadURL=cf.headers.get("Location"),uid=cf.headers.get("stream-media-id");
  if(!uploadURL||!uid)return json({error:"Cloudflare did not return a resumable upload session."},502);
  return json({provider:"cloudflare_stream",uid,uploadURL,requiresSignedPlayback:true,maxDurationSeconds});
 }catch(error){console.error("nexora-video-upload",error);return json({error:"Unable to prepare this video upload."},500);}
});
