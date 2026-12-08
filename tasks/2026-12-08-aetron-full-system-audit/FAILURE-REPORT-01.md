# FAILURE REPORT — Aetron full-system audit | Gate 7: QA | 2026-12-08

## 1. What failed

- TC-FULL-ORIGINAL-01 — `test/inspect_backups_test.dart`: inspect original
  iOS device backup using the real Isar engine.
- TC-FULL-ORIGINAL-02 — `test/inspect_live_iphone_test.dart`: inspect
  original live iPhone `default.isar` file.
- Reporting role: `qa-tester` / `mobile-qa-engineer`.
- Evidence: ignored `build/architecture-audit/full-system-default.jsonl`;
  previous identity comparison `docs/integration/FLUTTER_TEST_RECONCILIATION.md`.

## 2. Expected vs. Actual

- Expected: both original database inputs available and assertions fully PASS.
- Actual: both test cases FAIL because their specific original source files
  are not present at the required private paths. On the current candidate,
  **1,494 passed / 2 failed / 25 skipped** in the unfiltered suite.
- The files cannot be reconstructed by synthetic test data without
  falsifying provenance.

## 3. Impact

- Gate 7 **BLOCKED**, even if the filtered suite passes.
- This is missing original evidence, **not** a confirmed application crash,
  scientific defect or permission to delete the two assertions.
- Independent physical recording, UI and performance acceptance are separately
  not verified.

## 4. Suspected cause

- Missing restricted historical database artifact and original live-device
  snapshot in the active test inputs; confidence HIGH.
- Owner: `qa-tester` / device custodian.

## 5. Proposed fix

- Obtain read-only, provenance-preserving copies of the exact original files
  from their actual custodian (no synthetic replacement or original mutation).
- Run these two cases against verified originals, then re-run the **entire
  unfiltered suite** and independent QA review.
- Do not alter expected assertions or convert original evidence into a skip.

## 6. What the user must decide

- No permission is needed for further non-destructive diagnostic collection.
  Supplying private original files and physical field results belongs to
  the device owner; do not access or export unrelated private backups.

## 7. Status log

| Time | Event |
| --- | --- |
| 2026-12-08 | FAIL reproduced with exact unfiltered Flutter command. Gate 7 blocked. |
| pending | Authentic originals supplied, both pass and full gate rerun. |
