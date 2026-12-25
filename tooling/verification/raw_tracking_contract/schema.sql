-- Read-only: output one JSON object. No observation values are accessed.
WITH relations AS (
  SELECT c.oid, c.relname, c.relrowsecurity, c.reloptions
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = 'public'
    AND c.relname IN ('raw_gps_points', 'raw_step_intervals', 'raw_gps_points_for_audit')
), columns_by_relation AS (
  SELECT table_name, jsonb_object_agg(column_name,
    jsonb_build_object('type', data_type, 'nullable', is_nullable = 'YES')) AS columns
  FROM information_schema.columns
  WHERE table_schema = 'public'
    AND table_name IN ('raw_gps_points', 'raw_step_intervals', 'raw_gps_points_for_audit')
  GROUP BY table_name
), keys_by_relation AS (
  SELECT r.relname, jsonb_agg(to_jsonb(ARRAY(
    SELECT a.attname::text FROM unnest(i.indkey::smallint[]) WITH ORDINALITY AS k(attnum, ord)
    JOIN pg_attribute a ON a.attrelid = r.oid AND a.attnum = k.attnum
    WHERE k.ord <= i.indnkeyatts ORDER BY k.ord
  ))) AS keys
  FROM relations r JOIN pg_index i ON i.indrelid = r.oid
  WHERE i.indisunique AND i.indisvalid AND i.indisready AND i.indimmediate
    AND i.indpred IS NULL AND i.indexprs IS NULL
  GROUP BY r.relname
), audit_access AS (
  SELECT jsonb_build_object(
    'security_invoker', coalesce('security_invoker=true' = ANY(r.reloptions), false),
    'service_role_select', has_table_privilege('service_role', r.oid, 'SELECT'),
    'authenticated_select', has_table_privilege('authenticated', r.oid, 'SELECT'),
    'anon_select', has_table_privilege('anon', r.oid, 'SELECT')
  ) AS value FROM relations r WHERE r.relname = 'raw_gps_points_for_audit'
), ack_function AS (
  SELECT jsonb_build_object(
    'security_invoker', NOT p.prosecdef,
    'stable', p.provolatile = 's',
    'authenticated_execute', has_function_privilege('authenticated', p.oid, 'EXECUTE'),
    'anon_execute', has_function_privilege('anon', p.oid, 'EXECUTE'),
    'result', pg_get_function_result(p.oid)
  ) AS value FROM pg_proc p
  WHERE p.oid = to_regprocedure('public.verify_raw_gps_identities(uuid,jsonb)')
)
SELECT jsonb_build_object(
  'columns', coalesce((SELECT jsonb_object_agg(table_name, columns) FROM columns_by_relation), '{}'::jsonb),
  'rls', coalesce((SELECT jsonb_object_agg(relname, relrowsecurity) FROM relations), '{}'::jsonb),
  'keys', coalesce((SELECT jsonb_object_agg(relname, keys) FROM keys_by_relation), '{}'::jsonb),
  'audit_access', (SELECT value FROM audit_access),
  'ack_function', (SELECT value FROM ack_function)
) AS contract;
