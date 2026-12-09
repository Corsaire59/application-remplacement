create schema cpm;
revoke all on schema cpm from public, anon, authenticated;
grant usage on schema cpm to authenticated;
alter default privileges in schema cpm revoke execute on functions from public;

create table cpm.config (
 singleton boolean primary key default true check(singleton),
 admin_id uuid not null,
 alertes boolean not null default true,
 worker_token uuid not null default gen_random_uuid()
);
insert into cpm.config(admin_id) values ((select id from auth.users where lower(email)='day59132@gmail.com' and email_confirmed_at is not null));
create table cpm.invitations(email text primary key, empreinte bytea not null, preuve uuid not null default gen_random_uuid(), expiration timestamptz not null);
create table cpm.journal(id bigint generated always as identity primary key, moment timestamptz not null default now(), acteur uuid, action text not null, cible text);
create table cpm.envois(id bigint generated always as identity primary key, destinataire uuid not null, annonce bigint not null, sujet text not null, detail text not null, cree timestamptz not null default now(), disponible timestamptz not null default now(), essais int not null default 0, lot uuid, termine boolean not null default false);
create index on cpm.envois(disponible) where not termine;

create function cpm.actif() returns boolean language sql stable security definer set search_path='' as $$
 select exists(select from auth.users where id=auth.uid() and deleted_at is null and email_confirmed_at is not null and (banned_until is null or banned_until<=now()))
$$;
create function cpm.admin() returns boolean language sql stable security definer set search_path='' as $$
 select cpm.actif() and exists(select from cpm.config where admin_id=auth.uid())
