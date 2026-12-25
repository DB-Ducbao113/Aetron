# Aetron repository layout

| Active branch | Responsibility |
| --- | --- |
| `main` | Approved production implementation; explicit release approval required. |
| `integration/final-system-rc` | Sole product development and integration candidate, with isolated field backend and release hold. |
| `research/final-refinement` | Sole scientific research, thesis and reproducibility branch. Experiments require independent validation before product integration. |

Local and public synchronization are distinct. See `docs/integration/REPOSITORY_CONSOLIDATION.md` on the product branch for the current publication state. Do not merge obsolete implementations wholesale. Keep the production hold until physical acceptance and explicit approval.

## Historical public checkpoints

Exact previous public tips, preserved under `archive/20261208/consolidation/`. Use the pinned commits rather than old development branch names.

| Historical branch | Pinned commit |
| --- | --- |
| `archive/development-docs` | [`84a1c67614e8`](https://github.com/DB-Ducbao113/Aetron/tree/84a1c67614e8a79ffaa8c2cd6ad94b548379f58d) |
| `archive/qa-progress` | [`b44ff33a40d7`](https://github.com/DB-Ducbao113/Aetron/tree/b44ff33a40d7ccad9a3f2ab19c8d613b07b1c9f6) |
| `dev` | [`e8c2481d0078`](https://github.com/DB-Ducbao113/Aetron/tree/e8c2481d00789b6dd8179ec3c0ad777fa013666c) |
| `ekf` | [`2469d381c3d9`](https://github.com/DB-Ducbao113/Aetron/tree/2469d381c3d90a6abf2d39943bb18b456661cdcf) |
| `feat/raw-gps-sync-contract` | [`ef145ac1e4d8`](https://github.com/DB-Ducbao113/Aetron/tree/ef145ac1e4d887f419158383e4dfb9a3a3f9ef21) |
| `hotfix/backend-production` | [`f08af5311510`](https://github.com/DB-Ducbao113/Aetron/tree/f08af5311510f7085163437177d7a7892dc6090d) |
| `redesign/v4-final` | [`3b455f6eecf2`](https://github.com/DB-Ducbao113/Aetron/tree/3b455f6eecf2f0646574308fae3fca93eb6726c7) |
| `release/production-rc` | [`15955d13bec4`](https://github.com/DB-Ducbao113/Aetron/tree/15955d13bec436bcf89160ccfef9dbb6d02c59e0) |
| `report/thesis` | [`c6ab91432a7c`](https://github.com/DB-Ducbao113/Aetron/tree/c6ab91432a7cf87a700b4b8790e3b1df5d1fcb52) |
| `research/adaptive-tracking` | [`1aff6754b6fc`](https://github.com/DB-Ducbao113/Aetron/tree/1aff6754b6fc5ad688a7936dc26b1d4a5d4507bc) |
| `research/scientific-provenance-remediation` | [`8725b672a24b`](https://github.com/DB-Ducbao113/Aetron/tree/8725b672a24b0350771d68ed0fcbe3ba394d7662) |

Older full implementations are at `archive/20261207/pre-reorganization/*`. Private unfinished work, stashes, local model/fixture blobs and field artifacts are preserved in verified private recovery archives, not public tags. Copy the portable archives to approved private off-machine storage; never upload private GPS or Isar evidence to public Git. The historical dev snapshot is `d1c7ea1ba14f7e50581bbd2b97fac6d5ea7e2d6b`.
