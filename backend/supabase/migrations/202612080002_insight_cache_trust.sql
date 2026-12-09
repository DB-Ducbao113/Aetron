-- ADR-0001: only the effective server role can create trusted cache rows.
-- Keep historical evidence, but never certify its original writer.
begin;
set local lock_timeout = '5s';
set local statement_timeout = '60s';
set local search_path = public, pg_catalog;

lock table public.workout_ai_insights in access exclusive mode;

-- The original key constraint is required by PostgREST's conflict target.
-- Reject unexpected policies rather than silently removing unknown access rules.
do $$
declare
  p record;
  cache_table oid := 'public.workout_ai_insights'::regclass;
  cache_owner oid;
  trusted_function oid;
  has_server_rows boolean := false;
begin
  if not exists (
    select 1 from pg_catalog.pg_constraint c
    join pg_catalog.pg_index i on i.indexrelid = c.conindid
    where c.conrelid = 'public.workout_ai_insights'::regclass
      and c.conname = 'workout_ai_insights_cache_key_unique'
      and c.contype = 'u' and not c.condeferrable and c.convalidated
      and pg_catalog.pg_get_constraintdef(c.oid) = 'UNIQUE (user_id, workout_id, cache_key)'
      and i.indisunique and i.indisvalid and i.indisready
  ) then
    raise exception 'Missing equivalent workout insight cache key constraint';
  end if;

  for p in
    select polname, polcmd, polpermissive, polroles,
      pg_catalog.pg_get_expr(polqual, polrelid) as qual,
      pg_catalog.pg_get_expr(polwithcheck, polrelid) as with_check
    from pg_catalog.pg_policy
    where polrelid = 'public.workout_ai_insights'::regclass
  loop
    if not coalesce(p.polpermissive and (
      (p.polname = 'Users can view their own workout AI insights'
        and p.polcmd = 'r' and p.polroles = array[0::oid]
        and p.qual = '(auth.uid() = user_id)' and p.with_check is null)
      or (p.polname = 'Service role can insert workout AI insights'
        and p.polcmd = 'a' and p.polroles = array[0::oid]
        and p.qual is null
        and p.with_check = '((auth.uid() = user_id) OR ((auth.jwt() ->> ''role''::text) = ''service_role''::text))')
      or (p.polname = 'Authenticated owners can view associated workout AI insights'
        and p.polcmd = 'r' and p.polroles = array['authenticated'::regrole::oid]
        and p.with_check is null
        and pg_catalog.regexp_replace(p.qual, '\s+', '', 'g') =
          '((auth.uid()=user_id)AND(EXISTS(SELECT1FROMworkout_sessionswsWHERE((ws.id=workout_ai_insights.workout_id)AND(ws.user_id=workout_ai_insights.user_id)))))')
    ), false) then
      raise exception 'Unexpected workout insight cache policy: %', p.polname;
    end if;
  end loop;

  -- A marker supplied before this migration is not proof of server authority.
  -- Preserve existing server rows only on a recognizable, complete trusted
  -- reapplication. Check the *pre-existing* catalog before changing any DDL.
  if exists (
    select 1 from pg_catalog.pg_attribute
    where attrelid = cache_table and attname = 'cache_provenance' and not attisdropped
  ) then
    if not exists (
      select 1 from pg_catalog.pg_attribute a
      join pg_catalog.pg_attrdef d on d.adrelid = a.attrelid and d.adnum = a.attnum
      where a.attrelid = cache_table and a.attname = 'cache_provenance' and not a.attisdropped
        and a.atttypid = 'text'::regtype and a.attnotnull
        and pg_catalog.pg_get_expr(d.adbin, d.adrelid) = '''legacy_unverified''::text'
    ) then
      raise exception 'Unexpected workout insight provenance column';
    end if;
    execute 'select exists (select 1 from public.workout_ai_insights where cache_provenance = ''server'')'
      into has_server_rows;
  end if;

  if has_server_rows then
    select relowner into cache_owner from pg_catalog.pg_class where oid = cache_table;
    trusted_function := to_regprocedure('public.set_workout_insight_cache_key()');

    if not exists (
      select 1 from pg_catalog.pg_class c
      where c.oid = cache_table and c.relrowsecurity
        and not pg_catalog.pg_has_role('authenticated', c.relowner, 'MEMBER')
        and not pg_catalog.pg_has_role('anon', c.relowner, 'MEMBER')
    )
    or (select count(*) from pg_catalog.pg_policy where polrelid = cache_table) <> 1
    or not exists (
      -- Its exact predicate, roles and permissiveness were checked above.
      select 1 from pg_catalog.pg_policy
      where polrelid = cache_table
        and polname = 'Authenticated owners can view associated workout AI insights'
    )
    or not exists (
      select 1 from pg_catalog.pg_constraint c
      where c.conrelid = cache_table
        and c.conname = 'workout_ai_insights_cache_provenance_check'
        and c.convalidated and c.contype = 'c'
        and pg_catalog.pg_get_constraintdef(c.oid) =
          'CHECK ((cache_provenance = ANY (ARRAY[''legacy_unverified''::text, ''server''::text])))'
    )
    or pg_catalog.pg_has_role('authenticated', 'service_role', 'MEMBER')
    or pg_catalog.pg_has_role('anon', 'service_role', 'MEMBER')
    or not pg_catalog.has_table_privilege('authenticated', cache_table, 'SELECT')
    or pg_catalog.has_table_privilege('authenticated', cache_table, 'SELECT WITH GRANT OPTION')
    or pg_catalog.has_any_column_privilege('anon', cache_table, 'SELECT')
    or exists (
      select 1
      from (values ('authenticated'), ('anon')) as actors(role_name)
      cross join (values ('INSERT'), ('UPDATE'), ('DELETE'), ('TRUNCATE'),
                         ('REFERENCES'), ('TRIGGER'), ('MAINTAIN')) as privileges(privilege_name)
      where pg_catalog.has_table_privilege(actors.role_name, cache_table, privileges.privilege_name)
        or case when privileges.privilege_name in ('INSERT', 'UPDATE', 'REFERENCES')
          then pg_catalog.has_any_column_privilege(actors.role_name, cache_table, privileges.privilege_name)
          else false end
    )
    or exists (
      select 1 from pg_catalog.pg_class c
      cross join lateral pg_catalog.aclexplode(coalesce(c.relacl, pg_catalog.acldefault('r', c.relowner))) a
      where c.oid = cache_table
        and not (a.grantee in (cache_owner, 'service_role'::regrole::oid)
          or (a.grantee = 'authenticated'::regrole::oid and a.privilege_type = 'SELECT' and not a.is_grantable))
    )
    or exists (
      select 1 from pg_catalog.pg_attribute c
      cross join lateral pg_catalog.aclexplode(c.attacl) a
      where c.attrelid = cache_table and c.attnum > 0 and not c.attisdropped
        and a.grantee not in (cache_owner, 'service_role'::regrole::oid)
    )
    or not pg_catalog.has_table_privilege('service_role', cache_table, 'INSERT')
    or not pg_catalog.has_table_privilege('service_role', cache_table, 'SELECT')
    or not exists (
      -- SHA-256 of the exact prosrc installed below (including whitespace).
      -- Bind the reapplication to the real function, not merely its name.
      select 1 from pg_catalog.pg_proc f
      join pg_catalog.pg_language l on l.oid = f.prolang
      where f.oid = trusted_function and l.lanname = 'plpgsql'
        and f.proowner = cache_owner
        and f.prokind = 'f' and f.pronargs = 0 and f.prorettype = 'trigger'::regtype
        and not f.proretset and not f.prosecdef and not f.proisstrict and not f.proleakproof
        and f.provolatile = 'v' and f.proparallel = 'u'
        and f.proconfig = array['search_path=""']
        and pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(f.prosrc, 'UTF8')), 'hex') =
          'bcf5916f0b27e03524de4c9197231165539ff2c75e048d4f00b6e1e0bb678cf5'
        and not pg_catalog.has_function_privilege('authenticated', f.oid, 'EXECUTE')
        and not pg_catalog.has_function_privilege('anon', f.oid, 'EXECUTE')
        and not exists (
          select 1 from pg_catalog.aclexplode(coalesce(f.proacl, pg_catalog.acldefault('f', f.proowner))) a
          where a.grantee not in (cache_owner, 'service_role'::regrole::oid)
        )
    )
    or (select count(*) from pg_catalog.pg_trigger where tgrelid = cache_table and not tgisinternal) <> 1
    or not exists (
      select 1 from pg_catalog.pg_trigger t
      where t.tgrelid = cache_table and not t.tgisinternal
        and t.tgname = 'set_workout_insight_cache_key' and t.tgfoid = trusted_function
        and t.tgenabled = 'O' and t.tgtype = 23 -- BEFORE INSERT OR UPDATE FOR EACH ROW
        and t.tgnargs = 0 and t.tgattr = ''::int2vector and t.tgqual is null
        and t.tgconstraint = 0 and t.tgparentid = 0
        and not t.tgdeferrable and not t.tginitdeferred
        and t.tgoldtable is null and t.tgnewtable is null
    ) then
      raise exception 'Unverified existing server cache provenance: trusted pre-state required';
    end if;
  end if;
end $$;

alter table public.workout_ai_insights
  add column if not exists cache_provenance text not null default 'legacy_unverified';

do $$ begin
  if not exists (
    select 1 from pg_catalog.pg_attribute a
    join pg_catalog.pg_attrdef d on d.adrelid = a.attrelid and d.adnum = a.attnum
    where a.attrelid = 'public.workout_ai_insights'::regclass
      and a.attname = 'cache_provenance' and not a.attisdropped
      and a.atttypid = 'text'::regtype and a.attnotnull
      and pg_catalog.pg_get_expr(d.adbin, d.adrelid) = '''legacy_unverified''::text'
  ) then
    raise exception 'Unexpected workout insight provenance column';
  end if;
  if exists (
    select 1 from pg_catalog.pg_constraint c
    where c.conrelid = 'public.workout_ai_insights'::regclass
      and c.conname = 'workout_ai_insights_cache_provenance_check'
      and (not c.convalidated or c.contype <> 'c' or
        pg_catalog.pg_get_constraintdef(c.oid) <>
          'CHECK ((cache_provenance = ANY (ARRAY[''legacy_unverified''::text, ''server''::text])))')
  ) then
    raise exception 'Unexpected workout insight provenance constraint';
  end if;
  if not exists (
    select 1 from pg_catalog.pg_constraint
    where conrelid = 'public.workout_ai_insights'::regclass
      and conname = 'workout_ai_insights_cache_provenance_check'
  ) then
    alter table public.workout_ai_insights
      add constraint workout_ai_insights_cache_provenance_check
      check (cache_provenance in ('legacy_unverified', 'server'));
  end if;
