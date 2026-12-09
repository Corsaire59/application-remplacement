-- Retour du schéma après retour du site au commit b0d96f7.
-- Les comptes, annonces, photos, invitations et journaux sont conservés.
do $$begin if exists(select from pg_namespace where nspname='cron') then
 perform cron.unschedule(jobid) from cron.job where jobname='cpm-alertes';
end if; end$$;
drop trigger if exists cpm_evenement on public.demandes;
drop trigger if exists cpm_identite on public.demandes;
drop trigger if exists cpm_invitation on auth.users;
drop trigger if exists cpm_profil on auth.users;
drop policy if exists profils_lire on public.profils;
drop policy if exists profil_photo on public.profils;
drop policy if exists annonces_lire on public.demandes;
drop policy if exists annonces_publier on public.demandes;
drop policy if exists annonces_prendre on public.demandes;
drop policy if exists annonces_supprimer on public.demandes;
drop policy if exists avatar_lire on storage.objects;
drop policy if exists avatar_ajout on storage.objects;
drop policy if exists avatar_modifier on storage.objects;
create policy "Modifier son profil" on public.profils for update using(auth.uid()=id) with check(auth.uid()=id);
create policy "Ajout" on public.profils for insert with check(true);
create policy "Lecture" on public.profils for select using(true);
create policy "Enable delete access" on public.demandes for delete using(true);
create policy "Enable update access" on public.demandes for update using(true);
create policy "Enable read access" on public.demandes for select using(true);
create policy "Enable insert for authenticated users only" on public.demandes for insert with check(true);
create policy "Allow public read 1oj01fe_0" on storage.objects for select using(true);
create policy "Allow authenticated uploads 1oj01fe_2" on storage.objects for update using(auth.role()='authenticated');
create policy "Allow authenticated uploads 1oj01fe_1" on storage.objects for insert with check(auth.role()='authenticated');
create policy "Allow authenticated uploads 1oj01fe_0" on storage.objects for select using(auth.role()='authenticated');
grant select,insert,update,delete,truncate,references,trigger on public.demandes,public.profils to authenticated,anon;
drop function public.cpm_statut(),public.cpm_gestion(text,text,boolean),public.cpm_verifier_invitation(text,text),public.cpm_lot(uuid),public.cpm_livre(bigint,uuid);
revoke all on schema cpm from authenticated;
alter schema cpm rename to cpm_archive_20261209;
