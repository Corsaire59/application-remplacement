// Clé anonyme publique du projet, requise par la passerelle JWT des fonctions.
const CPM_PUBLIC_GATEWAY_KEY='eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImRtdHNicmx4a292bXpqZXFzZnJsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzgwODQxOTIsImV4cCI6MjA5MzY2MDE5Mn0.JmTHNRsSuW0PcPq6k8Kb7fOAXwUv8HF0Q-8LMBGgr2Q';
let estAdmin = false;
const element = id => document.getElementById(id);
function viderAdministration() {
  estAdmin = false;
  element('adminBox').hidden = true;
  element('adminBox').open = false;
  for (const id of ['adminUsers','adminLog','inviteResult']) element(id).replaceChildren();
}
async function autoriserSession() {
  const {data,error} = await client.rpc('cpm_statut');
  if (error || !data?.actif) {
    await deconnexion();
    alert(error ? 'Impossible de vérifier les droits. Réessaie dans un instant.' : 'Compte inactif. Contacte l’administrateur.');
    return false;
  }
  estAdmin = data.admin === true;
  element('adminBox').hidden = !estAdmin;
  return true;
}
async function gerer(operation,cible='',valeur=null) {
  const {data,error}=await client.rpc('cpm_gestion',{operation,cible,valeur});
  if(error) throw Error(error.message);
  return data;
}
function ligne(parent,tag,texte) {
  const node=document.createElement(tag);
  node.textContent=texte;
  parent.append(node);
  return node;
}
async function actualiserAdmin() {
  const compte=utilisateurConnecte?.id;
  const data=await gerer('liste');
  if(!estAdmin || compte!==utilisateurConnecte?.id) return;
  element('alertsEnabled').checked=data.alertes;
  const users=element('adminUsers');
  users.replaceChildren();
  for(const u of data.comptes) {
    const row=ligne(users,'div','');
    ligne(row,'p',(u.nom.trim()||u.email)+' · '+u.email+(u.suspendu?' · Suspendu':''));
    if(u.id===compte) continue;
    for(const [label,action] of [[u.suspendu?'Réactiver':'Suspendre',u.suspendu?'reactiver':'suspendre'],['Supprimer','supprimer']]) {
      const btn=ligne(row,'button',label);
      btn.className='btn '+(action==='supprimer'?'btn-red':'btn-blue');
      btn.onclick=async()=>{
        if(!confirm(label+' le compte '+u.email+' ?'+(action==='supprimer'?' Cette suppression est définitive.':''))) return;
        btn.disabled=true;
        try {await gerer(action,u.id); await actualiserAdmin();} catch(e){alert(e.message);btn.disabled=false;}
      };
    }
  }
  const log=element('adminLog');
  log.replaceChildren();
  for(const event of data.journal) ligne(log,'li',new Date(event.moment).toLocaleString('fr-FR')+' — '+event.action+' · '+event.cible);
}
element('adminBox').ontoggle=()=>{if(estAdmin && element('adminBox').open) actualiserAdmin().catch(e=>alert(e.message));};
element('alertsEnabled').onchange=async e=>{
  const box=e.target;
  box.disabled=true;
  try {await gerer('alertes','',box.checked);await actualiserAdmin();} catch(err){box.checked=!box.checked;alert(err.message);}
  finally{box.disabled=false;}
};
element('inviteForm').onsubmit=async e=>{
  e.preventDefault();
  const btn=e.target.querySelector('button');
  btn.disabled=true;
  try {
    const adresse=element('inviteEmail').value.trim();
    const code=await gerer('inviter',adresse);
    const msg='Ton code individuel pour les Remplacements de Maubeuge est '+code+'. Il expire dans 24 heures. Ouvre https://corsaire59.github.io/application-remplacement/ et choisis « J’ai reçu mon code provisoire » pour définir ton mot de passe.';
    const result=element('inviteResult');result.replaceChildren();
    ligne(result,'p','Code valable 24 heures : '+code);
    const lien=ligne(result,'a','Ouvrir mon mail pour transmettre le code');
    lien.href='mailto:'+encodeURIComponent(adresse)+'?subject=Accès%20Remplacements%20Maubeuge&body='+encodeURIComponent(msg);
    await actualiserAdmin();
  } catch(err){alert(err.message);}finally{btn.disabled=false;}
};
element('activationForm').onsubmit=async e=>{
  e.preventDefault();
  const form=e.target, btn=form.querySelector('button');btn.disabled=true;
  try {
    const email=element('registerEmail').value.trim();
    const res=await fetch(SUPABASE_URL+'/functions/v1/cpm-activation',{method:'POST',
      headers:{'Content-Type':'application/json',apikey:SUPABASE_KEY,Authorization:'Bearer '+CPM_PUBLIC_GATEWAY_KEY},
      body:JSON.stringify({email,code:element('registerCode').value.trim(),password:element('registerPassword').value,prenom:element('prenom').value,nom:element('nom').value})});
    const result=await res.json();
    if(!res.ok) throw Error(result.message || 'Activation impossible.');
    form.reset();form.closest('details').open=false;element('loginEmail').value=email;
    element('loginPassword').focus();alert(result.message);
  } catch(err){alert(err.message);}finally{btn.disabled=false;}
};
verifierSession();
