-- Reference SQL for the GISAM encrypted diary storage.
-- Applied to hosted project Gisam on 2026-12-04.
-- The tables intentionally have no client policies: only the trusted backend
-- using the server-side secret key may access them. Never ship that key in Flutter.

create table if not exists gisam.diary_keyrings (
  user_id text primary key check (length(btrim(user_id)) > 0),
  wrapped_key text not null,
  wrap_nonce text not null,
  kdf_salt text not null,
  kdf_iterations integer not null check (kdf_iterations between 100000 and 2000000),
  key_version smallint not null default 1 check (key_version = 1),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists gisam.diary_entries (
  id uuid primary key default gen_random_uuid(),
  user_id text not null check (length(btrim(user_id)) > 0),
  ciphertext text not null,
  nonce text not null,
  key_version smallint not null default 1 check (key_version = 1),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, id)
);

create index if not exists diary_entries_owner_updated_idx
  on gisam.diary_entries (user_id, updated_at desc);

alter table gisam.diary_keyrings enable row level security;
alter table gisam.diary_entries enable row level security;

revoke all on gisam.diary_keyrings from public, anon, authenticated;
revoke all on gisam.diary_entries from public, anon, authenticated;
grant usage on schema gisam to service_role;
grant all on gisam.diary_keyrings to service_role;
grant all on gisam.diary_entries to service_role;

comment on table gisam.diary_keyrings is
  'GISAM E2E diary key envelopes. Contains only a passphrase-wrapped random data key; never plaintext diary keys.';
comment on table gisam.diary_entries is
  'GISAM end-to-end encrypted diary. ciphertext and nonce only; no plaintext or AI access.';
