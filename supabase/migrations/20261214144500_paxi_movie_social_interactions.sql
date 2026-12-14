-- PAXI community interactions: likes summary and moderated movie comments.
-- Existing movie_likes rows are retained. Counts are exposed through a narrow
-- authenticated RPC so other members' profile IDs are never exposed.

create table if not exists public.movie_comments (
  id uuid primary key default gen_random_uuid(),
  movie_id uuid not null references public.movies(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 1000),
  status text not null default 'published'
    check (status in ('published', 'hidden')),
  created_at timestamptz not null default now()
);

create index if not exists movie_comments_movie_created_idx
  on public.movie_comments (movie_id, created_at desc, id desc)
  where status = 'published';

alter table public.movie_comments enable row level security;

revoke all on public.movie_comments from anon, public;
grant select, insert, update, delete on public.movie_comments to authenticated;

drop policy if exists movie_comments_published_read on public.movie_comments;
create policy movie_comments_published_read
  on public.movie_comments for select to authenticated
  using (status = 'published' or private.is_admin());

drop policy if exists movie_comments_insert_own on public.movie_comments;
create policy movie_comments_insert_own
  on public.movie_comments for insert to authenticated
  with check (
    status = 'published'
    and profile_id in (
      select p.id from public.profiles p where p.user_id = auth.uid()
    )
  );

drop policy if exists movie_comments_delete_own on public.movie_comments;
create policy movie_comments_delete_own
  on public.movie_comments for delete to authenticated
  using (
    profile_id in (
      select p.id from public.profiles p where p.user_id = auth.uid()
    )
  );

drop policy if exists movie_comments_admin_manage on public.movie_comments;
create policy movie_comments_admin_manage
  on public.movie_comments for all to authenticated
  using (private.is_admin())
  with check (private.is_admin());

-- Replace the broad legacy policy with authenticated, owner-scoped operations.
drop policy if exists movie_likes_own on public.movie_likes;
revoke all on public.movie_likes from anon, public;
grant select, insert, delete on public.movie_likes to authenticated;

drop policy if exists movie_likes_read_own on public.movie_likes;
create policy movie_likes_read_own
  on public.movie_likes for select to authenticated
  using (
    profile_id in (
      select p.id from public.profiles p where p.user_id = auth.uid()
    )
  );

drop policy if exists movie_likes_insert_own on public.movie_likes;
create policy movie_likes_insert_own
  on public.movie_likes for insert to authenticated
  with check (
    profile_id in (
      select p.id from public.profiles p where p.user_id = auth.uid()
    )
  );

drop policy if exists movie_likes_delete_own on public.movie_likes;
create policy movie_likes_delete_own
  on public.movie_likes for delete to authenticated
  using (
    profile_id in (
      select p.id from public.profiles p where p.user_id = auth.uid()
    )
  );

create or replace function public.get_movie_social_summary(p_movie_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = public, pg_temp
as $function$
  select jsonb_build_object(
    'like_count', (
      select count(*) from public.movie_likes ml
      where ml.movie_id = p_movie_id
    ),
    'comment_count', (
      select count(*) from public.movie_comments mc
      where mc.movie_id = p_movie_id and mc.status = 'published'
    ),
    'liked_by_user', exists (
      select 1
      from public.movie_likes ml
      join public.profiles p on p.id = ml.profile_id
      where ml.movie_id = p_movie_id and p.user_id = auth.uid()
    )
  )
  where exists (
    select 1 from public.movies m
    where m.id = p_movie_id
      and m.status = 'published'
      and m.is_published = true
  );
$function$;

create or replace function public.get_movie_comments(
  p_movie_id uuid,
  p_limit integer default 20
)
returns jsonb
language sql
stable
security definer
set search_path = public, pg_temp
as $function$
  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', visible.id,
        'body', visible.body,
        'created_at', visible.created_at,
        'display_name', visible.display_name,
        'avatar_url', visible.avatar_url
      )
      order by visible.created_at desc, visible.id desc
    ),
    '[]'::jsonb
  )
  from (
    select
      mc.id,
      mc.body,
      mc.created_at,
      coalesce(nullif(btrim(p.display_name), ''), 'PAXI member') as display_name,
      p.avatar_url
    from public.movie_comments mc
    join public.profiles p on p.id = mc.profile_id
    join public.movies m on m.id = mc.movie_id
    where mc.movie_id = p_movie_id
      and mc.status = 'published'
      and m.status = 'published'
      and m.is_published = true
    order by mc.created_at desc, mc.id desc
    limit greatest(1, least(coalesce(p_limit, 20), 50))
  ) as visible;
$function$;

revoke all on function public.get_movie_social_summary(uuid) from public, anon;
revoke all on function public.get_movie_comments(uuid, integer) from public, anon;
grant execute on function public.get_movie_social_summary(uuid) to authenticated;
grant execute on function public.get_movie_comments(uuid, integer) to authenticated;
