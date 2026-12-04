import { compendiumDistanceMet } from "../../../backend/supabase/functions/_shared/compendium_met.ts";
import rows from "./metric_lookup_controls.json" with { type: "json" };

function decodeSpeed(value: number | string): number {
  if (typeof value === "number") return value;
  if (value === "NaN") return Number.NaN;
  if (value === "+Infinity") return Number.POSITIVE_INFINITY;
  throw new Error(`Invalid speed ${value}`);
}

for (const row of rows) {
  Deno.test(`independent MET lookup: ${row.id}`, () => {
    const actual = compendiumDistanceMet(row.mode, decodeSpeed(row.speedKmh));
    if (actual?.code !== row.code || actual?.met !== row.met) {
      throw new Error(
        `Expected ${row.code}/${row.met}, got ${actual?.code}/${actual?.met}`,
      );
    }
  });
}
