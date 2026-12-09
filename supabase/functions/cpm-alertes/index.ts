const site='https://corsaire59.github.io/application-remplacement/';
Deno.serve(async(req:Request)=>{
  if(req.method!=='POST') return new Response(null,{status:405});
  const token=req.headers.get('x-cpm-worker') || '';
  if(!/^[a-f0-9-]{36}$/.test(token)) return new Response(null,{status:403});
  const key=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const resend=Deno.env.get('RESEND_API_KEY');
  if(!resend) return new Response(null,{status:503});
  function rpc(name:string,body:unknown) {
    return fetch(Deno.env.get('SUPABASE_URL')+'/rest/v1/rpc/'+name,{method:'POST',headers:{
      apikey:key,Authorization:'Bearer '+key,'Content-Type':'application/json'
    },body:JSON.stringify(body)});
  }
  const batch=await rpc('cpm_lot',{jeton:token});
  if(!batch.ok) return new Response(null,{status:403});
  let sent=0;
  for(const item of await batch.json()) {
    const response=await fetch('https://api.resend.com/emails',{method:'POST',headers:{
      Authorization:'Bearer '+resend,'Content-Type':'application/json','Idempotency-Key':'cpm-message-'+item.id
    },body:JSON.stringify({from:'Application Remplacement <notifications@remplacement-agent.fr>',to:[item.adresse],
      subject:item.sujet,text:item.detail+'\n\nConsultez l’application de Maubeuge pour les détails.\n'+site})});
    if(response.ok) {
      const ack=await rpc('cpm_livre',{envoi:item.id,bail:item.lot});
      if(!ack.ok) return new Response(null,{status:503});
      sent++;
    } else if(response.status===429 || response.status>=500) break;
    await new Promise(resolve=>setTimeout(resolve,600));
  }
  return Response.json({envoyes:sent});
});