end $$;

-- Replace the 001 trigger before clearing historical keys. An invoker check
-- deliberately uses the actual database role, not request.jwt.claims.
create or replace function public.set_workout_insight_cache_key()
returns trigger language plpgsql security invoker set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    if current_user <> 'service_role' then
      raise exception 'Cache INSERT requires service_role' using errcode = '42501';
    end if;
    new.cache_provenance := 'server';
  else
    if new.cache_provenance is distinct from old.cache_provenance then
      raise exception 'Cache provenance cannot change' using errcode = '23514';
    end if;
    if old.cache_provenance = 'legacy_unverified' then
      -- Existing mismatches are preserved. Do not create a new mismatched pair
      -- through operator maintenance or let a legacy row occupy a trusted key.
      if (new.user_id, new.workout_id) is distinct from (old.user_id, old.workout_id) then
        perform 1 from public.workout_sessions w
          where w.id = new.workout_id and w.user_id = new.user_id for share;
        if not found then
          raise exception 'Cache workout-owner association invalid' using errcode = '23503';
        end if;
      end if;
      new.cache_key := null;
      return new;
    end if;
  end if;

  -- Lock the matching parent through the write; service_role BYPASSRLS alone
  -- cannot establish association. The error contains no row identifiers.
  perform 1 from public.workout_sessions w
    where w.id = new.workout_id and w.user_id = new.user_id for share;
  if not found then
    raise exception 'Cache workout-owner association invalid' using errcode = '23503';
  end if;
  new.cache_key := new.payload_hash;
  return new;
