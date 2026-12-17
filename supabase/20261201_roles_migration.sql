-- GISAM: two-role access model.
-- Run this migration in the Supabase SQL Editor before deploying the API.
begin;

alter table gisam.accounts
  add column if not exists role text not null default 'usuario_regular';

update gisam.accounts
set role = 'usuario_regular'
where role is null or role not in ('administrador', 'usuario_regular');

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'accounts_role_allowed'
      and conrelid = 'gisam.accounts'::regclass
  ) then
    alter table gisam.accounts
      add constraint accounts_role_allowed
      check (role in ('administrador', 'usuario_regular'));
  end if;
end $$;

comment on column gisam.accounts.role is
  'GISAM role: administrador or usuario_regular. New registrations default to usuario_regular.';

commit;

-- IMPORTANT: after creating your own account, promote only that account manually:
-- update gisam.accounts
-- set role = 'administrador'
-- where email = 'TU_CORREO_DE_ADMINISTRADOR';
