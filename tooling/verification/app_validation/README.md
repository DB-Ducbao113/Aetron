# AETRON Application-Level Automatic Evaluation Tool (Workstream D)

Test-only evaluation harness comparing AETRON final workout outputs against owner-supplied reference measurements.

## Design Guarantees
- **No production runtime changes** (frozen runtime `6579d87ca5a98b16307905926d09b44c44c75d19` untouched).
- **Direct reuse of authorized P8 extraction**: imports `tooling/verification/p8/p8_evidence.py` (`compare()`) to read copied-Isar and export JSON artifacts.
- **Strict statistical guards**:
  - Never computes percentage error when `reference == 0` (emits `null` with `ape_omitted_reason: "reference_zero"`).
  - Never substitutes elapsed duration for supported moving time.
  - Never infers cadence or step-length accuracy from incompatible aggregate intervals.
  - Labels derived/correlated metrics (`avg_speed`, `avg_pace`, `cadence`, `mean_step_length`) explicitly as `derived_correlated`.
  - Distinguishes single-trial `APE` from multi-trial `MAPE`.
  - Treats unavailable values as `UNAVAILABLE` / `NOT_TESTED`, never `0`.
  - Produces no artificial composite application accuracy score; preserves every failure.

## Usage
```bash
python tooling/verification/app_validation/app_validation_eval.py path/to/suite.json --output path/to/report.json
```

For a new research build, supply `runtime_commit` (full lowercase 40-character
Git SHA, or `null` when undeclared). The report labels this identity as caller
declared and unverified; it does not verify a frozen build. Omitting the key
preserves the historical P8 default. `p8_private_dir` supports only that historical
runtime; use matched `export_json` inputs for other builds. Historical defect
annotations become `NOT_REASSESSED` for a new/undeclared runtime, while actual
observed custody failures remain failures. The empty
`adaptive_field_reference_template.json` contains no measured results.

## Deterministic Verification
```bash
python -m unittest discover -s tooling/verification/app_validation -v
```
