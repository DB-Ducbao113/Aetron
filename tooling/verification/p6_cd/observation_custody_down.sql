-- Prototype rollback. Export the append-only ledger before explicitly discarding it.
begin;
drop trigger p6_review_after_insert on public.workout_sessions;
drop function public.p6_review_read_custody(uuid);
drop function public.p6_review_seal_observations(uuid, jsonb);
drop function public.p6_review_upload_observation(uuid, uuid, text, text, float8, float8, float8, float8, float8, float8, text, text, text, boolean);
drop function p6_review.members(uuid);
drop function p6_review.complete_rows(uuid);
drop function p6_review.parse_instant(text);
drop function p6_review.mark_creation();
drop table p6_review.observation;
drop table p6_review.workout_contract;
drop schema p6_review;
commit;
