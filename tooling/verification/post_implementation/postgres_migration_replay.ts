// Runs the repository migration chain and SQL assertions in isolated PostgreSQL.
// Run from the repository root. By default, extension statements run as written.
// --platform-stubs substitutes local registrations for managed cron/net/vault
// services. It does not execute scheduled jobs or contact the Supabase project.

import { PGlite } from "npm:@electric-sql/pglite@0.6.1";
import { pgcrypto } from "npm:@electric-sql/pglite@0.6.1/contrib/pgcrypto";

const platformStubs = Deno.args.includes("--platform-stubs");
const root = "backend/supabase";
const db = new PGlite({ extensions: { pgcrypto } });
const names = async (directory: string) =>
  (await Array.fromAsync(Deno.readDir(directory)))
    .filter((x) => x.isFile && x.name.endsWith(".sql"))
    .map((x) => x.name).sort();

try {
  console.log("postgres_version", (await db.query("select version()")).rows);
  await db.exec(`
    create role anon;
    create role authenticated;
    create role service_role bypassrls;
    create role supabase_auth_admin;
    create schema auth;
    create schema storage;
    create schema extensions;
    create extension pgcrypto schema extensions;
    set search_path = public, extensions;
    grant usage on schema public, auth, storage, extensions to anon, authenticated, service_role;
    alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
    alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;
    alter default privileges in schema public grant execute on functions to anon, authenticated, service_role;
    create table auth.users (
      id uuid primary key, instance_id uuid, aud text, role text, email text,
      encrypted_password text, raw_app_meta_data jsonb, raw_user_meta_data jsonb,
      created_at timestamptz, updated_at timestamptz, email_confirmed_at timestamptz
    );
    create function auth.jwt() returns jsonb language sql stable as $$
      select coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb
    $$;
    create function auth.uid() returns uuid language sql stable as $$
      select coalesce(nullif(current_setting('request.jwt.claim.sub', true), ''), auth.jwt()->>'sub')::uuid
    $$;
    create function auth.role() returns text language sql stable as $$
      select coalesce(nullif(current_setting('request.jwt.claim.role', true), ''), auth.jwt()->>'role')
    $$;
    create table storage.buckets (
      id text primary key, name text, public boolean,
      file_size_limit bigint, allowed_mime_types text[]
    );
    create table storage.objects (id uuid primary key default gen_random_uuid(), bucket_id text not null, name text not null);
    alter table storage.objects enable row level security;
    create function storage.foldername(name text) returns text[] language sql immutable as $$
      select (string_to_array(name, '/'))[1:array_length(string_to_array(name, '/'), 1) - 1]
    $$;
  `);
  if (platformStubs) {
    await db.exec(`
      create schema cron;
      create schema net;
      create schema vault;
      create table cron.job_run_details (end_time timestamptz);
      create table cron.stub_jobs(id bigint generated always as identity, name text unique, schedule text, command text);
      create function cron.schedule(name text, schedule text, command text) returns bigint language sql as $$
        insert into cron.stub_jobs(name,schedule,command) values ($1,$2,$3)
        on conflict(name) do update set schedule=excluded.schedule,command=excluded.command returning id
      $$;
      create function cron.unschedule(name text) returns boolean language sql as $$
        with removed as (delete from cron.stub_jobs where name=$1 returning id)
        select exists(select 1 from removed)
      $$;
      create table vault.decrypted_secrets(name text, decrypted_secret text);
      create function net.http_post(url text, body jsonb default '{}', params jsonb default '{}',
        headers jsonb default '{}', timeout_milliseconds integer default 1000) returns bigint language plpgsql as $$
        begin raise exception 'HTTP egress is outside this isolated database replay'; end
      $$;
    `);
  }
  let applied = 0;
  for (const name of await names(`${root}/migrations`)) {
    let sql = await Deno.readTextFile(`${root}/migrations/${name}`);
    if (platformStubs) {
      sql = sql.replace(
        /^create extension if not exists pg_(?:cron|net);$/gmi,
        "",
      );
    }
    try {
      await db.exec(sql);
      applied++;
    } catch (error) {
      console.log("MIGRATION_FAIL", name, applied, (error as Error).message);
      throw error;
    }
    console.log("MIGRATION_PASS", name);
  }
  console.log(
    "MIGRATIONS_APPLIED",
    applied,
    platformStubs ? "platform-stubs" : "exact",
  );
  let failed = 0;
  for (const name of await names(`${root}/tests`)) {
    try {
      await db.exec(await Deno.readTextFile(`${root}/tests/${name}`));
      console.log("SQL_TEST_PASS", name);
    } catch (error) {
      await db.exec("rollback; reset role");
      console.log("SQL_TEST_FAIL", name, (error as Error).message);
      failed++;
    }
  }
  if (failed) Deno.exitCode = 1;
} finally {
  await db.close();
}
