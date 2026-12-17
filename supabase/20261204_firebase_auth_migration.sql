-- GISAM Firebase Authentication bridge.
-- Applied to Supabase project wyzxpluaqafofzpxhpsw on 2026-12-04.
-- Keeps existing GISAM account IDs stable; Firebase UID is a separate unique key.
begin;

alter table gisam.accounts
  add column if not exists firebase_uid text;

create unique index if not exists accounts_firebase_uid_unique
  on gisam.accounts (firebase_uid)
  where firebase_uid is not null;

comment on column gisam.accounts.firebase_uid is
  'Verified Firebase Authentication UID linked to this GISAM account. Internal GISAM account id remains stable for existing data.';

commit;
