-- Test infrastructure only. The bare PostgreSQL image bootstraps auth.uid()
-- for the legacy singular setting. PostgREST 16 exports the JSON claim bag.
-- Recreate the dual-setting auth seam for this isolated smoke test.
create or replace function auth.uid() returns uuid language sql stable as $$
  select coalesce(
    nullif(current_setting('request.jwt.claim.sub', true), ''),
    nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub'
  )::uuid;
$$;
create role p6_review_http_auth login noinherit password 'p6-review-local-test-only-credential';
grant authenticated, anon, service_role to p6_review_http_auth;
grant usage on schema public to authenticated, anon, service_role;
