# Aetron canonical repository handoff

2026-12-08. Starting product `fc867ef3`; starting research `370a4314`; production `067b3591` remains unchanged. Product layout/configuration commit `7f37015b99623963ad482a2da527e231ae4df167`; the final product tip includes this handoff. Research consolidation commit `b30d0fa25dca7acccea006f5f3394b327b102c78`.

## Canonical structure

| Branch | Responsibility |
| --- | --- |
| `main` | Approved production; no active checkout required. |
| `integration/final-system-rc` | Sole active product checkout. |
| `research/final-refinement` | Sole research and thesis checkout. |

No runtime measurement, rendering, synchronization, eligibility, credit, native application configuration, worker or migration changes were introduced. Ancestry, patch equivalence, range-diff and changed-file comparisons established that the old dev checkpoint was integrated and the raw-GPS contract had a patch-equivalent import with later verified changes. Old hotfix/release/redesign tips were historical documentation. The two dirty workers and old dev contained unfinished changes; these are archived rather than merged. Worker-3 custody changes already exist in the candidate; worker-2 contains earlier eligibility migration variants, and old-dev sensor changes have not been validated on the candidate.

README, AGENTS and repository layout identify the canonical branches. Active `run.sh` scripts now take configuration from the environment and reject release mode. The formerly embedded JWT was a public anonymous API key, not a service-role credential. Historical main and Git history remain unchanged. The active product inventory had no matching tracked APK, IPA, Isar, signing key, environment file, Python bytecode or build/cache paths.

## Research consolidation

111 authored thesis, defense and scientific presentation files plus 13 historical reference documents were restored; all 124 committed files were compared byte-for-byte with their sources. The original thesis base is `c6ab9143`. The latest authored PDF, Overleaf package, task logs and other original workspace contents are in the private thesis snapshot. See `docs/research/RESEARCH_ARCHIVE_INDEX.md` on the research branch. Historical published papers, citations, implementations, evidence and benchmark manifests remain pinned at their original commits and pre-reorganization tags. The research branch is 26 commits ahead of its public counterpart. Original 19 modified files, staged/unstaged binary diff checksums and the untracked research test were verified unchanged. No new scientific or physical result is claimed.

The product fixture manifest `FINAL_SYSTEM_RC_FIXTURES.json` pins 27 recovered inputs, including independently generated CAP-ALSTM parity vectors. The existing recovery tool reverified them, including PedEval's 30 subjects and 90 step-reference sessions. Historical model blobs and datasets remain private where required. The original private recovery backup was not accessed.

## Cleanup inventory

| Item | Before | After |
| --- | ---: | ---: |
| Local branches | 8 | 3 |
| Worktrees | 6 | 2 |
| Public remote branches (excluding origin/HEAD) | 13 | 2 |
| Stash entries | 7 | 0 |
| Packed Git objects | 793.61 MiB | 793.61 MiB |
| Loose Git objects | 4.57 MiB | 8.32 MiB before final handoff commit |

The four removed dirty checkouts (old-dev, thesis, worker-2, worker-3) were first archived in complete private tar archives, including ignored artifacts, and every file hash and symlink target was verified. Binary working/index patches and native stash snapshots were retained. Immediately before retirement, live files and snapshots were rechecked. After native stash capture, the resulting clean worktrees were removed without force. Five local branch tips were archived and compare-deleted:

- `dev` and `wip/aetron-dev-20261207` at `e8c2481d`.
- `report/thesis` at `c6ab9143`.
- `worker/eligibility-raw-gps-integration-20261207` at `370a4314`.
- `cos/worktrees/cb213e4d610c4d138d0e1f12364453a2/worker-3` at `c994b2e6`.

Exact tip refs are under `refs/archive/final-rc-20261208/consolidation/local-tips/`. The dirty snapshots are under `refs/archive/final-rc-20261208/consolidation/staged-worktrees/`. All historical Git objects are retained. The existing 64-byte worktree refs garbage warning was left untouched rather than speculatively deleting metadata.

### Original stashes

| Original index | Tracked paths | Exact matches in either active tree | Untracked paths |
| --- | ---: | ---: | ---: |
| 0 | 299 | 18 | 82 |
| 1 | 103 | 0 | 969 |
| 2 | 33 | 2 | 0 |
| 3 | 1 | 0 | 0 |
| 4 | 4 | 0 | 69 |
| 5 | 1 | 0 | 0 |
| 6 | 2 | 0 | 0 |

All seven original stash commits remain exactly pinned at `refs/archive/final-rc-20261208/stashes/0` through `/6`. Unique changes were not discarded or blindly merged. Four new retirement stashes have exact snapshot refs. The seven original and four new list pointers were individually dropped only after the complete private bundle had been restored independently and all stash parent graphs checked. No stash clear.

## Public remote archival

