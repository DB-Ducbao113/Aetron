-- F03/F04 only. Exact baseline reviewed on 2026-12-10.
-- Run as postgres; no role, trigger, function body, or data changes.
-- The legacy profile helper is optional only for the verified clean chain.
-- Release must independently confirm expected presence on its actual target.
BEGIN;
SET LOCAL lock_timeout = '2s';
SET LOCAL statement_timeout = '15s';
SET LOCAL search_path = pg_catalog, public, extensions;

DO $hardening$
DECLARE
  versions text[];
  baseline constant text[] := ARRAY[
    '202603100000', '202603110001', '202603110002', '202603240001', '202604130001', '202604130002',
    '202604130003', '202604130004', '202604130005', '202604170001', '20260420', '202604260001',
    '20260526000000', '202607040001', '202607040002', '202607040003', '202607040004', '202607060001',
    '202607150001', '202608120001', '202609040001', '202609040002', '202610130001', '202610130002',
    '202610130003', '202610130004', '202610130005', '202610130006', '202611180001', '202611200001',
    '202611200002', '202611200003', '202611200004', '202611200005', '202612020001', '202612070001',
    '202612070002', '202612070003', '202612070004', '202612070005', '202612080001', '202612080002',
    '202612080003', '202612090001', '202612090002', '202612090003', '202612090004'
  ];
  full_acl constant aclitem[] := ARRAY[
    '=X/postgres', 'postgres=X/postgres', 'anon=X/postgres',
    'authenticated=X/postgres', 'service_role=X/postgres'
  ]::aclitem[];
  narrow_acl constant aclitem[] := ARRAY['postgres=X/postgres', 'service_role=X/postgres']::aclitem[];
  expected_acl aclitem[];
  expected_config text[];
  expected_definition text;
  expected_client_access boolean;
  actual pg_catalog.pg_proc%ROWTYPE;
  expected record;
  phase integer;
  hardened boolean;
  legacy_present boolean;
  function_count integer;
