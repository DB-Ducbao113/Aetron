// Execute the downloaded Salvi publication appendix without changing its code.
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFileSync, writeFileSync } from "node:fs";
import { Script } from "node:vm";

const [appendixPath, inputPath, outputPath] = process.argv.slice(2);
const source = readFileSync(appendixPath);
assert.equal(
  createHash("sha256").update(source).digest("hex"),
  "ad18c54f29a319afec369f029317c632421a3283880c02b7d9468f268c329d5d",
);
const appendix = new Script(`${source}
  ({ addPosition, isSignalOK, startTest, stopTest, getDistance,
     selected: () => selectedPositions.map(p => positions.length - 1 - positions.indexOf(p)).reverse() })
`);

function replay(fixes, withSteps) {
  const api = appendix.runInNewContext();
  let start = null;
  let count = 0;
  let baseline = null;
  for (const fix of fixes) {
    const { timestamp, coords } = fix;
    const position = { timestamp, coords };
    if (withSteps && fix.steps != null) {
      position.steps = fix.steps - (baseline ?? 0);
    }
    // Start can rebase the first admitted step report. Determine its eligibility
    // with the published signal check, then update the same stored object.
    api.addPosition(position);
    if (start === null && timestamp >= 0 && timestamp <= 120000 && api.isSignalOK()) {
      start = timestamp;
      baseline = fix.steps;
      if (withSteps && baseline != null) position.steps = 0;
      api.startTest();
    }
    if (start !== null) count++;
  }
  if (count < 2) return { start_ms: start, status: start === null ? "no_lock" : "too_few_fixes" };
  const live = api.getDistance();
  api.stopTest();
  const final = api.getDistance();
  assert(Number.isFinite(live) && Number.isFinite(final));
  return { start_ms: start, status: "scored", live_m: live, final_m: final, selected: api.selected() };
}

const inputs = JSON.parse(readFileSync(inputPath, "utf8"));
const results = inputs.map(({ id, fixes, filtered_indices }) => ({
  id,
  salvi_steps: replay(fixes.filter(fix => fix.coords.accuracy != null), true),
  salvi_gnss: replay(fixes.filter(fix => fix.coords.accuracy != null), false),
  caramaschi_qss: replay([
    ...fixes.filter(fix => fix.timestamp < 0 && fix.coords.accuracy != null),
    ...filtered_indices.map(index => fixes[index]),
  ], true),
}));
writeFileSync(outputPath, JSON.stringify(results));
console.log(`Published Salvi Appendix 2 executed on ${results.length} shared inputs in three arms.`);
