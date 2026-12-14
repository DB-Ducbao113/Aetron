# Aetron — active development instructions

## Field metric repair — owner correction, 2026-12-14
When the owner requests GPS/step/calorie fixes, do not conclude after database synchronization or a successful build while leaving demonstrated measurement defects unchanged. Trace the current runtime, independently reproduce defects, repair their evidence-backed causes and verify History/Details consumers. Preserve original field archives; never force counts/distances to a reference or silently rewrite historical measurements. Verification requires original RED and fixed GREEN evidence, independent review, explicit UI results and a rebuilt simulator; physical accuracy requires a separate real-device trial.

The owner's current direction supersedes all previous plans, Phase 01 audit documents, scientific work-package mandates and historical QA ledgers. **The canonical product source and locked architecture are the starting point, not a mandatory historical algorithm roster.** Read this file as the single active development directive.

## Step capture continuity — owner correction, 2026-12-14
At Start and Resume, a missing zero-step callback must not lose the first positive native batch: anchor evidence inside the current active segment, retain capture/receipt ordering, paused offsets and the 4.5 steps/s limit. Reconcile only pending uncertain startup batches after a real contiguous 3.5-second IMU window; never revive rejected batches or borrow later gait across missing/non-gait evidence. Keep native count conservation, per-reason totals, accepted capture time, live steps/calories and Pause/Stop persistence consistent. Verify Start/Resume without a baseline callback, indoor short-window recovery, stationary/random/short shaking, sample gaps/rates and saved/live equality with original RED and fixed GREEN tests.

## Orchestrator and Welcome coverage — owner correction, 2026-12-10
The prime is the sole Orchestrator and independently verifies worker results. For NEW Orca assignments from this correction onward, use actual Codex Orca Workers with `gpt-6.1-terra` and effort `high`, superseding earlier `xhigh` defaults. Choose an account with no currently working assignment and sufficient freshly observed session/weekly capacity, preserve the observed occupancy/readiness/account/model receipts and restore the prior launch selection. A configured inactive account alone is not proof that no worker uses it; unknown occupancy must remain unknown. Historical launch evidence keeps its actual original effort.
Welcome coverage must explicitly enumerate all four pages and their Next, Back, swipe, Skip, final completion and persisted re-entry paths; a first-page logo/screenshot or unrelated passing tests never covers the complete flow. Review separation of UI rendering, state, persistence and navigation, and verify actual callers after extraction. For UI/UX connection work, compare the exact current product and UI-only branch revisions before transferring code; preserve the canonical measurement engine. Verification: each page/path has a source or executed-evidence locator and an explicit result; unrendered pages stay visually unverified.

## Goal
Complete the mobile fitness application for indoor and outdoor activities. Prioritize functional correctness, algorithm suitability for the actual application, clean code and maintainability. Use `integration/final-system-rc` for product development and `research/final-refinement` for scientific work; fetch and synchronize safely before changes. Do not modify main, deploy, or merge archived branches.

## Maintainable, scalable code
One responsibility per module; separate domain decisions, source adapters, persistence, UI state and navigation. Give types and functions short, clear names that express ownership and units. Remove obsolete paths only after checking callers, reproducibility tests and archived-data compatibility. Changing one feature must not alter neighboring contracts. Every refactor needs an independently testable boundary, focused regressions, a clean analyzer and an explicit Git diff.

Comments explain non-obvious invariants or constraints in concise keywords or short reasons. Do not insert full paper titles, long citations, historical narrations or line-by-line explanations. Keep uncertainty explicit; never replace a research algorithm in the product merely to reduce file size. Keep UI work and scientific modifications separated until both are verified.

## Algorithm suitability and implementation
For each active measurement or classification component, inspect its actual runtime callers, sensor inputs, units, assumptions, parameters and lifecycle. Consult original publications, reference code or official platform documentation directly where necessary; do not treat previous internal reports as proof of suitability. Determine whether the method supports Aetron's actual requirements and available Android/iOS sensors, real-time execution, walking/running/cycling, indoor/outdoor transitions, accuracy, latency, and resource constraints. Assess the original method versus the actual implementation. A published method is not automatically suitable; a low dataset score alone is not proof of unsuitability. Preserve a suitable method. Correct implementation or justify replacing an unsuitable method with an established appropriate one. Do not invent unsupported equations, coefficients or arbitrary thresholds; distinguish published methods, justified adaptations and application engineering policies. Record concise source links, parameter provenance and reasons alongside the relevant code or implementation commit.

