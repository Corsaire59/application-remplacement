const cors = {
  'Access-Control-Allow-Origin': 'https://corsaire59.github.io',
  'Access-Control-Allow-Headers': 'content-type, authorization, apikey',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Cache-Control': 'no-store'
};
const page = 'https://corsaire59.github.io/application-remplacement/recuperation.html';
async function envoyer(email: string, agent: string, headers: HeadersInit, base: string) {
  const link = await fetch(base+'/auth/v1/admin/generate_link', {
    method:'POST', headers, body:JSON.stringify({type:'recovery',email})
  });
  if (!link.ok) throw Error('Génération du lien : '+link.status);
  const data = await link.json();
  if (data.id !== agent || data.email?.toLowerCase() !== email || !data.hashed_token) throw Error('Réponse Auth inattendue');
  const url = page+'#recuperation='+encodeURIComponent(data.hashed_token);
  const sent = await fetch('https://api.resend.com/emails',{
    method:'POST', headers:{'Content-Type':'application/json',Authorization:'Bearer '+Deno.env.get('RESEND_API_KEY')},
    body:JSON.stringify({from:'Remplacements Maubeuge <notifications@remplacement-agent.fr>',to:[email],
      subject:'Choisir un nouveau mot de passe — Remplacements Maubeuge',
      text:'Tu as demandé à réinitialiser ton mot de passe. Ouvre ce lien personnel pour en choisir un nouveau :\n\n'+url+'\n\nSi tu n’as pas fait cette demande, ignore ce mail. Ton mot de passe reste le même.'})
  });
  if (!sent.ok) throw Error('Remise Resend : '+sent.status);
}
Deno.serve(async req=>{
  if(req.method==='OPTIONS') return new Response(null,{headers:cors});
  if(req.method!=='POST') return new Response(null,{status:405,headers:cors});
  const email=await req.json().then(b=>typeof b.email==='string'?b.email.trim().toLowerCase():'').catch(()=>'');
  if(email.length>254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return new Response(null,{status:400,headers:cors});
  const base=Deno.env.get('SUPABASE_URL')!;
  const key=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const headers={'Content-Type':'application/json',apikey:key,Authorization:'Bearer '+key};
  const check=await fetch(base+'/rest/v1/rpc/cpm_autoriser_recuperation',{method:'POST',headers,body:JSON.stringify({adresse:email})});
  if(!check.ok) return new Response(null,{status:503,headers:cors});
  const agent=await check.json();
  if(agent) EdgeRuntime.waitUntil(envoyer(email,agent,headers,base).catch(e=>console.error(e.message)));
  return new Response(null,{status:202,headers:cors});
});
