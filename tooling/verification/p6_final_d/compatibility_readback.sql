-- Apply after the pinned prototype up migration. Its baseline prereq created
-- the 0090 row before that migration. This ordinary insert represents an old
-- client's creation without any negotiated modern capability.
insert into public.workout_sessions (id, user_id) values
  ('00000000-0000-4000-8000-000000000095',
   '00000000-0000-4000-8000-000000000010');

set role service_role;
select jsonb_build_object(
  'old', public.p6_review_read_custody('00000000-0000-4000-8000-000000000090'),
  'created', public.p6_review_read_custody('00000000-0000-4000-8000-000000000095')
);
