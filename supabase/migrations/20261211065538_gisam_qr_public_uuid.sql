begin;

alter table gisam.accounts
  add column if not exists public_uuid uuid;

update gisam.accounts
set public_uuid = gen_random_uuid()
where public_uuid is null;

alter table gisam.accounts
  alter column public_uuid set default gen_random_uuid(),
  alter column public_uuid set not null;

create unique index if not exists accounts_public_uuid_unique
  on gisam.accounts (public_uuid);

comment on column gisam.accounts.public_uuid is
  'Stable public UUID for GISAM friend discovery and QR invitations. Firebase UID remains private and separately linked.';

commit;