## Execute feature development
Start from the locked Unified Workout Engine and the latest canonical product code. Keep activity-appropriate processors, shared pedestrian source arbitration, distinct scene and source states, exclusive distance accounting, canonical metrics, local-first persistence and client/backend consistency. Do not redesign without concrete evidence of a problem. Progress in dependency order: sensor acquisition and input contracts; GPS validation and outdoor processing; native steps, motion and anti-shake; indoor distance; environment classification and switching; unified metrics; recording lifecycle, recovery, persistence, sync, and user-facing functions. For each component inspect, assess suitability, implement or preserve, run focused checks, and commit a reviewable change. Clean code as part of each change. No new blanket audit or roadmap deliverable. Do not continue an old QA ticket merely because it was in the previous plan.

## Evidence
Use targeted tests and small reference checks that answer a concrete functional or suitability question. No mandatory dataset competitions, grid searches or full historical QA reruns. Do not tune to the final field evaluation. Final accuracy evaluation uses real phones and measuring-wheel reference distances, independently counted steps, observed scene labels and suitable references for other metrics. Record actual tests, gaps and limitations; do not claim unmeasured accuracy. Physical trials and production release are separate owner-controlled stages.

## Owner feedback and user-facing design
- Route maps — owner correction, 2026-12-14: live and recap maps render only Start and Stop/End endpoint markers plus the route polyline; never intermediate GPS-loss, weak-signal or singleton re-acquisition dots. A saved single-point route has only Start; live maps use the current user marker as the live endpoint. Verify exact endpoint marker counts and zero intermediate dots in route widget tests.

For all Orca orchestration, apply the latest `high` effort directive above; it supersedes the former `xhigh` requirement. Before launch, inspect account capacity and CLI readiness; retain actual account/model/effort receipts. Do not substitute in-process agents or fabricate worker evidence.

Every concrete owner correction must become a durable, scoped instruction in the applicable AGENTS.md or existing design rules, with the corrective behavior and verification criterion. Read those rules before subsequent edits; check the final rendered output against them. Do not put developer metadata, build timestamps, commit hashes, checksums, debug notes, generic caveats or agent handoff text in user-facing screens unless the owner explicitly requests them. Keep technical evidence in source/build records; preserve concise, task-relevant scientific attribution where needed. HTML prototypes require deliberate UI/UX design and visual QA too. Use the current canonical brand, not leftover assets. Algorithm Lab-specific corrections are maintained in `docs/defense/algorithm-lab/AGENTS.md`.

**Owner IP protection requirement (2026-12-11):** Every new or revised
design demo, prototype, screenshot or shareable design package must include
a visible, non-obstructive AETRON rights watermark, including printed
previews and no-JavaScript states. First classify the output as private
or redacted/public; do not include proprietary algorithms, exact code
snippets, internal paths, credentials or original private assets in
shareable browser-delivered files. Before any distribution, verify the
actual generated output and require explicit owner publication approval.
Never imply CSS watermarks, right-click blocking or minification can
prevent extraction of delivered client-side source. Production-facing
copyright treatment must respect usability, accessibility and applicable
third-party licenses. The scoped example and negative tests are in
`docs/defense/algorithm-lab/IP-PROTECTION.md`.

**Source Code Protection — security controls:** The source disclosure
policy and executable guard are in
`security/source-protection-policy.json` and
`security/source_protection.py`. Developer Git hooks are installed in
the common repository Git directory to cover all linked worktrees.
Run `python3 security/source_protection.py staged` before commits
and `python3 security/source_protection.py tracked` for CI
artifact/source scanning. **All pushes to public or unverifiable
remotes are blocked** by the private-only pre-push gate. This
repository currently has public Git history; changing privacy does not
undo prior exposure. Local hooks can be bypassed, so GitHub rulesets
and push protection must be configured and verified separately.
Do not change repository visibility, rewrite history, revoke access or
push solely to make these checks PASS.

## Archive
Old documents are preserved in [the historical development-docs snapshot](https://github.com/DB-Ducbao113/Aetron/tree/84a1c67614e8a79ffaa8c2cd6ad94b548379f58d); they are not active requirements. The locked architecture snapshot is [here](https://github.com/DB-Ducbao113/Aetron/blob/84a1c67614e8a79ffaa8c2cd6ad94b548379f58d/docs/research/FINAL_TRACKING_ARCHITECTURE.md) for reference only. The current runtime includes the sensor startup fix 1a310ffca6982b487b7db5dca972b55dfd621b77. Retained machine-readable fixtures and manifests under docs/ exist for test/tool compatibility, not as a development roadmap. See REPOSITORY_LAYOUT.md only for branch locations. Thesis writing belongs in `docs/thesis/` on `research/final-refinement`. No force pushes or destructive cleanup of unrelated work.
