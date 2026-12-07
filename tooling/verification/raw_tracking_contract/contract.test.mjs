import {test} from 'node:test';
import assert from 'node:assert/strict';
import {sampleContract, validateContract} from './contract.mjs';
const extra = ['received_at','heading_accuracy','speed_accuracy','altitude_accuracy','is_mocked'];
test('extended compatible schema', () => assert.deepEqual(validateContract(sampleContract(), extra), []));
test('legacy production schema rejects all five missing GPS fields', () => {
  const s = sampleContract();
  for (const table of ['raw_gps_points','raw_gps_points_for_audit']) for (const key of extra) delete s.columns[table][key];
  const errors = validateContract(s, extra);
  assert.equal(errors.length, 15);
  for (const key of extra) assert.ok(errors.includes(`GPS payload column ${key}: absent from table`));
});
test('audit view drift is detected independently', () => {const s=sampleContract();delete s.columns.raw_gps_points_for_audit.received_at;assert.deepEqual(validateContract(s), ['raw_gps_points_for_audit.received_at: missing']);});
test('wrong metadata type and legacy NOT NULL are rejected', () => {const s=sampleContract();s.columns.raw_gps_points.received_at={type:'text',nullable:false};assert.equal(validateContract(s).length,2);});
test('nullable identity, RLS disabled, and wrong unique key fail', () => {const s=sampleContract();s.columns.raw_gps_points.timestamp.nullable=true;s.rls.raw_gps_points=false;s.keys.raw_gps_points=[['workout_id','timestamp']];assert.equal(validateContract(s).length,3);});
test('unexpected future payload key fails', () => assert.deepEqual(validateContract(sampleContract(), ['future_sensor']), ['GPS payload column future_sensor: absent from table']));
test('missing schema fails closed', () => assert.ok(validateContract({}).length>0));
test('audit view permissions and invoker option are mandatory', () => {
  for (const field of ['security_invoker','service_role_select','authenticated_select','anon_select']) {
    const s=sampleContract();s.audit_access[field]=!s.audit_access[field];
    assert.equal(validateContract(s).length,1);
  }
});
test('ack RPC must exist with exact result and caller RLS', () => {
  const s=sampleContract();delete s.ack_function;
  assert.equal(validateContract(s).length,1);
  const t=sampleContract();t.ack_function.security_invoker=false;
  assert.equal(validateContract(t).length,1);
});
test('future step serializer fields must exist', () => assert.deepEqual(validateContract(sampleContract(),[],['future_step']), ['Step payload column future_step: absent from table']));
