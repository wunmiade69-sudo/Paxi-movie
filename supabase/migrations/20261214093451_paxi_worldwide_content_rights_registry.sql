-- PAXI Phase 6: worldwide content rights registry.
-- Licence registry only; publishing/playback enforcement is implemented in a later step.

create table public.content_rights (
  id uuid primary key default gen_random_uuid(),
  content_type text not null check (content_type in ('movie', 'series', 'episode')),
  movie_id uuid references public.movies(id) on delete restrict,
  series_id uuid references public.series(id) on delete restrict,
  episode_id uuid references public.episodes(id) on delete restrict,
  rights_holder text not null check (length(btrim(rights_holder)) between 2 and 200),
  licensor_name text check (licensor_name is null or length(btrim(licensor_name)) between 2 and 200),
  licence_reference text not null check (length(btrim(licence_reference)) between 2 and 200),
  licence_document_asset_id uuid references public.media_assets(id) on delete set null,
  territory_mode text not null default 'worldwide'
    check (territory_mode in ('worldwide', 'allowlist', 'blocklist')),
  licence_starts_at timestamptz not null,
  licence_expires_at timestamptz,
  status text not null default 'draft'
    check (status in ('draft', 'pending_review', 'approved', 'suspended', 'expired', 'revoked')),
  review_notes text check (review_notes is null or length(review_notes) <= 6000),
  created_by uuid references public.profiles(id) on delete set null,
  approved_by uuid references public.profiles(id) on delete set null,
  approved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint content_rights_exactly_one_content check (
    (content_type = 'movie' and movie_id is not null and series_id is null and episode_id is null)
    or (content_type = 'series' and series_id is not null and movie_id is null and episode_id is null)
    or (content_type = 'episode' and episode_id is not null and movie_id is null and series_id is null)
  ),
  constraint content_rights_valid_licence_period check (
    licence_expires_at is null or licence_expires_at > licence_starts_at
  ),
  constraint content_rights_approval_metadata check (
    (status = 'approved' and approved_at is not null and approved_by is not null)
    or status <> 'approved'
  )
);

comment on table public.content_rights is
  'Admin-managed licence records for PAXI movies, series and episodes. Rights are distinct from monetization/access tiers.';
comment on column public.content_rights.territory_mode is
  'worldwide = all countries except blocklisted rows; allowlist = only listed countries; blocklist = all except listed countries.';
comment on column public.content_rights.licence_document_asset_id is
  'Optional supporting agreement stored as a private admin-controlled media asset; never a public URL.';

create index content_rights_movie_idx on public.content_rights(movie_id) where movie_id is not null;
create index content_rights_series_idx on public.content_rights(series_id) where series_id is not null;
create index content_rights_episode_idx on public.content_rights(episode_id) where episode_id is not null;
create index content_rights_status_period_idx on public.content_rights(status, licence_starts_at, licence_expires_at);

create table public.content_rights_territories (
  id uuid primary key default gen_random_uuid(),
  content_rights_id uuid not null references public.content_rights(id) on delete cascade,
  country_code text not null check (country_code ~ '^[A-Z]{2}$'),
  created_at timestamptz not null default now(),
  constraint content_rights_territories_unique_country unique (content_rights_id, country_code)
);
comment on table public.content_rights_territories is
  'ISO 3166-1 alpha-2 territory entries. Interpret as included countries for allowlist, excluded countries for worldwide/blocklist.';
create index content_rights_territories_country_idx on public.content_rights_territories(country_code);

create table public.content_rights_permissions (
  id uuid primary key default gen_random_uuid(),
  content_rights_id uuid not null references public.content_rights(id) on delete cascade,
  permission_type text not null check (permission_type in ('streaming', 'download', 'preview', 'advertising')),
  is_granted boolean not null default false,
  conditions text check (conditions is null or length(conditions) <= 4000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint content_rights_permissions_unique_type unique (content_rights_id, permission_type)
);
comment on table public.content_rights_permissions is
  'Explicit per-licence permissions. Missing permission rows must be treated as not granted.';

alter table public.content_rights enable row level security;
alter table public.content_rights_territories enable row level security;
alter table public.content_rights_permissions enable row level security;

create policy content_rights_admin_manage on public.content_rights
  for all to authenticated using (private.is_admin()) with check (private.is_admin());
create policy content_rights_territories_admin_manage on public.content_rights_territories
  for all to authenticated using (private.is_admin()) with check (private.is_admin());
create policy content_rights_permissions_admin_manage on public.content_rights_permissions
  for all to authenticated using (private.is_admin()) with check (private.is_admin());

revoke all on public.content_rights from anon;
revoke all on public.content_rights_territories from anon;
revoke all on public.content_rights_permissions from anon;
grant select, insert, update, delete on public.content_rights to authenticated, service_role;
grant select, insert, update, delete on public.content_rights_territories to authenticated, service_role;
grant select, insert, update, delete on public.content_rights_permissions to authenticated, service_role;
