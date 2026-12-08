"""Read-only, owner/workout-scoped diagnostics for the isolated final RC.

No production connections, coordinate dumps, or credential output. Remote
counts do not prove that every local identity was acknowledged. Compare with
the existing copied-Isar field export and authenticated identity RPC separately.
"""

import argparse
import json
import os
from pathlib import Path
import subprocess
import tomllib
import uuid


ROOT = Path(__file__).resolve().parents[1]
PROJECT = "aetron-e2e-final-rc-20261208"
QA = ROOT / ("." + PROJECT)


def diagnostics_sql(workout_id, owner_id):
    workout_id, owner_id = str(uuid.UUID(workout_id)), str(uuid.UUID(owner_id))
    return f"""
begin read only;
with selected as (
  select w.*,
    (w.achievement_eligibility_status = 'valid'
     and w.achievement_raw_revision = w.achievement_decided_revision
     and public.is_valid_workout_credit_contract_v1(
       w.achievement_eligibility_evidence, w.achievement_eligibility_version,
       w.distance_km, w.duration_sec, w.steps)) as credit_valid
  from public.workout_sessions w
  where w.id = '{workout_id}'::uuid and w.user_id = '{owner_id}'::uuid
), gps as (
  select count(*) as rows,
    count(distinct (p.timestamp, p.latitude, p.longitude)) as identities,
    count(*) filter (where p.received_at is null) as missing_received_at,
    count(*) filter (where p.is_mocked is true) as mocked,
    min(p.timestamp) as first_capture, max(p.timestamp) as last_capture
  from public.raw_gps_points p join selected w on w.id = p.workout_id
), step_sources as (
  select s.device_source, count(*) as intervals, sum(s.steps_count) as observed_steps
  from public.raw_step_intervals s join selected w on w.id = s.workout_id
  group by s.device_source
)
select jsonb_build_object(
  'scope', 'isolated backend remote snapshot; not proof of physical movement or local ack',
  'workout_id', w.id, 'owner_id', w.user_id,
  'activity', w.activity_type, 'mode', w.mode,
  'source_revision', w.client_research_result_json #> '{{audit,source_revision}}',
  'source_fingerprint', w.client_research_result_json #> '{{audit,source_fingerprint}}',
  'gps', to_jsonb(gps),
  'steps_by_source', coalesce((select jsonb_agg(to_jsonb(s) order by s.device_source)
                               from step_sources s), '[]'::jsonb),
  'motion_validation', w.client_research_result_json #> '{{audit,motion_validation}}',
  'coverage', w.client_research_result_json -> 'coverage',
  'processing_status', w.processing_status, 'metrics_version', w.metrics_version,
  'jobs', coalesce((select jsonb_agg(jsonb_build_object(
     'type', j.job_type, 'status', j.status, 'attempts', j.attempt_count,
     'dispatch_attempts', j.dispatch_attempt_count) order by j.created_at)
     from public.workout_processing_jobs j where j.workout_id = w.id), '[]'::jsonb),
  'eligibility', jsonb_build_object('status', w.achievement_eligibility_status,
     'version', w.achievement_eligibility_version, 'reasons', w.achievement_eligibility_reasons,
     'raw_revision', w.achievement_raw_revision, 'decided_revision', w.achievement_decided_revision,
     'contract', w.achievement_eligibility_evidence -> 'credit_contract'),
  'original_client_metrics', jsonb_build_object(
     'distance_km', w.client_research_result_json -> 'distance_km',
     'duration_sec', w.client_research_result_json -> 'duration_sec',
     'moving_time_sec', w.client_research_result_json -> 'moving_time_sec',
     'steps', w.client_research_result_json -> 'steps',
     'avg_speed_kmh', w.client_research_result_json -> 'avg_speed_kmh',
     'calories_kcal', w.client_research_result_json -> 'calories_kcal'),
  'recorded_metrics', jsonb_build_object('distance_km', w.distance_km,
     'duration_sec', w.duration_sec, 'moving_time_sec', w.moving_time_sec,
     'steps', w.steps, 'avg_speed_kmh', w.avg_speed_kmh, 'calories_kcal', w.calories_kcal),
  'credited_metrics', case when w.achievement_eligibility_status = 'legacy' then null
    else jsonb_build_object(
      'distance_km', case when w.credit_valid then w.distance_km else 0 end,
      'duration_sec', case when w.credit_valid and
        w.achievement_eligibility_evidence #> '{{credit_contract,duration}}' = 'true'::jsonb
        then w.duration_sec else 0 end,
      'steps', case when w.credit_valid and
        w.achievement_eligibility_evidence #> '{{credit_contract,steps}}' = 'true'::jsonb
        then w.steps else 0 end,
      'calories_kcal', 0,
      'workouts', case when w.credit_valid then 1 else 0 end) end
)
from selected w cross join gps;
rollback;
"""


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--workout-id', required=True)
    p.add_argument('--owner-id', required=True)
    p.add_argument('--output', type=Path, required=True)
    args = p.parse_args()
    config = tomllib.loads((QA / 'supabase/config.toml').read_text())
    if (config['project_id'] != PROJECT or config['api']['port'] != 57321
            or config['db']['port'] != 57322):
        raise SystemExit('Refusing non-RC database')
    # Do not allow a private diagnostics artifact into tracked Git paths.
    output = args.output.resolve()
    repo = ROOT.parent.resolve()
    if output.is_relative_to(repo) and subprocess.run(
        ['git', '-C', str(repo), 'check-ignore', '-q', str(output.relative_to(repo))]
    ).returncode != 0:
        raise SystemExit('Output must be outside Git or ignored')
    if output.exists():
        raise SystemExit('Refusing to overwrite existing evidence')
    result = subprocess.run(['docker', 'exec', '-i', 'supabase_db_' + PROJECT,
        'psql', '-XAtq', '-v', 'ON_ERROR_STOP=1', '-U', 'postgres', '-d', 'postgres'],
        input=diagnostics_sql(args.workout_id, args.owner_id),
        text=True, capture_output=True, check=True)
    if not result.stdout.strip():
        raise SystemExit('No matching owner/workout')
    data = json.loads(result.stdout)
    output.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    fd = os.open(output, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
    with os.fdopen(fd, 'w') as f:
        json.dump(data, f, indent=2)
        f.write('\n')
    print('Saved private remote diagnostics:', output)


if __name__ == '__main__':
    main()
