# Regression execution

Status: **RESUMED BY OWNER 2026-12-06; QA INCOMPLETE; PRE-FIELD GATE NOT PASSED**. Baseline0098f942, build1.0.1(6120601); corrected Debug QA build1.0.1(6120606), base8175aeaa plus source fingerprintf71588f0. iPhone17Pro/iOS26.5 simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C; Android35 arm64 emulator-5580. Trusted TLS Debug build1.0.1(6120607) at5736aefa preserves403 runtime source hashes and the same fingerprint; backend transport changes to trusted TLS18867. Per-case build identities distinguish executions. Relocated QA environment verified;6120609 captures reconciled independently. Source56656bb2 rebuilt as6120610 on both platforms with data retained; per-case provenance in CONT-build-6120610-provenance.json. iOS6120612 source6140ec60 was independently verified for scoped STATS-02, STATS-04 and UI-05 native retests; see OWNER_STOP_REVIEW.md.

Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. Software QA is separate from the32 research requirements and measurement accuracy. See [resumption evidence](RESUMPTION_VERIFICATION.md) and [completion execution](COMPLETION_EXECUTION.md) for the executed scope. Current remaining-case ownership and shared-environment scheduling are in [QA resumption dispatch](QA_RESUMPTION_DISPATCH_20261206.md); no new result is credited by assigning a worker. Evidence working directory: `/Users/baobungbu/.gemini/antigravity-cli/brain/cb8bb1ef-7ce9-4066-b023-9f4c571d6100/scratch/qa-evidence-20261206/`. Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.

|Check|Actual result|Evidence|
|---|---|---|
|2026-12-07 QA-018 denied-Location Start guard + chart accessibility geometry|RED pending-preflight overlay bypass corrected; permission8PASS, chart+Analytics32PASS, combined40PASS; standard Flutter **1205 PASS /6 SKIP /0 FAIL**, analyzer0, format/diff check clean; independent read-only source review APPROVE. Android PERM-01 native still FAIL, new chart native strict48dp still NOT RETESTED; no AntiShake acceptance.|QA018_ANDROID_PERMISSION_RECOVERY_20261207.md; QA018-20261207-full-standard-final.log private SHA256 e48e05bd...; IOS_UI04_FE4_6120617_NATIVE_RETEST_20261207.md|
|QA20261206 STATS-05/QA-017 reviewed source regression|Full standard Flutter **1202 PASS /6 SKIP /0 FAIL** excluding external-data, exit0; full Flutter analyzer **0 issues**, exit0. STATS-05 interactive chart + Imperial label and QA-017 false Program Master rule independently code-reviewed APPROVE; neither case gains native PASS from source tests alone.|Commits f215ae38 and 6917a41e; STATS05_CHART_INTERACTION_FIX.md; QA_ACHIEVEMENT_PROGRAM_MASTER_20261206.md; STATS07_NEGATIVE_PATH_HANDOFF.md|
|iOS UI correction source6140ec60|1188 PASS /6 SKIP /0 FAIL; independent22Analytics/63relatedPASS; analyzer0; Simulator6120612built, scoped native STATS-02/STATS-04/UI-05 retests PASS with independent original-capture review|IOS_PRIORITY_EXECUTION.md; OWNER_STOP_REVIEW.md; evidence/IOSP-standard-1188.log.gz|
|Prior QA-011 source regression|1161 PASS /6 SKIP /0 FAIL;34 relatedPASS; analyzer0; native6120610 now scopedPASS both platforms|QA011_INDEPENDENT_VERIFICATION.md|
|Keyboard inset correction QA-010|1157 PASS /6 SKIP /0 FAIL; direct native hour/minute input and saved/reopened value verified PASS on both iOS and Android6120610, no notification-delivery claim|FIN-qa010-flutter-standard.log; DEFECT_DETAILS.md; QA011_ANDROID_NATIVE_REVIEW.md|
|Real-clock selected native controls|12 synthetic combinations;1 Flutter test PASS;13 real canonical checks PASS; analyzer0|FIN-native-custody-controls.json; FIN-native-controls-worker.log; FIN-qa009-analyze.log|
|Strict historical WP14 baseline/candidate|Contract32PASS/6FAIL; future19PASS/2FAIL; service15PASS/2FAIL; identical failures on cleanf04 and candidate|FIN-qa009-baseline-contract.log; FIN-qa009-wp14-contract-pinned.log; FIN-qa009-wp14-baseline-comparison.json|
|Resumed targeted verification|11 copied-Isar reads PASS; avatar security3 PASS; helper analyzer0; legacy output unchanged|RESUME-*-workouts.json; RESUME-*-raw.json; RESUME-legacy-snapshot.log; RESUME-avatar-security.log; RESUMPTION_VERIFICATION.md|
|All Flutter, including external-data|1130 PASS /25 SKIP /27 FAIL; exit1|logs/flutter-baseline.log; automated-baseline-failures.json|
|Standard Flutter excluding declared external-data|1129 PASS /6 SKIP /0 FAIL; exit0|logs/flutter-standard-baseline.log|
|Historical QA006 standard Flutter|1147 PASS /6 SKIP /0 FAIL; exit0|logs/flutter-standard-qa006.log|
|Calendar related regression|21 PASS /0 FAIL; component/platform-layout layer|logs/qa006-related-regression.log|
|Recovery/goal related regression|106 PASS /0 FAIL; exit0|logs/qa004-qa005-expanded-final.log|
|Native boundary regression|46 PASS /0 FAIL; host layer|logs/native-boundary-regression.log|
|Corrected standard Flutter|1137 PASS /6 SKIP /0 FAIL; exit0|logs/flutter-standard-corrections.log|
|Corrected focused widget regression|20 PASS /0 FAIL; exit0|logs/qa002-qa003-final-focused.log|
|Corrected analyzer|0 issues; exit0|logs/analyze-corrections-final.log|
|Analyzer baseline|0 issues; exit0|logs/analyze-baseline.log|
|Deno baseline|201 PASS /0 FAIL|logs/deno-baseline.log|
|Adaptive Python baseline|33 PASS /0 FAIL|logs/adaptive-python-baseline.log|
|Native pipeline characterization|33 PASS including1 opt-in matrix test;16 synthetic trials; assertions pass does not mean anti-shake criterion passes|logs/native-motion-pipeline-final.log|
|Fresh native Record exports to real canonical computation|17 PASS;16 fixture comparisons|logs/native-worker-final-retest.log|
|Isolated backend|35 migrations and6 SQL suites passed|logs/backend-startup.log|

Initial harness runs and their failures remain in logs/native-motion-pipeline.log. Recovery lifecycle metadata now finalizes partial checkpoints; sensor/distance algorithms remain unchanged. QA-002 adds metric semantics; QA-003 removes the pedestrian permission prerequisite from GPS-only Cycling. Red/green tests, independent review and native retests are documented in CORRECTION_VERIFICATION.md. Earlier failed harness runs remain retained, including the corrected worker coverage-key assertion.
