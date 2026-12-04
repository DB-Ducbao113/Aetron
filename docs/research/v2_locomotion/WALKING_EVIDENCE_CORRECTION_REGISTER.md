# Walking evidence correction register

The supervisor conditionally accepted `177723d4c8bbab5c2256a2c66fc1d3ec3e015776` as empirical Development and Validation evidence. P17 SVM is the primary frozen Walking candidate and C1 RF-40 is secondary. C3 and C5 remain rejected. Running remains not promoted.

| Correction | Disposition |
|---|---|
| Stage A method | Adapted reproduction on restricted Dev/Val membership. The paper reports 140 recordings from 77 volunteers and uses R caret with training-fold hyperparameter selection. The submitted run uses a scoped public archive subset, scikit-learn, source ACCQ or an IMU-only fallback, and a fixed seeded window split. The original frozen result key is retained for traceability. |
| Recording denominators | Development had 73 offered manifest entries, of which 68 loaded and were eligible for both window denominators. Five entries were parent directories. Validation had 13 offered, 13 loaded, 13 eligible and zero excluded. The public Git tree contains 103 real Development recording directories, with 35 nested under the five exclusions. Earlier attribution of all 112 manifest entries to actual full-archive recording directories is superseded. |
| Validation window denominators | All windows 1,131, with 222 non-walking. Pure-75% 1,037, with 185 non-walking. Both frozen candidates produce 20/222 false positives (9.01%) all-window. Pure-75% FPR is 5/185 (2.70%) for SVM and 4/185 (2.16%) for RF-40. These are recognition findings. The all-window result exceeds 5% on Validation. |
| H5a | Recognition FPR and ShakeUnlock false steps have separate denominators. See the measured shake-trial and rate results and the application limits in the [integrated report](INTEGRATED_FALSE_MOTION_RESULTS.md). |
| H5b | Window sensitivity, matched bout step counts, event-level recall and transition behavior are separate. See reference coverage and the aggregate-only limitation in the [integrated report](INTEGRATED_FALSE_MOTION_RESULTS.md). |
| Freeze | Model parameters, pickles, and historical preprocessing are unchanged. Exact versions, model SHA-256, historical scorer SHA-256 and dataset receipts are in the [coverage receipt](walking_coverage_receipt_20261202.json). Package pins reside in [requirements-walking-frozen.txt](../../../tooling/v2_locomotion/requirements-walking-frozen.txt). |
| Protected evaluation | Z3 remains blocked. Local tree metadata corroborates the listed 20 participants and 26 recording paths. Custodian verification of payload and historical non-exposure, a final independent scoring receipt, and applicable readiness conditions are outstanding. |

## Excluded Development entries

All entries are under `building1/user1`. Each directory had no immediate `@main_ACC.csv`, `@main_GYRO.csv` or `@GTBinary.csv` available to the nonrecursive historical loader.

| Parent entry | Actual nested recordings omitted |
|---|---:|
| `mobile_in_hand/fixed_arm` | 12 |
| `mobile_in_hand/relaxed_arm` | 15 |
| `mobile_in_pocket/corridor` | 5 |
| `mobile_in_pocket/other` | 1 |
| `mobile_in_pocket/stairs` | 2 |

The [coverage receipt](walking_coverage_receipt_20261202.json) enumerates all 35 omitted leaf recordings under their five parent entries. The frozen Development run contained 4,785 all-denominator windows and 4,308 pure-75% windows. Stage B balanced training used 2,038 windows, 1,019 per class. The omitted recordings were kept out of the training and the new 81-record matched Oak diagnostic.