$$;
grant execute on function cpm.actif(),cpm.admin() to authenticated;
create function cpm.gestion(operation text, cible text default '', valeur boolean default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare code text; resultat jsonb; cible_id uuid;
begin
 if not cpm.admin() then raise exception 'Accès administrateur requis'; end if;
 if operation='liste' then
 return jsonb_build_object('alertes',(select alertes from cpm.config),'comptes',(select coalesce(jsonb_agg(jsonb_build_object('id',u.id,'email',u.email,'nom',concat_ws(' ',p.prenom,p.nom),'suspendu',coalesce(u.banned_until>now(),false)) order by p.nom,p.prenom),'[]') from auth.users u left join public.profils p on p.id=u.id where u.deleted_at is null),'journal',(select coalesce(jsonb_agg(to_jsonb(j) order by j.id desc),'[]') from (select hist.id,hist.moment,hist.action,hist.cible from cpm.journal hist order by hist.id desc limit 100) j));
 elsif operation='inviter' then
 cible:=lower(trim(cible));
 if cible !~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$' or length(cible)>254 or exists(select from auth.users where lower(email)=cible) then raise exception 'Adresse invalide ou déjà inscrite'; end if;
 code:=replace(gen_random_uuid()::text,'-','');
 insert into cpm.invitations(email,empreinte,expiration) values(cible,sha256(convert_to(code,'UTF8')),now()+interval '24 hours') on conflict(email) do update set empreinte=excluded.empreinte, preuve=excluded.preuve, expiration=excluded.expiration;
 resultat:=to_jsonb(code);
 elsif operation='alertes' and valeur is not null then
 update cpm.config set alertes=valeur;
 if not valeur then update cpm.envois set termine=true where sujet='Nouvelle annonce de remplacement' and not termine; end if;
 cible:=case when valeur then 'activées' else 'désactivées' end;
 elsif operation in ('suspendre','reactiver','supprimer') then
 cible_id:=cible::uuid;
 if cible_id=auth.uid() then raise exception 'Compte administrateur protégé'; end if;
 select email into strict cible from auth.users where id=cible_id for update;
 if operation='supprimer' then
 delete from public.profils where id=cible_id;
 delete from auth.users where id=cible_id;
 else
 update auth.users set banned_until=case when operation='suspendre' then '2099-12-31 00:00:00+00'::timestamptz else null end where id=cible_id;
 if operation='suspendre' then delete from auth.sessions where user_id=cible_id; end if;
 end if;
 else raise exception 'Action inconnue'; end if;
 insert into cpm.journal(acteur,action,cible) values(auth.uid(),operation,cible);
 return coalesce(resultat,'true'::jsonb);
end $$;
grant execute on function cpm.gestion(text,text,boolean) to authenticated;
create function public.cpm_gestion(operation text,cible text default '',valeur boolean default null) returns jsonb language sql security invoker set search_path='' as $$ select cpm.gestion(operation,cible,valeur) $$;
create function public.cpm_statut() returns jsonb language sql security invoker set search_path='' as $$ select jsonb_build_object('actif',cpm.actif(),'admin',cpm.admin()) $$;
revoke all on function public.cpm_gestion(text,text,boolean),public.cpm_statut() from public,anon;
grant execute on function public.cpm_gestion(text,text,boolean),public.cpm_statut() to authenticated;

create function cpm.inscrire() returns trigger language plpgsql security definer set search_path='' as $$
begin
 delete from cpm.invitations where email=lower(new.email) and expiration>now() and preuve::text=new.raw_user_meta_data->>'cpm_preuve';
 if not found then raise exception 'Invitation requise'; end if;
 new.raw_user_meta_data:=new.raw_user_meta_data-'cpm_preuve';
 return new;
end $$;
create trigger cpm_invitation before insert on auth.users for each row execute function cpm.inscrire();
create function cpm.profil() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.profils(id,email,prenom,nom) values(new.id,new.email,new.raw_user_meta_data->>'prenom',new.raw_user_meta_data->>'nom');
 insert into cpm.journal(action,cible) values('activation',new.email);
 return new;
end $$;
create trigger cpm_profil after insert on auth.users for each row execute function cpm.profil();
create function public.cpm_verifier_invitation(adresse text,code text) returns uuid language sql security definer set search_path='' as $$
 select preuve from cpm.invitations where email=lower(adresse) and expiration>now() and empreinte=sha256(convert_to(code,'UTF8'))
$$;
revoke all on function public.cpm_verifier_invitation(text,text) from public,anon,authenticated;
grant execute on function public.cpm_verifier_invitation(text,text) to service_role;

alter table public.profils enable row level security;
alter table public.demandes enable row level security;
drop policy "Modifier son profil" on public.profils;
drop policy "Ajout" on public.profils;
drop policy "Lecture" on public.profils;
drop policy "Enable delete access" on public.demandes;
drop policy "Enable update access" on public.demandes;
drop policy "Enable read access" on public.demandes;
drop policy "Enable insert for authenticated users only" on public.demandes;
revoke all on public.profils,public.demandes from public,anon,authenticated;
grant select,update(avatar_url) on public.profils to authenticated;
grant select,delete,insert(agent_id,agent_email,agent_nom,type_annonce,date_service,type_service,mode_remplacement,message,statut,pris_par,pris_par_id,pris_par_email),update(statut,pris_par,pris_par_id,pris_par_email) on public.demandes to authenticated;
create policy profils_lire on public.profils for select to authenticated using ((select cpm.actif()));
create policy profil_photo on public.profils for update to authenticated using ((select cpm.actif()) and id=(select auth.uid())) with check(id=(select auth.uid()));
create policy annonces_lire on public.demandes for select to authenticated using ((select cpm.actif()));
create policy annonces_publier on public.demandes for insert to authenticated with check ((select cpm.actif()) and agent_id=(select auth.uid())::text and statut='Disponible' and pris_par is null and pris_par_id is null and pris_par_email is null);
create policy annonces_prendre on public.demandes for update to authenticated using ((select cpm.actif()) and (pris_par_id=(select auth.uid())::text or (statut='Disponible' and agent_id<>(select auth.uid())::text and coalesce(type_annonce,'besoin')='besoin'))) with check ((statut='Pris' and pris_par_id=(select auth.uid())::text) or (statut='Disponible' and pris_par_id is null and pris_par is null and pris_par_email is null));
create policy annonces_supprimer on public.demandes for delete to authenticated using ((select cpm.actif()) and (agent_id=(select auth.uid())::text or (select cpm.admin())));

create function cpm.identite_annonce() returns trigger language plpgsql security definer set search_path='' as $$
declare nom_agent text; mail_agent text;
begin
 select coalesce(nullif(trim(concat_ws(' ',p.prenom,p.nom)),''),u.email),u.email into strict nom_agent,mail_agent from auth.users u left join public.profils p on p.id=u.id where u.id=auth.uid();
 if tg_op='INSERT' then new.agent_nom:=nom_agent; new.agent_email:=mail_agent;
 elsif new.statut='Pris' and old.statut='Disponible' then new.pris_par:=nom_agent; new.pris_par_email:=mail_agent;
 elsif not(old.statut='Pris' and new.statut='Disponible' and old.pris_par_id=auth.uid()::text) then raise exception 'Changement de statut impossible'; end if;
 return new;
end $$;
create trigger cpm_identite before insert or update on public.demandes for each row execute function cpm.identite_annonce();

drop policy "Allow public read 1oj01fe_0" on storage.objects;
drop policy "Allow authenticated uploads 1oj01fe_2" on storage.objects;
drop policy "Allow authenticated uploads 1oj01fe_1" on storage.objects;
drop policy "Allow authenticated uploads 1oj01fe_0" on storage.objects;
create policy avatar_lire on storage.objects for select to authenticated using(bucket_id='avatars' and (select cpm.actif()));
create policy avatar_ajout on storage.objects for insert to authenticated with check(bucket_id='avatars' and (select cpm.actif()) and name ~ ('^'||(select auth.uid())::text||'[.][a-zA-Z0-9]{1,10}$'));
create policy avatar_modifier on storage.objects for update to authenticated using(bucket_id='avatars' and (select cpm.actif()) and name ~ ('^'||(select auth.uid())::text||'[.][a-zA-Z0-9]{1,10}$')) with check(bucket_id='avatars' and name ~ ('^'||(select auth.uid())::text||'[.][a-zA-Z0-9]{1,10}$'));

create function cpm.evenement() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_op='DELETE' then
 if cpm.admin() then insert into cpm.journal(acteur,action,cible) values(auth.uid(),'suppression annonce',old.id::text); end if;
 elsif tg_op='INSERT' then
 if (select alertes from cpm.config for share) then
 insert into cpm.envois(destinataire,annonce,sujet,detail) select id,new.id,'Nouvelle annonce de remplacement',concat_ws(' · ',case when new.type_annonce='disponibilite' then 'Agent disponible' else 'Recherche de remplaçant' end,to_char(new.date_service,'DD/MM/YYYY'),new.type_service,new.mode_remplacement) from auth.users where email_confirmed_at is not null and deleted_at is null and coalesce(banned_until<=now(),true);
 end if;
 else
 insert into cpm.envois(destinataire,annonce,sujet,detail) select id,new.id,case when new.statut='Pris' then 'Votre remplacement a trouvé preneur' else 'La prise de votre remplacement a été annulée' end,concat_ws(' · ',coalesce(new.pris_par,old.pris_par),to_char(new.date_service,'DD/MM/YYYY'),new.type_service,new.mode_remplacement) from auth.users where id::text=new.agent_id;
 end if;
 return null;
end $$;
create trigger cpm_evenement after insert or update or delete on public.demandes for each row execute function cpm.evenement();

create function public.cpm_lot(jeton uuid) returns table(id bigint, lot uuid, adresse text, sujet text, detail text) language plpgsql security definer set search_path='' as $$
begin
 if not exists(select from cpm.config where worker_token=jeton) then raise exception 'Refusé'; end if;
 update cpm.envois e set termine=true where not termine and not exists(select from auth.users u where u.id=e.destinataire and u.deleted_at is null and u.email_confirmed_at is not null and coalesce(u.banned_until<=now(),true));
 return query with selection as (
 select e.id from cpm.envois e where not e.termine and e.disponible<=now() order by e.id for update skip locked limit 15
 ), prises as (
 update cpm.envois e set essais=essais+1,disponible=now()+make_interval(mins=>least(60,2*greatest(essais,1))),lot=gen_random_uuid()
 from selection s where e.id=s.id returning e.*
 )
 select p.id,p.lot,u.email::text,p.sujet,p.detail from prises p join auth.users u on u.id=p.destinataire;
end $$;
create function public.cpm_livre(envoi bigint,bail uuid) returns void language sql security definer set search_path='' as $$
 update cpm.envois set termine=true where id=envoi and lot=bail
$$;
revoke all on function public.cpm_lot(uuid),public.cpm_livre(bigint,uuid) from public,anon,authenticated;
grant execute on function public.cpm_lot(uuid),public.cpm_livre(bigint,uuid) to service_role;
