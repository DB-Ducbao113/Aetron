# Independent scientific/source-conformance review

Date: 5 December 2026. Reviewer: independent `scientific_review` agent; not an author of the manuscript. Scope: the five chapters, abstract, Appendices A–J and the scientific content of all sixteen TikZ figures in `docs/thesis/`. This report reviews the available evidence and wording; it does not validate the Core Engine scientifically.

## Scope and verification

- Reviewed the declared thesis source snapshot `99f66da380998b7fcf08346125702a367534a8b2`, executable `5ce3e8404de5d2a4ab85b13097134c138ec90552`, initial coordinated configuration `02d353c983696beb4e8750a4ba61508e99232b4a` / runtime `fa735368f82cff585f20645918f6b305e7409467`, and completed Round 1 publication `d95f3ab424077107ed31ca928ca8996491c81e1c`.
- Read the master plan and execution status, final selections, component locks, integration matrix, parameter registry, reproduction matrix, Benchmark 1A/2 reports, Group A Round 1/2 reports, and relevant motion/metric provenance records. Inspected the live admission/finaliser, source adapters and public replay-construction code where needed.
- Re-ran `git fetch origin`, `git status --short --branch` and `git rev-list --left-right --count HEAD...origin/ekf`: at review start, `ekf` and `origin/ekf` were synchronized at `8a4725c8c53cb6b51dd8f01622d9f625aee0adf7` (0 ahead / 0 behind). Existing unrelated work was preserved. That newer documentation checkpoint does not add a runtime change to the declared thesis snapshot.
- Independently checked the published Forest step-validation summary, Xu paper and Gilgen-Ammann wheel-reference protocol against their primary publisher pages. Checked the Adult Compendium age scope against its official site. This was a targeted source check, not a complete re-audit of every bibliography entry.
- No application tests, measurement benchmarks, sealed/protected payloads or raw participant traces were executed or accessed. PDF build and visual inspection are owned by the lead integrator and are outside this review's independently verified scope. No manuscript files were edited by this reviewer.

## Findings

### S1 — [SHOULD FIX] Distinguish historical Verisense non-adoption from current suitability

Locations at initial review: `chapters/ch2_literature_review.tex:77`, `chapters/ch4_evaluation.tex:70`; compare `appendices/appB_selection.tex:16`.

The narrative says genuine-Walking performance did not support substitution and that the alternatives were rejected. The current lock correction explicitly states that Verisense suitability must not be vetoed solely for worse counts (`docs/research/COMPONENT_SELECTION_LOCKS_20261205.md:15`). The older Agent A A1 experiment did record those non-adoption decisions and adverse numbers; preserving that history is appropriate. Leaving its historical decision unqualified makes the current selection rationale contradict the appendix and the later owner correction.

Suggested correction: describe those as the earlier A1 empirical non-adoption outcomes, retain all reported adverse results, and state that present eligibility depends on the required function and source/input/processing compatibility rather than aggregate performance alone. Owner: lead integrator, before publication. This does not require a new experiment or a change to the selected runtime.

**Resolved on re-review.** Chapter 2 line 77 and Chapter 4 line 70 now call the adverse outcomes historical empirical evidence, explicitly record the later correction, and preserve input/source prerequisites. The quantitative outcomes remain unchanged.

### S2 — [SHOULD FIX] Disclose exact Compendium age scope and unenforced applicability

Locations at initial review: `chapters/ch2_literature_review.tex:131`, `chapters/ch2_literature_review.tex:138`, `chapters/ch3_system_design.tex:204`; related `appendices/appB_selection.tex:24`.

The manuscript gives only a general adult-population condition. The source record specifically says the Adult Compendium's age 19–59 applicability is not enforced in the worker profile input (`docs/research/ALGORITHM_REPRODUCTION_MATRIX.md:106`). The [official Adult Compendium page](https://pacompendium.com/adult-compendium/) confirms this age range. The six exactly reproduced Running ranges retain this population boundary as well as their speed bounds; arithmetic and table parity do not remove it.

Suggested correction: state ages 19–59 explicitly and disclose that current worker qualification does not enforce that condition. Keep the six-range formula/lookup lock separate from individual or out-of-domain energy validity. Owner: lead integrator, before publication. No runtime alteration is requested by this review.

