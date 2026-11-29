import { createClient } from "npm:@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS"};
const json=(b:unknown,s=200)=>new Response(JSON.stringify(b),{status:s,headers:{...cors,"Content-Type":"application/json"}});
Deno.serve(async req=>{
 if(req.method==="OPTIONS") return new Response("ok",{headers:cors});
 if(req.method!=="POST") return json({error:"Method not allowed"},405);
 const url=Deno.env.get("SUPABASE_URL"),anon=Deno.env.get("SUPABASE_ANON_KEY"),key=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
 if(!url||!anon||!key) return json({error:"Server is not configured"},500);
 const token=(req.headers.get("Authorization")??"").replace(/^Bearer\s+/i,"");
 const auth=createClient(url,anon),{data:user,error}=await auth.auth.getUser(token);
 if(error||!user.user) return json({error:"Authentication required"},401);
 const body=await req.json().catch(()=>null),offerId=String(body?.offer_id??"");
 if(!/^[0-9a-f-]{36}$/i.test(offerId)) return json({error:"Valid offer_id required"},400);
 const admin=createClient(url,key,{auth:{persistSession:false,autoRefreshToken:false}}),uid=user.user.id;
 const {data:verified}=await admin.from("responder_verifications").select("status").eq("user_id",uid).maybeSingle();
 if(verified?.status!=="approved") return json({error:"Approved responder required"},403);
 const {data:offer}=await admin.from("responder_offers").select("id,emergency_id,status").eq("id",offerId).eq("responder_id",uid).maybeSingle();
 if(!offer||offer.status!=="accepted") return json({error:"Accepted offer not found"},404);
 const {data:session}=await admin.from("emergency_sessions").select("id,user_id,status").eq("id",offer.emergency_id).maybeSingle();
 if(!session||session.status!=="responder_assigned") return json({error:"Emergency is no longer active"},409);
 const {data:access,error:saveError}=await admin.from("incident_location_access").upsert({
  emergency_id:session.id,woman_user_id:session.user_id,responder_user_id:uid,status:"pending",
  requested_at:new Date().toISOString(),decided_at:null,expires_at:new Date(Date.now()+30*60*1000).toISOString()
 },{onConflict:"emergency_id,responder_user_id"}).select("id,status,expires_at").single();
 if(saveError||!access) return json({error:"Could not request permission"},500);
 await admin.from("notification_outbox").insert({user_id:session.user_id,event_type:"location_consent_request",channel:"fcm_push",payload:{title:"Location access requested",message:"An accepted responder is requesting your live location. Open HER-NET to allow or deny.",incident_id:session.id,access_request_id:access.id}});
 return json({requested:true,access_request:access});
});
