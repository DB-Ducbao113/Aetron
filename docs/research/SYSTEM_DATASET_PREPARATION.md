# System dataset preparation

Status: tooling prepared; new archive bytes, labels, normalization and runtime replay not yet verified. Existing historical cohorts remain exposed/scoped. The coding tunnel was unavailable on 2026-12-05, and the assistant's isolated environment could not resolve external download hosts.

## Run from the repository root

Use Python 3.9+ on the development machine. First inspect the ignored local tooling/data inventory to avoid duplicate copies; the provisioner reuses and verifies files already present at its exact destination. No raw data should enter Git.

```sh
git fetch origin
git switch research/adaptive-tracking
git pull --ff-only
python3 tooling/verification/provision_system_datasets.py --dataset IPIN2021_TRACK3 IDOL_CMU IPIN2023_TRACK3 IPIN2025_TRACK3 TAMPERE_NANTES_2024
python3 tooling/verification/provision_system_datasets.py --download --dataset IPIN2021_TRACK3 IDOL_CMU
python3 tooling/verification/provision_system_datasets.py --download --dataset IPIN2023_TRACK3 IPIN2025_TRACK3
python3 tooling/verification/provision_system_datasets.py --download --dataset TAMPERE_NANTES_2024
```

The first command for the Python script fetches publisher metadata only. The other commands download only records with open access, allow-listed license, ZIP format and publisher MD5; mismatch blocks that dataset. The script verifies byte length and MD5, records SHA-256 and ZIP directory counts/extensions, checks available disk space and Git ignore status, removes failed partial files, and continues to the next dataset on failure. The last command includes the 5.6 GB Nantes archive. Check disk space before invoking it. No extraction or scoring. Each invocation replaces the local receipt; preserve copies when reporting multiple runs. The script does not find or reuse archives located under a different directory automatically.

Receipt: `tooling/data/adaptive_tracking_candidates/provisioning_receipt.json` (ignored). Archive directory: `tooling/data/adaptive_tracking_candidates/<DATASET_ID>/`. A metadata or checksum success does not constitute schema readiness or independent membership.

## Next readiness gate

1. Review remaining candidates in SYSTEM_DATASET_PREPARATION.json (ExtraSensory, WUDataset, Mobile-GVIO, WeAllWalk, etc.) and their actual source files/terms before adding a downloader; do not claim these are handled by the current five-record tool.
2. Inventory historical local files and check recorded hashes and exposure. Do not overwrite historical data or reuse exposed acquisitions as untouched holdouts.
3. Assign each approved acquisition group to development or sealed independent evaluation before inspection of protected payloads. Candidate archive acquisition and central-directory inspection are not an independent benchmark.
4. For development data, inspect sensor schemas and separately audit true reference labels, timestamp/clock units, participant/device/session grouping, missingness and scene semantics. IPIN sparse checkpoints are not continuous distance truth; IDOL is indoor-only; Nantes reference and boundary labels remain unverified.
5. Once the classifier and GPS filter input contracts are selected, build adapters for observed channels only. Preserve reference labels outside engine input; no synthetic quality or native counter fields. Report per-source coverage. Never assert complete workout replay where required channels are missing.
6. Keep Running GPS reference distance and synchronized native-source switching field trials as unresolved gaps. Do not substitute IMU-only tracks for GPS or native step accuracy. Compare only like metrics and record per-dataset results and macro-average separately.

No empirical benchmark or runtime modification in this change. The five-record provisioner has not been executed against the publisher or the local Aetron checkout in this session.
