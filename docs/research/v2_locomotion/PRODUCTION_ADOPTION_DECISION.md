# Walking adoption decision

**RESEARCH CLOSED — NEGATIVE ADOPTION DECISION.**

The scientific supervisor accepted the negative research result at `45ebdbe9aff1e3f9e7444590cd478f6b4b8d8d73`, declined production adoption of P17 SVM and C1 RF-40, and closed the current V2 candidate campaign. Protected Z3 remains **untouched and unscored**. The closure authorizes no candidate search, model training, threshold optimization, or protected evaluation.

| Evidence | Disposition |
|---|---|
| Standing phone shake positive trials | The Forest Oak baseline was 97/290. P17 SVM reduced it to 1/290 and C1 RF-40 to 3/290 against the target of at most 24/290. Residual false step-derived distance was 4.2 m and 17.5 m, respectively, in the standing trials. |
| Genuine-motion retention | Both candidates failed to preserve Walking step counts. Across 52 reference-qualified Validation bouts with 833 annotated steps, Oak counted 720, P17 SVM counted 614, and C1 RF-40 counted 612. MAE rose from 2.60 to 4.63 and 4.67 steps per bout. Individual step recall remains unmeasured. |
| Walking recognition | Validation all-window FPR was 9.01% for each model. Pure-75% FPR was 2.70% for SVM and 2.16% for RF-40. The confirmatory 5% all-window gate has no protected result. |
| UNKNOWN coverage | Both candidates had high UNKNOWN coverage in ShakeUnlock. After the first 3.5 s, 47.45% of sitting time and 36.33% of standing time remained UNKNOWN. Real shake-to-walk recovery and streaming causal equivalence remain unverified. |
| Local persistence | All seven selected replay outputs survived Isar save, close, reopen, and readback. |

## Separate engineering limitation

In the local worker replay with no GPS points or raw step intervals, all five positive step-derived distances became zero. The worker preserved steps, moving time, and numeric calories across all seven cases. This finding applies to the tested inputs and local reconciliation path. Hosted production behavior remains unverified. [Engineering limitation and receipt](INTEGRATED_FALSE_MOTION_RESULTS.md#engineering-limitation-no-raw-interval-worker-reconciliation)

## Archive and restrictions

Retain the frozen model artifacts and their fingerprints, replay code and receipts, dataset custody records, and scientific references for future research. The reproducibility manifest describes the accepted evidence snapshot at the commit above. Any future research requires separate authorization. [Reproducibility manifest](walking_submission_manifest_20261202.json) · [Dataset custody receipt](walking_coverage_receipt_20261202.json) · [Scientific references](SCIENTIFIC_SOURCE_MATRIX.md)

Forest Oak, Xu, and the frozen V1 runtime retain their existing status and restrictions. C3 and C5 remain rejected, and Running remains unpromoted. P8 remains **NOT TESTED**, P9 **GATED**, and Global G08 **FAIL**. The closure is documentation-only on the research branch.

[Integrated results](INTEGRATED_FALSE_MOTION_RESULTS.md) · [Causal audit](WALKING_CAUSAL_PROCESSING_AUDIT.md) · [Protected preflight](PROPOSED_PROTECTED_Z3_EVALUATION_PACKET.md)