end;
$$;
revoke all on function public.set_workout_insight_cache_key() from public, anon, authenticated;

drop trigger if exists set_workout_insight_cache_key on public.workout_ai_insights;
create trigger set_workout_insight_cache_key
before insert or update on public.workout_ai_insights
for each row execute function public.set_workout_insight_cache_key();

-- Reapplication never downgrades server rows. Preserve all original fields.
update public.workout_ai_insights
set cache_key = null
where cache_provenance = 'legacy_unverified' and cache_key is not null;

do $$
declare
  legacy_mismatches bigint;
begin
  select count(*) into legacy_mismatches
  from public.workout_ai_insights i
  left join public.workout_sessions w on w.id = i.workout_id
  where i.cache_provenance = 'legacy_unverified'
    and w.user_id is distinct from i.user_id;
  raise notice 'Preserved legacy cache owner/workout mismatches: %', legacy_mismatches;

  if exists (
    select 1 from public.workout_ai_insights i
    left join public.workout_sessions w on w.id = i.workout_id
    where i.cache_provenance = 'server'
      and (i.cache_key is distinct from i.payload_hash or w.user_id is distinct from i.user_id)
  ) then
    raise exception 'Invalid trusted cache association or key';
  end if;
end $$;

-- Remove both table and any historical column grants. RLS is not an ACL for
-- TRUNCATE, REFERENCES or TRIGGER.
revoke all privileges on table public.workout_ai_insights from public, anon, authenticated;
do $$
declare
  columns text;
begin
  select string_agg(quote_ident(attname), ', ' order by attnum) into columns
  from pg_catalog.pg_attribute
  where attrelid = 'public.workout_ai_insights'::regclass
    and attnum > 0 and not attisdropped;
  execute format('revoke all privileges (%s) on table public.workout_ai_insights from public, anon, authenticated', columns);
end $$;
grant select on table public.workout_ai_insights to authenticated;

alter table public.workout_ai_insights enable row level security;
drop policy if exists "Service role can insert workout AI insights" on public.workout_ai_insights;
drop policy if exists "Users can view their own workout AI insights" on public.workout_ai_insights;
drop policy if exists "Authenticated owners can view associated workout AI insights" on public.workout_ai_insights;
create policy "Authenticated owners can view associated workout AI insights"
  on public.workout_ai_insights
  for select to authenticated
  using (
    auth.uid() = user_id
    and exists (
      select 1 from public.workout_sessions ws
      where ws.id = workout_ai_insights.workout_id
        and ws.user_id = workout_ai_insights.user_id
    )
  );

comment on column public.workout_ai_insights.cache_provenance is
  'legacy_unverified preserves pre-transition history; server denotes an effective service-role INSERT, not scientific accuracy.';
comment on column public.workout_ai_insights.cache_key is
  'Trusted owner/workout cache key derived from payload_hash; NULL preserves unverified history.';

notify pgrst, 'reload schema';
commit;
