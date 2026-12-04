# Local custody/envelope review commands

Run in a disposable worktree. Keep the previously generated PB and D1 fixtures from independent submission `71f553a` private. Their expected hashes are in the machine report.

```sh
docker run -d --name aetron-p6-cd-postgres --network none \
  --tmpfs /var/lib/postgresql/data -e POSTGRES_PASSWORD=aetron-local-only \
  public.ecr.aws/supabase/postgres:17.11.0.004
docker exec aetron-p6-cd-postgres pg_isready -U postgres
work=tooling/verification/p6_cd
for path in "$work/local_prerequisites.sql" \
  backend/supabase/migrations/202604130001_raw_tracking_tables.sql \
  backend/supabase/migrations/202607040002_raw_tracking_idempotency.sql \
  "$work/observation_custody_up.sql"
do
  docker exec -i aetron-p6-cd-postgres psql -Xq -v ON_ERROR_STOP=1 -U postgres < "$path"
done
python3 "$work/sql_replay.py" aetron-p6-cd-postgres "$PB_TRACE" "$SQL_SNAPSHOTS"
```

Set `AETRON_P6_CD_SQL_SNAPSHOTS=$SQL_SNAPSHOTS` and `AETRON_D1_CURRENT_ENVELOPE=$D1_JSON`, using absolute paths. Run the two `*.dart` tests and two `*.ts` tests from the repository root.

```sh
flutter test --no-pub --concurrency=1 --reporter expanded \
  "$work/observation_custody_test.dart" "$work/modern_envelope_dart_test.dart"
deno test --allow-env=AETRON_P6_CD_SQL_SNAPSHOTS,AETRON_D1_CURRENT_ENVELOPE \
  --allow-read="$SQL_SNAPSHOTS,$D1_JSON" \
  "$work/worker_custody_test.ts" "$work/modern_envelope_test.ts"
```

For the optional isolated real HTTP arm, load the test-only Auth prerequisites as the image bootstrap admin, then share only the already network-disabled Postgres container's namespace. Use these synthetic credentials on this disposable fixture only.

```sh
docker exec -i aetron-p6-cd-postgres psql -Xq -v ON_ERROR_STOP=1 \
  -U supabase_admin -d postgres < "$work/local_postgrest_prerequisites.sql"
docker run -d --name aetron-p6-cd-postgrest \
  --network container:aetron-p6-cd-postgres \
  -e PGRST_DB_URI=postgres://p6_review_http_auth:p6-review-local-test-only-credential@127.0.0.1:5432/postgres \
  -e PGRST_DB_SCHEMAS=public -e PGRST_DB_ANON_ROLE=anon \
  -e PGRST_SERVER_HOST=127.0.0.1 -e PGRST_SERVER_PORT=3099 \
  -e PGRST_JWT_SECRET=cd-review-synthetic-jwt-local-only-20261201 \
  public.ecr.aws/supabase/postgrest:v16.4
python3 "$work/local_http_smoke.py" aetron-p6-cd-postgres
```

Compare the underlying raw row count and digest before and after applying `observation_custody_down.sql`. Limit rollback to the isolated test database. The generated Isar collection part corresponds to `observation_custody.dart`; Dart's default build scope required a temporary copy below `lib/` in the disposable worktree before bringing the generated part back to this directory.
