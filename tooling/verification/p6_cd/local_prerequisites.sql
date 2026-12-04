-- Minimal inputs for the actual raw-table and idempotency migrations.
-- The Supabase PostgreSQL image provides auth.uid() and standard roles.
create table public.workout_sessions (
  id uuid primary key,
  user_id uuid not null
);
insert into public.workout_sessions values
  ('00000000-0000-4000-8000-000000000090','00000000-0000-4000-8000-000000000010');
