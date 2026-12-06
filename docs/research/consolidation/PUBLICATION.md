# Research publication receipt

Destination: `origin/research/adaptive-tracking`. All branch pushes are fast-forward; no force push, merge to `main`, production deployment or remote branch deletion.

| Checkpoint | Actual publication | Verification / remaining work |
|---|---|---|
| Starting freeze `19b1693e4a12f73963511178a01da72e9276848e` | Remote adaptive HEAD verified before work | Runtime3cbc3333… / fingerprint13d42095…; unrelated dirty ekf checkout isolated |
| Preservation `8367f7425c7331f30798d15c889903a39875f91f` | Push succeeded: `19b1693e..8367f742 HEAD -> research/adaptive-tracking` | `git fetch origin` and `git merge-base --is-ancestor HEAD origin/research/adaptive-tracking` exit0;959 immutable artifact identities checked,363 runtime hashes unchanged; current defense/manuscript checkpoint follows |
| Defense/manuscript `45063665ebc1fe881097e5ed1173c7c9d05de92b` | Push succeeded: `8367f742..45063665 HEAD -> research/adaptive-tracking` | Fresh fetch and ancestry check exit0; remote HEAD exactly matched this commit. 122/33/35 Python and16 Flutter tests passed; thesis/evidence/citation/layout checks passed; physical evaluation NOT_TESTED |

Six annotated archival tags under `archive/20261206/` were published and verified as tag objects and peeled commit identities in [archival_tags.json](archival_tags.json). These preserve historical branches without changing or deleting them. Unique historical commits remain recoverable.

The defense/manuscript checkpoint above contains the finalized current index, defense package and rebuilt manuscript. This receipt is committed immediately afterward as a documentation-only descendant; its own final SHA and remote ancestry are reported at task handoff, avoiding a self-referential commit hash inside its content. [Final verification](FINAL_VERIFICATION_REPORT.md), [raw logs and commands](checks.json) and [remaining physical checklist](../../defense/PHYSICAL_FIELD_EVALUATION_CHECKLIST.md) remain part of that handoff.

Open research work is Physical Field Evaluation (NOT_TESTED), eight physical requirements, unsupported independent accuracy endpoints and iOS signing/provisioning. This publication records documentation/evidence consolidation, not scientific acceptance or production readiness. Preserve `main` and `ekf` unchanged.