BEGIN
  IF current_user <> 'postgres' THEN
    RAISE EXCEPTION 'F03/F04 requires postgres owner';
  END IF;
  SELECT array_agg(version ORDER BY version) INTO versions
    FROM supabase_migrations.schema_migrations;
  IF versions IS DISTINCT FROM baseline AND versions IS DISTINCT FROM (baseline || ARRAY['202612100001']) THEN
    RAISE EXCEPTION 'F03/F04 migration ledger drift';
  END IF;

  SELECT count(*) = 1 INTO legacy_present
    FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.proname = 'update_user_profile_updated_at';

  -- Validate before and after the narrow changes. Failure rolls back everything.
  FOR phase IN 0..1 LOOP
    hardened := phase = 0;
    FOR expected IN SELECT * FROM (VALUES
      ('requeue_eligibility_after_gps_upload', '4e678e95061a9286f73a46b28171cdd8', '0b46c07d8b1c0641226905c69f82e13e', 'raw_gps_points', '1d3fd93788cd65d98c8f13d02c76bb83'),
      ('requeue_eligibility_after_step_upload', '1c72a25d204510d1b06d37f145bfab13', 'cc9cfafebae5d7b872f15ff373825da0', 'raw_step_intervals', '81365ae6b598b1fa22a5e9c4fba1497f'),
      ('update_user_profile_updated_at', '10ff09e0d1433006b865e7959e736c46', 'ef2115de1a83425f7a5d639ba85bdfeb', NULL, NULL)
    ) AS e(name, body_hash, definition_hash, trigger_table, trigger_hash)
    LOOP
      SELECT count(*) INTO function_count
        FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = 'public' AND p.proname = expected.name;
      IF expected.trigger_table IS NULL AND NOT legacy_present AND function_count = 0 THEN
        CONTINUE;
      END IF;
      IF function_count <> 1 THEN
        RAISE EXCEPTION 'F03/F04 function identity drift: %', expected.name;
      END IF;
      SELECT p.* INTO STRICT actual
        FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = 'public' AND p.proname = expected.name;
      expected_acl := CASE WHEN hardened AND expected.trigger_table IS NOT NULL THEN narrow_acl ELSE full_acl END;
      expected_config := CASE WHEN hardened OR expected.trigger_table IS NOT NULL THEN ARRAY['search_path=""'] ELSE NULL END;
      expected_definition := CASE WHEN hardened AND expected.trigger_table IS NULL THEN '058e06eabdfa8e03dca5f9e732b9c372' ELSE expected.definition_hash END;
      expected_client_access := NOT hardened OR expected.trigger_table IS NULL;
      IF actual.pronargs <> 0 OR actual.prokind <> 'f'
        OR actual.prorettype <> 'pg_catalog.trigger'::regtype
        OR pg_catalog.pg_get_userbyid(actual.proowner) <> 'postgres'
        OR actual.prosecdef IS DISTINCT FROM (expected.trigger_table IS NOT NULL)
        OR pg_catalog.md5(actual.prosrc) IS DISTINCT FROM expected.body_hash
        OR pg_catalog.md5(pg_catalog.pg_get_functiondef(actual.oid)) IS DISTINCT FROM expected_definition
        OR actual.proconfig IS DISTINCT FROM expected_config
        OR actual.proacl IS NULL
        OR cardinality(actual.proacl) <> cardinality(expected_acl)
        OR NOT (actual.proacl @> expected_acl AND expected_acl @> actual.proacl)
        OR pg_catalog.has_function_privilege('anon', actual.oid, 'EXECUTE') IS DISTINCT FROM expected_client_access
        OR pg_catalog.has_function_privilege('authenticated', actual.oid, 'EXECUTE') IS DISTINCT FROM expected_client_access
        OR NOT pg_catalog.has_function_privilege('postgres', actual.oid, 'EXECUTE')
        OR NOT pg_catalog.has_function_privilege('service_role', actual.oid, 'EXECUTE')
      THEN
        RAISE EXCEPTION 'F03/F04 function metadata or effective ACL drift: %', expected.name;
      END IF;
      IF expected.trigger_table IS NULL THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t WHERE t.tgfoid = actual.oid)
          OR EXISTS (SELECT 1 FROM pg_catalog.pg_depend d WHERE d.refclassid = 'pg_catalog.pg_proc'::regclass AND d.refobjid = actual.oid)
        THEN
          RAISE EXCEPTION 'F04 unexpected legacy helper dependency';
        END IF;
      ELSE
        IF (SELECT count(*) FROM pg_catalog.pg_trigger t WHERE t.tgfoid = actual.oid) <> 1
          OR NOT EXISTS (
            SELECT 1 FROM pg_catalog.pg_trigger t
            JOIN pg_catalog.pg_class c ON c.oid = t.tgrelid
            JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
            WHERE t.tgfoid = actual.oid AND n.nspname = 'public'
              AND c.relname = expected.trigger_table AND t.tgname = expected.name
              AND t.tgenabled = 'O' AND NOT t.tgisinternal
              AND pg_catalog.md5(pg_catalog.pg_get_triggerdef(t.oid, false)) = expected.trigger_hash
          ) OR (SELECT count(*) FROM pg_catalog.pg_depend d WHERE d.refclassid = 'pg_catalog.pg_proc'::regclass AND d.refobjid = actual.oid) <> 1
          OR NOT EXISTS (
            SELECT 1 FROM pg_catalog.pg_depend d JOIN pg_catalog.pg_trigger t ON t.oid = d.objid
            WHERE d.refclassid = 'pg_catalog.pg_proc'::regclass AND d.refobjid = actual.oid
              AND d.classid = 'pg_catalog.pg_trigger'::regclass AND d.deptype = 'n' AND t.tgfoid = actual.oid
          ) THEN
          RAISE EXCEPTION 'F03 trigger or dependency drift: %', expected.name;
        END IF;
      END IF;
    END LOOP;

    IF phase = 0 THEN
      GRANT EXECUTE ON FUNCTION public.requeue_eligibility_after_gps_upload() TO PUBLIC, anon, authenticated;
      GRANT EXECUTE ON FUNCTION public.requeue_eligibility_after_step_upload() TO PUBLIC, anon, authenticated;
      IF legacy_present THEN
        ALTER FUNCTION public.update_user_profile_updated_at() RESET search_path;
      END IF;
    END IF;
  END LOOP;
END;
$hardening$;
COMMIT;
