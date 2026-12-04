#!/usr/bin/env node
/**
 * AV-05 Deterministic Regression Suite for HTML Report JS (report.js & index.html).
 * Verifies: multiple same-mode trials (no overwrite), malformed files, zero references,
 * missing fields, partial evidence, failed integrity checks, and schema validation.
 */
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const { execFileSync } = require("node:child_process");

const root = path.resolve(__dirname, "../../..");
const reportJs = fs.readFileSync(path.join(root, "docs/scientific_presentation/report/scripts/report.js"), "utf8");
const indexHtml = fs.readFileSync(path.join(root, "docs/scientific_presentation/report/index.html"), "utf8");

// 1. Verify HTML structural invariants
assert.match(indexHtml, /id="app-p8-imported-panel"/);
assert.match(indexHtml, /MANUAL INPUT/);
assert.match(indexHtml, /NOT TESTED/);
assert.doesNotMatch(indexHtml, /<(?:script|link|img)[^>]*(?:src|href)="https?:\/\//);

// 2. Execute report.js in a minimal stub DOM sandbox to test AV-05 logic directly
const listeners = {};
const elements = {};
const makeEl = (id) => {
  const el = {
    id,
    value: "",
    textContent: "",
    innerHTML: "",
    hidden: true,
    open: true,
    files: [],
    dataset: {},
    classList: { contains: () => false },
    setAttribute: () => {},
    removeAttribute: () => {},
    focus: () => {},
    scrollIntoView: () => {},
    querySelector: () => null,
    querySelectorAll: () => [],
    addEventListener: (ev, fn) => { listeners[`${id}:${ev}`] = fn; },
  };
  elements[id] = el;
  return el;
};

["#theme", "#search", "#status-filter", "#clear", "#found", "#toc", "#app-p8-reset", "#app-p8-msg", "#app-p8-import", "#app-p8-imported-panel", "#app-p8-mode-summary", "#app-p8-trials-table"].forEach(makeEl);

const sandbox = {
  window: { location: { hash: "" }, getSelection: () => ({ removeAllRanges: () => {}, addRange: () => {} }) },
  document: {
    documentElement: { dataset: {} },
    querySelector: (sel) => elements[sel] || makeEl(sel),
    querySelectorAll: () => [],
    getElementById: (id) => elements["#" + id] || null,
    createRange: () => ({ selectNodeContents: () => {} }),
  },
  localStorage: { getItem: () => null, setItem: () => {} },
  navigator: { clipboard: { writeText: async () => {} } },
  matchMedia: () => ({ matches: false, addEventListener: () => {} }),
  addEventListener: () => {},
  setTimeout,
};
sandbox.globalThis = sandbox;
vm.runInNewContext(reportJs, sandbox);

const api = sandbox.window.__aetronAppValidation;
assert.ok(api, "Expected window.__aetronAppValidation helpers");

// 3. Generate a real v2 evaluator report with 2 same-mode Walking trials (one zero-ref, one failed integrity) + 1 Running trial
const pyCmd = `
import json, sys
sys.path.insert(0, r"${path.join(root, "tooling/verification/app_validation")}")
import app_validation_eval as ave
rep = ave.evaluate_suite({
  "trials": [
    {
      "trial_id": "walk-same-1",
      "activity_mode": "walking",
      "route_reference_method": "measured_athletics_track",
      "protocol_identity": "controlled_walking",
      "reference_distance_m": 1000.0,
      "aetron_source": {"kind": "inline", "outputs": {"distance_m": 1020.0, "integrity_checks": {"saved": {"expected": 1020.0, "observed": 1000.0}}}}
    },
    {
      "trial_id": "walk-same-2-zero-ref",
      "activity_mode": "walking",
      "route_reference_method": "independent_stopwatch",
      "protocol_identity": "stationary_control",
      "reference_distance_m": 0.0,
      "aetron_source": {"kind": "inline", "outputs": {"distance_m": 2.5}}
    },
    {
      "trial_id": "run-missing-fields",
      "activity_mode": "running",
      "route_reference_method": "google_maps_mapped_route",
      "reference_distance_m": 1500.0,
      "aetron_source": {"kind": "inline", "outputs": {}}
    }
  ]
})
print(json.dumps(rep))
`;
const realReportJson = execFileSync("python3", ["-c", pyCmd], { encoding: "utf8" });
const realReport = JSON.parse(realReportJson);

// Schema validation tests
assert.equal(api.validateImportedReport(realReport), null);
assert.match(api.validateImportedReport({ schema_version: "bad" }), /Unsupported schema_version/);
assert.match(api.validateImportedReport({ schema_version: "aetron.app_validation.v2", trials: [] }), /non-empty/);
assert.match(
  api.validateImportedReport({
    schema_version: "aetron.app_validation.v2",
    trials: [
      { trial_id: "dup", activity_mode: "walking", independent_metrics: {}, derived_correlated_metrics: {}, data_integrity: {} },
      { trial_id: "dup", activity_mode: "walking", independent_metrics: {}, derived_correlated_metrics: {}, data_integrity: {} },
    ],
  }),
  /Duplicate trial_id/
);

// Trigger file import handler with valid multi-trial report
(async () => {
  const onChange = listeners["#app-p8-import:change"];
  assert.ok(onChange);

  // Malformed JSON rejected
  elements["#app-p8-import"].files = [{ text: async () => "{not valid json" }];
  await onChange();
  assert.match(elements["#app-p8-msg"].textContent, /malformed JSON/i);

  // Valid v2 report with 2 same-mode Walking trials + 1 Running missing fields
  elements["#app-p8-import"].files = [{ text: async () => realReportJson }];
  await onChange();
  assert.equal(elements["#app-p8-imported-panel"].hidden, false);
  const trialsHtml = elements["#app-p8-trials-table"].innerHTML;
  // Both same-mode Walking trials displayed (no overwrite!)
  assert.match(trialsHtml, /walk-same-1/);
  assert.match(trialsHtml, /walk-same-2-zero-ref/);
  assert.match(trialsHtml, /run-missing-fields/);
  // Zero reference omits APE
  assert.match(trialsHtml, /APE omitted: reference_zero/);
  // Failed integrity & EC-P6-03 preserved
  assert.match(trialsHtml, /INTEGRITY FAIL/);
  assert.match(trialsHtml, /EC-P6-03: FAIL/);
  // Missing fields stay UNAVAILABLE_AETRON
  assert.match(trialsHtml, /UNAVAILABLE_AETRON/);
  // Mode-specific summary includes denominators & global_application_pass=false
  const modeHtml = elements["#app-p8-mode-summary"].innerHTML;
  assert.match(modeHtml, /global_application_pass=false/);
  assert.match(modeHtml, /offered=2, eval=2, ape=1, zero_ref=1/);

  console.log("AV-05 HTML/JS regression tests: ALL PASS (multiple same-mode trials, malformed JSON, zero ref, missing fields, partial/failed integrity)");
})().catch((err) => {
  console.error(err);
  process.exit(1);
});
