# Aetron — Agent workflow on `ekf`

## Mandatory cross-device synchronization (project-owner instruction)

These instructions apply to all agents working on the research branch `ekf`. Read and follow `docs/research/MASTER_RESEARCH_PLAN.md` and `docs/research/RESEARCH_EXECUTION_STATUS.md` for research scope, evidence and release gates.

- Before starting or resuming work, inspect `git status`, fetch `origin`, and synchronize with `origin/ekf` without overwriting anyone else's uncommitted work. Resolve divergence or conflicts deliberately; never force-push or reset away another agent's changes.
- After each coherent completed task, fix, experiment or reviewable checkpoint, run the applicable checks, record their actual results and commit the relevant code, tests and documentation together. Push that commit to `origin/ekf` immediately; do not wait for the entire research plan or the final release to be complete. If working in an isolated branch/worktree, coordinate integration into `ekf` before reporting the checkpoint as published. Coordinate parallel agents and serialize integration when necessary.
- Stage only intended files; exclude secrets, credentials, personal GPS traces, restricted datasets, generated local caches and unrelated changes. Never bypass checks or hide failed/skipped/blocked tests. Unfinished or failing experiments may be published as clearly labeled, isolated research checkpoints that do not break the shared working configuration; do not represent them as accepted or production-ready.
- Verify the remote contains the checkpoint (`git fetch origin` and `git merge-base --is-ancestor <checkpoint-sha> origin/ekf`, or equivalent). Include the commit SHA/link, push status, test results and outstanding blockers in every task handoff. A local commit alone is not a completed handoff. If push fails, report the actual error and local SHA; do not claim success.
- `ekf` is the shared research integration branch; `main` is production. No merge, push or deployment to `main` until the existing release gates are satisfied and release is explicitly authorized. Incremental pushes to `ekf` do not imply scientific acceptance or production readiness.
