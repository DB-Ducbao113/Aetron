// This is a release gate for the extended GPS payload, not an upload or migration.
const gps = {
  workout_id: 'uuid', timestamp: 'timestamp with time zone',
  latitude: 'double precision', longitude: 'double precision',
  altitude: 'double precision', speed: 'double precision',
  accuracy: 'double precision', heading: 'double precision', device_source: 'text',
  received_at: 'timestamp with time zone', heading_accuracy: 'double precision',
  speed_accuracy: 'double precision', altitude_accuracy: 'double precision', is_mocked: 'boolean',
};
const steps = {workout_id: 'uuid', interval_start: 'timestamp with time zone',
  interval_end: 'timestamp with time zone', steps_count: 'integer', device_source: 'text'};
const metadata = ['received_at', 'heading_accuracy', 'speed_accuracy', 'altitude_accuracy', 'is_mocked'];
const identity = {raw_gps_points: ['workout_id', 'timestamp', 'latitude', 'longitude'],
  raw_step_intervals: ['workout_id', 'interval_start', 'interval_end']};
export function validateContract(schema, payloadColumns = []) {
  const errors = [];
  const required = {raw_gps_points: gps, raw_step_intervals: steps,
    raw_gps_points_for_audit: {...gps, has_future_at_receipt: 'boolean', has_future_recovery_at_receipt: 'boolean'}};
  for (const [table, fields] of Object.entries(required)) {
    const actual = schema?.columns?.[table] ?? {};
    for (const [name, type] of Object.entries(fields)) {
      if (!Object.hasOwn(actual, name)) errors.push(`${table}.${name}: missing`);
      else if (actual[name]?.type !== type) errors.push(`${table}.${name}: expected ${type}`);
    }
  }
  for (const name of metadata) {
    const column = schema?.columns?.raw_gps_points?.[name];
    if (column && column.nullable !== true) errors.push(`raw_gps_points.${name}: must allow unknown legacy metadata`);
  }
  for (const [table, key] of Object.entries(identity)) {
    if (schema?.rls?.[table] !== true) errors.push(`${table}: RLS disabled or unknown`);
    if (!(schema?.keys?.[table] ?? []).some(k => Array.isArray(k) && k.length === key.length && key.every(n => k.includes(n)))) {
      errors.push(`${table}: exact unique identity index missing`);
    }
    for (const name of key) {
      if (schema?.columns?.[table]?.[name]?.nullable !== false) errors.push(`${table}.${name}: identity must be NOT NULL`);
    }
  }
  for (const name of new Set(payloadColumns)) {
    if (!Object.hasOwn(schema?.columns?.raw_gps_points ?? {}, name)) errors.push(`GPS payload column ${name}: absent from table`);
  }
  return errors;
}
export function sampleContract() {
  const columns = Object.fromEntries(Object.entries({raw_gps_points: gps, raw_step_intervals: steps,
    raw_gps_points_for_audit: {...gps, has_future_at_receipt: 'boolean', has_future_recovery_at_receipt: 'boolean'}}).map(([table, fields]) => [table,
      Object.fromEntries(Object.entries(fields).map(([name, type]) => [name, {type, nullable: !(identity[table] ?? []).includes(name)}]))]));
  return {columns, rls: {raw_gps_points: true, raw_step_intervals: true}, keys: structuredClone(Object.fromEntries(Object.entries(identity).map(([table,key])=>[table,[key]])))};
}
