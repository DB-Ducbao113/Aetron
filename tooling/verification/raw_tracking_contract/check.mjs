import {readFileSync} from 'node:fs';
import {validateContract} from './contract.mjs';
try {
  const [schemaPath, payloadKeysPath] = process.argv.slice(2);
  if (!schemaPath) throw new Error('Usage: node check.mjs <schema-json> [payload-keys-json]');
  const schema = JSON.parse(readFileSync(schemaPath, 'utf8'));
  const keys = payloadKeysPath ? JSON.parse(readFileSync(payloadKeysPath, 'utf8')) : [];
  if (!Array.isArray(keys) || !keys.every(k => typeof k === 'string')) throw new Error('Payload key file must contain a JSON array of column names only');
  const errors = validateContract(schema, keys);
  if (errors.length) { console.error(errors.join('\n')); process.exitCode = 1; }
  else console.log('Extended raw tracking schema contract passed (not an insert or RLS authorization test).');
} catch (error) { console.error(error.message); process.exitCode = 2; }
