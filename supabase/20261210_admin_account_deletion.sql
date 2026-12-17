-- Atomic account-data cleanup for the protected GISAM admin endpoint.
-- The backend calls this only after verifying administrator permissions.
begin;

create or replace function gisam.delete_account_data(p_account_id text)
returns boolean
language plpgsql
security invoker
set search_path = pg_catalog, gisam
as $$
declare
  fk record;
  v_deleted integer;
  v_email text;
begin
  if p_account_id is null or length(btrim(p_account_id)) = 0 then
    raise exception 'Invalid account id';
  end if;
  select email into v_email from gisam.accounts where id = p_account_id;
  if v_email is null then
    return false;
  end if;

  -- First clear records linked to the legacy profile (progress, missions,
  -- friendships and memory). These tables reference profiles, not accounts.
  for fk in
    select child_ns.nspname as child_schema,
           child.relname as child_table,
           child_col.attname as child_column
    from pg_constraint c
    join pg_class parent on parent.oid = c.confrelid
    join pg_namespace parent_ns on parent_ns.oid = parent.relnamespace
    join pg_class child on child.oid = c.conrelid
    join pg_namespace child_ns on child_ns.oid = child.relnamespace
    join pg_attribute child_col
      on child_col.attrelid = child.oid
     and child_col.attnum = c.conkey[1]
    join pg_attribute parent_col
      on parent_col.attrelid = parent.oid
     and parent_col.attnum = c.confkey[1]
    where c.contype = 'f'
      and parent_ns.nspname = 'gisam'
      and parent.relname = 'profiles'
      and parent_col.attname = 'user_id'
      and child_ns.nspname = 'gisam'
      and child.relname <> 'profiles'
      and array_length(c.conkey, 1) = 1
  loop
    execute format(
      'delete from %I.%I where %I::text = $1',
      fk.child_schema, fk.child_table, fk.child_column
    ) using p_account_id;
  end loop;
  delete from gisam.profiles where user_id = p_account_id;

  -- Clear records linked directly to the GISAM account.
  for fk in
    select child_ns.nspname as child_schema,
           child.relname as child_table,
           child_col.attname as child_column
    from pg_constraint c
    join pg_class parent on parent.oid = c.confrelid
    join pg_namespace parent_ns on parent_ns.oid = parent.relnamespace
    join pg_class child on child.oid = c.conrelid
    join pg_namespace child_ns on child_ns.oid = child.relnamespace
    join pg_attribute child_col
      on child_col.attrelid = child.oid
     and child_col.attnum = c.conkey[1]
    join pg_attribute parent_col
      on parent_col.attrelid = parent.oid
     and parent_col.attnum = c.confkey[1]
    where c.contype = 'f'
      and parent_ns.nspname = 'gisam'
      and parent.relname = 'accounts'
      and parent_col.attname = 'id'
      and child_ns.nspname = 'gisam'
      and child.relname <> 'accounts'
      and array_length(c.conkey, 1) = 1
  loop
    execute format(
      'delete from %I.%I where %I::text = $1',
      fk.child_schema, fk.child_table, fk.child_column
    ) using p_account_id;
  end loop;

  -- Encrypted diary tables intentionally have no FK to accounts.
  delete from gisam.diary_entries where user_id = p_account_id;
  delete from gisam.diary_keyrings where user_id = p_account_id;

  -- accounts.email references usuarios.email, so remove the account first.
  delete from gisam.accounts where id = p_account_id;
  get diagnostics v_deleted = row_count;
  if v_deleted <> 1 then
    return false;
  end if;
  -- Legacy registration table is referenced by accounts.email.
  delete from gisam.usuarios where email = v_email;
  return true;
end;
$$;

revoke all on function gisam.delete_account_data(text) from public, anon, authenticated;
grant execute on function gisam.delete_account_data(text) to service_role;
grant usage on schema gisam to service_role;

commit;
