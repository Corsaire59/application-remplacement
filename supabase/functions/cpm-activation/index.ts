const cors = {
  'Access-Control-Allow-Origin': 'https://corsaire59.github.io',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
function reply(status: number, message: string) {
  return Response.json({message}, {status, headers: cors});
}
Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response(null, {headers: cors});
  if (req.method !== 'POST') return reply(405,'Méthode refusée.');
  try {
    const {email,code,password,prenom,nom} = await req.json();
    if (![email,code,password,prenom,nom].every(v => typeof v === 'string') ||
        !/^[a-f0-9]{32}$/.test(code) || email.length>254 || password.length<12 ||
        new TextEncoder().encode(password).length>72 || !prenom.trim() || !nom.trim() ||
        prenom.length>80 || nom.length>80) return reply(400,'Vérifiez les champs. Mot de passe de 12 caractères minimum et 72 octets maximum.');
    const base=Deno.env.get('SUPABASE_URL');
    const key=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
    const headers={'Content-Type':'application/json',apikey:key,Authorization:'Bearer '+key};
    const adresse=email.trim().toLowerCase();
    const check=await fetch(base+'/rest/v1/rpc/cpm_verifier_invitation',{method:'POST',headers,body:JSON.stringify({adresse,code})});
    if (!check.ok) return reply(503,'Service temporairement indisponible.');
    const preuve=await check.json();
    if (typeof preuve !== 'string' || !preuve) return reply(403,'Invitation invalide ou expirée.');
    const created=await fetch(base+'/auth/v1/admin/users',{method:'POST',headers,body:JSON.stringify({
      email:adresse,password,email_confirm:true,user_metadata:{cpm_preuve:preuve,prenom:prenom.trim(),nom:nom.trim()}
    })});
    if (!created.ok) return reply(400,'Activation impossible. Vérifiez le code et le mot de passe.');
    return reply(201,'Compte activé. Vous pouvez vous connecter.');
  } catch { return reply(400,'Demande incorrecte ou service indisponible.'); }
});
