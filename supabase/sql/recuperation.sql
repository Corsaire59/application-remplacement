create table cpm.demandes_recuperation (
  agent uuid primary key references auth.users(id) on delete cascade,
  demandee timestamptz not null
);
revoke all on cpm.demandes_recuperation from public, anon, authenticated;
create function public.cpm_autoriser_recuperation(adresse text)
returns uuid language plpgsql security definer set search_path='' as $$
declare compte uuid;
begin
  insert into cpm.demandes_recuperation(agent,demandee)
  select id, now() from auth.users
  where lower(email)=lower(trim(adresse)) and email_confirmed_at is not null
    and deleted_at is null and coalesce(banned_until<=now(),true)
  on conflict(agent) do update set demandee=excluded.demandee
  where cpm.demandes_recuperation.demandee < now()-interval '5 minutes'
  returning agent into compte;
  return compte;
end $$;
revoke all on function public.cpm_autoriser_recuperation(text) from public,anon,authenticated;
grant execute on function public.cpm_autoriser_recuperation(text) to service_role;
