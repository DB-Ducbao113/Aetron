# Proposed Protected Z3 Evaluation Packet — AETRON Research V2

- **Packet Status:** **`LOCKED_PENDING_SCIENTIFIC_SUPERVISOR_AND_INDEPENDENT_REVIEWER_AUTHORIZATION`**
- **Protected Z3 Access Status:** **`ZERO ACCESS — 100% UNEXTRACTED AND UNSCORED`**
- **Scope Restriction:** **WALKING ONLY.** Running is explicitly **EXCLUDED** from Protected Z3 evaluation (no Running candidate passed Dev/Val retention guards; MotionSense & KU-HAR lack step-count ground truth).

---

## 1. Frozen Candidate Models Proposed for Single-Pass Protected Z3 Scoring

Only the two Walking candidates that satisfied all H5a/H5b Dev/Val guards on CiTIUS (`45 Dev -> 12 Val`) are proposed for independent Protected Z3 scoring (`C3_KANG_P19` and `C5_PROTO` were **REJECTED** on Val and are excluded from promotion):

| Rank | Frozen Model Identity | Model File | Size | SHA-256 Fingerprint | CiTIUS Val Pure-75% Acc / Spec / FPR | CiTIUS Val Worst User Acc |
|---:|---|---|---:|---|---|---:|
| **1 (Primary)** | **`P17_TRANSFER_DISJOINT_SVM`** (21 features, RBF SVM) | `tooling/data/v2_models/p17_transfer_disjoint_svm.joblib` | `70.9 KB` | `8576fa1e15d02c8cd5d62e51e9c2d4a6bd5f9777eba1e2a21c2d094c1794b044` | `94.89%` / `97.30%` / `2.70%` | **`81.05%`** (`user23`) |
| **2 (Lightweight RF)** | **`C1_AETRON_ADAPT`** (21 features, RF 40 trees, depth 10) | `tooling/data/v2_models/c1_aetron_adapt_rf40.joblib` | `135.8 KB` | `585d26e80c40094fab7ab28801fef5cc5496746d3e31b5d4d9322926de938526` | `93.92%` / `97.84%` / `2.16%` | `75.38%` (`user53`) |

---

## 2. Locked Protected Z3 Membership

- **Dataset:** CiTIUS Walking Recognition Dataset (`CC BY 4.0`, pinned commit `2878087e552c48ee867bb5bf78c2998929496f96`).
- **Manifest:** `docs/research/v2_locomotion/CITIUS_SPLIT_CUSTODY_MANIFEST_20261202.json`
- **Protected Z3 Cohort:** **`20` unseen participants**, **`26` recordings**, **`364` files** stratified across all 6 building groups (`building1: 4, building2: 4, building3: 3, building4: 3, building5: 3, other_buildings: 3`).
- **Custody Guarantee:** Zero files from these 20 participants have been extracted to `tooling/data/v2_datasets/citius_dev_val/` or read by any script.

---

## 3. Single-Pass Independent Scoring Protocol (Upon Authorization)

1. Independent reviewer verifies model SHA-256 hashes against Section 1 and manifest commit `2878087e552c48ee867bb5bf78c2998929496f96`.
2. Independent reviewer extracts the 20 Protected Z3 participants into a reviewer-controlled directory and executes single-pass inference using `tooling/v2_locomotion/p17_faithful_reproduction.py` (exact 10th-order 3 Hz Butterworth, N=250 DC bias removal, 21 features, zero retraining/retuning).
3. Report both `all_windows` and `pure75_windows` denominators, `UNKNOWN` rate, per-participant metrics, 1,000-resample participant cluster bootstrap 95% CIs, and worst-case participant.
4. **Adoption Decision Gate:** Even after Protected Z3 PASS, production adoption remains gated on physical iPhone Stage F validation (`P8`), background gyroscope power/throttling measurement, and separate production authorization.