**Resolved on re-review.** Chapter 2 lines 131/138 and Chapter 3 line 204 now state the exact age scope, unenforced worker condition and its applicability to the locked Running intervals. Pending-results entry P12 also retains this limitation.

### S3 — [SHOULD FIX] State what the zero Running shake control actually tests

Locations at initial review: `chapters/ch4_evaluation.tex:86`, `chapters/ch4_evaluation.tex:261`.

The zero official Running steps are accurately reported, but the nearby explanation should identify the missing native-count input. `tooling/verification/integrated_benchmark/global_inputs.py` constructs ShakeUnlock cases from acceleration-only motion events. The selected Running authority is the native OS counter, while Xu/Oak detections are not permitted to add Running steps. Consequently, zero credited steps verifies dispatch isolation on those replay inputs; it cannot establish a native counter's ability to reject shaking on a physical iPhone. The source Benchmark 1A report identifies this control as native-only Running rejecting the Walking detector (`docs/research/BENCHMARK_1A_REPORT.md:151`), and native efficacy remains device evidence.

Suggested correction: add that limitation directly beside the zero result, preserving the measured count and denominator. Owner: lead integrator, before publication.

**Resolved on re-review.** Chapter 4 line 261 now identifies absent native-count input, explicitly restricts the conclusion to Oak/Xu dispatch isolation, and states that native-counter nuisance efficacy remains unmeasured. Code inspection of `global_inputs.py:143–158` confirms that the cases contain acceleration-only motion events; no raw trace was opened.

### S4 — [NIT] Align the WP-15 foundation label with the Compendium reference

Location at initial review: `appendices/appA_traceability.tex:23`.

WP-15 is labelled `[M, P, E]`, although the manuscript's foundation table classifies the Adult Compendium as a published scientific reference. Include `[S]` for that reference and retain `[M]` for arithmetic and `[E]` for mapping/ownership policy. Retain `[P]` only if a specific platform-contract subfunction is intended. This is a taxonomy consistency issue, not an erroneous energy result.

**Resolved on re-review.** Appendix A line 23 now uses `[S, M, E]`.

## Confirmed substantive boundaries

The reviewed manuscript correctly distinguishes the initial configuration from the completed 5ce3e84 replay and the diagnostic-only Round 2 search. Its Round 1 table agrees with the source report, including worsening TU Wien/PedROAM absolute errors despite lower MAPE, worse integrated Caramaschi error, worse SHL stillness F1 and mixed Cycling position endpoints. It identifies the fresh paired 254-session baseline separately from the archived full invariant comparison.

The manuscript preserves G08 failure (986 seated and 976 standing false steps, 77/290 and 78/290 positive trials), treats unavailable stored-zero distance as abstention, and states the absence of matched Running distance truth. It does not promote client–worker agreement to route accuracy or claim raw payload byte identity after the recovery-label changes. It confines the Apple motion cue to its documented GNSS-edge scope, separates spherical canonical distance from offline Karney cleaning, and limits interpolation to display geometry.

The physical discussion distinguishes the approved three-record functional outing from the proposed eighteen-trial wheel pilot. The prospective calibration, marked-course, repeated-pass, reference-lock and paired-error procedures are consistent with the field protocol. No physical or physiological result is invented. The [Gilgen-Ammann primary study](https://mhealth.jmir.org/2020/6/e17118/) supports the cited use of a wheel reference and a within-5% descriptive criterion; the thesis appropriately avoids importing its entire design or an equivalence conclusion into the small Aetron pilot.

Benchmark 1B remains SEALED / NOT EXECUTED, Benchmark 2 remains NOT TESTED, and the system remains DEVELOPMENT CANDIDATE — NOT FROZEN. No system-wide scientific acceptance, release authorization, production efficacy or population inference is asserted.

## Verdict

**APPROVE for the evidence-bounded thesis reconstruction. No scientific blocker was found, and all four review findings were addressed and rechecked.** This approval covers source-conformance and scientific-claim boundaries only. It does not cover the lead's PDF/build checks, exhaustive bibliographic metadata verification, independently rerun algorithm results, held-out acceptance, physical efficacy or production readiness. Remaining application/research limitations are documented in the manuscript and pending-results register; they are not represented as completed validation.

Publication handoff: this reviewer made no commit or push, as explicitly assigned. The lead integrator owns the combined documentation commit, push to `origin/ekf`, remote-ancestry verification and final handoff SHA. `main` remains outside scope.
