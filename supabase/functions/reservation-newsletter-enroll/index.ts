import {createClient} from 'npm:@supabase/supabase-js@2.57.0';

const respond=(payload:unknown,status=200)=>new Response(JSON.stringify(payload),{
  status,headers:{'Content-Type':'application/json','Cache-Control':'no-store'}
});
function equalTokens(a:string,b:string){
 if(a.length<50||a.length!==b.length)return false;
 let mismatch=0;
 for(let i=0;i<a.length;i++)mismatch|=a.charCodeAt(i)^b.charCodeAt(i);
 return mismatch===0;
}
Deno.serve(async request=>{
 if(request.method!=='POST')return respond({ok:false,error:'method_not_allowed'},405);
 const secret=Deno.env.get('RESERVATION_NEWSLETTER_TOKEN')||'';
 if(!secret||secret.length<50)return respond({ok:false,error:'not_configured'},503);
 if(!equalTokens(request.headers.get('x-reservation-newsletter-token')||'',secret))
  return respond({ok:false,error:'unauthorized'},401);
 let body:any;
 try{
   const raw=await request.text();
   if(raw.length>3000)return respond({ok:false,error:'too_large'},413);
   body=JSON.parse(raw);
   if(!body||Array.isArray(body)||typeof body!=='object')throw Error('payload');
 }catch{return respond({ok:false,error:'bad_payload'},400);}
 const url=Deno.env.get('SUPABASE_URL')||'';
 const key=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')||'';
 if(!url||!key)return respond({ok:false,error:'service_unavailable'},503);
 const db=createClient(url,key,{auth:{persistSession:false,autoRefreshToken:false}});
 const {data,error}=await db.rpc('reservation_newsletter_enroll',{
   p_order_id:body.order_id,p_name:body.name,p_email:body.email,
   p_consent_version:body.consent_version,p_consent_at:body.consent_at
 });
 if(error)return respond({ok:false,error:error.code==='22023'?'invalid_consent':'enrollment_unavailable'},error.code==='22023'?422:503);
 if(!['subscribed','already_subscribed','suppressed'].includes(data))
  return respond({ok:false,error:'unknown_status'},503);
 return respond({ok:true,status:data});
});
