import {readFileSync} from 'node:fs';
import {validateContract} from './contract.mjs';
try {
  const [schemaPath, payloadKeysPath] = process.argv.slice(2);
  if (!schemaPath) throw new Error('Usage: node check.mjs <schema-json> [payload-keys-json]');
  const input = JSON.parse(readFileSync(schemaPath, 'utf8'));
  const schema = Array.isArray(input.rows) ? input.rows.length === 1 ? input.rows[0].contract : null : input;
  const keys = payloadKeysPath ? JSON.parse(readFileSync(payloadKeysPath, 'utf8')) : {gps:[],steps:[]};
  const gpsKeys = Array.isArray(keys) ? keys : keys.gps;
  const stepKeys = Array.isArray(keys) ? [] : keys.steps;
  if (![gpsKeys,stepKeys].every(list => Array.isArray(list) && list.every(k => typeof k === 'string'))) throw new Error('Invalid serializer key manifest');
  const errors = validateContract(schema, gpsKeys, stepKeys);
  if (errors.length) { console.error(errors.join('\n')); process.exitCode = 1; }
  else console.log('Extended raw tracking schema contract passed (not an insert or RLS authorization test).');
} catch (error) { console.error(error.message); process.exitCode = 2; }