The repository is public. No open PRs, protected historical refs, in-progress Actions, readable Pages configuration, or deployment references to the retired branches were found; known tracked main links/workflows did not require those refs. External systems outside GitHub were not proven absent. Eleven previously public exact head commits were first tagged, verified with `ls-remote`, then deleted with exact-old-value guards for deletion only. No non-fast-forward commit updates or history rewriting.

| Removed branch | Exact archived commit |
| --- | --- |
| `archive/development-docs` | `84a1c67614e8a79ffaa8c2cd6ad94b548379f58d` |
| `archive/qa-progress` | `b44ff33a40d7ccad9a3f2ab19c8d613b07b1c9f6` |
| `dev` | `e8c2481d00789b6dd8179ec3c0ad777fa013666c` |
| `ekf` | `2469d381c3d90a6abf2d39943bb18b456661cdcf` |
| `feat/raw-gps-sync-contract` | `ef145ac1e4d887f419158383e4dfb9a3a3f9ef21` |
| `hotfix/backend-production` | `f08af5311510f7085163437177d7a7892dc6090d` |
| `redesign/v4-final` | `3b455f6eecf2f0646574308fae3fca93eb6726c7` |
| `release/production-rc` | `15955d13bec436bcf89160ccfef9dbb6d02c59e0` |
| `report/thesis` | `c6ab91432a7cf87a700b4b8790e3b1df5d1fcb52` |
| `research/adaptive-tracking` | `1aff6754b6fc5ad688a7936dc26b1d4a5d4507bc` |
| `research/scientific-provenance-remediation` | `8725b672a24b0350771d68ed0fcbe3ba394d7662` |

Each exact public tag is `archive/20261208/consolidation/<former branch name>`. Both remaining remote tips (`main` and the earlier `research/final-refinement`) are unchanged. They are not yet synchronized with the canonical local product and research histories. The public remote archive contains only previously public objects.

Publication is intentionally blocked: the targeted scan of 357 unpublished pre-consolidation blobs (nine decoded gzip objects) found private field-case metadata and personal/local test details in historical commits. A scan of 4005 previously public tip blobs decoded 943 gzip objects; 931 binary blobs were not text-scanned. The matched public JWT was role `anon`. Pattern scans are not comprehensive privacy audits. Newly consolidated thesis material has not been cleared for public release. The combined metadata-edit command was blocked before execution, so the original historical/current documents were not redacted. No private unpublished commit or archive was pushed. A later edit would not remove sensitive history. Do not publish that history without an authorized privacy resolution.

## Private portable recovery

The common Git directory contains `aetron-private-archive/20261208-final-consolidation/`, outside tracked source. It includes:

- `aetron-private-history.bundle`: 834,137,473 bytes; SHA-256 `a2a19ae136a7981e38729a049acbfdb3ad4f9a18ca275082f6cf698785df4689`.
- `standalone-objects.pack`: 30,156,918 bytes, for standalone checkpoint trees and fixture blobs.
- `bundle-verification.json`: both checksums and exact 96 commit/tag and 36 tree/blob refs.
- Four complete archived worktrees with file inventories, native stash graph receipts, research binary patches and untracked tar, historical artifact receipts, field APK/IPA duplicate copies, and prior route artifacts outside Flutter's build directory.

Independent empty bare-repository restore imported the bundle, standalone pack and every exact reference; all 11 stash parent graphs verified and `git fsck --full --no-reflogs --no-dangling` passed. The base recovery bundle pins product at `7f37015b` and research at `b30d0fa2`; the final handoff revision is recorded separately. Archives occupy approximately 1.3 GiB before the small final handoff bundle. The public tags are independently recoverable from GitHub. Private material has not been transferred off this machine because no approved private destination was available; a portable, verified local recovery package is not an independent off-machine backup. Keep it in approved encrypted private storage, never the public repository.

## Final verification

| Check | Result |
| --- | --- |
| Flutter analyzer | 0 issues |
| Focused recording, measurement, route V2, raw upload/ack, eligibility, credit and ownership regression | 182/182 |
| Scientific benchmark, parity and paired GPS regression | 54/54 |
| Restored fixture hashes | Verified |
| Deno full regression | 231/231 |
| Isolated migrations | 40/40 |
| PostgreSQL regression | 8/8 |
| Isolated worker source/config verification | PASS |
| Prior real authenticated REST and automatic dispatcher | PASS; unchanged backend |
| Release preflight | Exit 1; hold enforced |
| Development launcher release attempt | Exit 1; refused |

The previous full Flutter run was 1458 passed, 25 skipped and three absent original iPhone DB/backup fixture failures; it was not repeated for this documentation/configuration consolidation. No missing evidence was fabricated. Android and iOS field builds remain pinned to `170fb6a0` and `cef10eba`; original checksums verified. The iPhone field app was installed with a separate identity; the prior launch failed because the device was locked. Physical connectivity, authenticated UI-to-worker integration and physical measurement acceptance remain unverified. Production NO-GO. The release hold and `main` are unchanged; no production deployment or merge.
