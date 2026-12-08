# SPEC: Aetron full-system field-readiness audit — v1 | Date: 2026-12-08 | Status: DRAFT (Gate 0)

## 0. Original request (verbatim)
The authoritative verbatim input is the user's message in the current chat
headed "AETRON — FINAL FULL-SYSTEM AUDIT & FIELD DATA COLLECTION READINESS".
Its 22 sections are indexed in `00-idea.md`. A verbatim local copy was not
available through the repository tools, so **Gate 0 remains BLOCKED**.

## 1. Confirmed playback
User-directed scope: audit the local canonical Field RC, retain current
scientific methods, correct reproducible defects, independently review changes,
exercise complete QA, protect private data and prepare device recording.
This playback is reconstructed from the explicit request and is not a
separate post-spec user confirmation. Confirmation status: NOT VERIFIED.

## 2. Problem & Goal (WHY)
The installed iPhone Field RC4 has passed selected tests but has incomplete
evidence for cellular-to-LAN transitions, original Isar backups, long-lived
native tracking, comprehensive user journeys and physical accuracy.
Goal: safely collect trustworthy real-world evidence and expose remaining
failures, without certifying capabilities beyond measured tests.

## 3. Users & Context (WHO / WHERE)
The owner records on a physical iPhone 15 Pro Max using
`com.aetron.app.fieldrc` and an authenticated local Supabase QA stack.
The canonical product is `integration/final-system-rc` on the linked Mac;
production, research and thesis are separate preserved branches.

## 4. Scope
### 4.1 In scope
Flutter UI, recording engines, native iOS/Android bridges, local Isar,
Supabase authentication/database/functions, automation, accessibility,
field network, scientific invariants, privacy and build handoff.
### 4.2 Out of scope
- Production deployment, App Store submission or merge to `main`.
- Public Git publication of unpublished sensitive ancestry.
- New scientific algorithm studies, model retuning or architecture redesign.
- Destructive database resets or deletion of installed apps.
### 4.3 Invariants (must not break)
Preserve raw observations and original units, exclusive distance accounting,
recorded vs credited metrics, owner isolation, local-first custody, Field RC
bundle identity, installed data and existing scientific provenance.

## 5. Functional requirements (EARS: WHEN … THE SYSTEM SHALL …)
REQ-01: WHEN inspecting source THE AUDIT SHALL use the current local product
revision and registered Agent Company OS rather than outdated remote code.
REQ-02: WHEN an active role is routed THE AUDIT SHALL cite its registered
`SKILL.md`, owner, gate, applicable evidence and independent checker.
REQ-03: WHEN inventorying production THE AUDIT SHALL enumerate all handwritten
mobile, database, backend and test source paths and classify coverage.
REQ-04: WHEN recording starts, pauses, resumes, recovers or finalizes THE
SYSTEM SHALL retain accepted sensor evidence and canonical metric ownership.
REQ-05: WHEN sensor input is invalid, missing, repeated or reversed THE
SYSTEM SHALL reject unsupported distance and steps without fabrication.
REQ-06: WHEN network or authentication is unavailable THE SYSTEM SHALL
retain local unsynced custody and allow subsequent exact acknowledgement.
REQ-07: WHEN Field RC has Internet without QA LAN access THE UI SHALL
indicate backend unavailability and permit sync on restored reachability.
REQ-08: WHEN synchronizing THE SYSTEM SHALL enforce account, retry,
revision, nonce and raw evidence authority contracts.
REQ-09: WHEN backend processing runs THE WORKERS SHALL honor
auth/RLS and never fabricate an eligibility or map-match result.
REQ-10: WHEN displaying or aggregating workouts THE SYSTEM SHALL separate
recorded metrics from allowed achievement credit on every consumer.
REQ-11: WHEN viewing an Aetron screen THE UI SHALL expose meaningful
normal/loading/empty/error/success states as applicable and accessible controls.
REQ-12: WHEN native callbacks race a stop/restart THE CHANNEL SHALL
discard stale observations and preserve permission/lifecycle policies.
REQ-13: WHEN evaluating performance THE AUDIT SHALL use actual measured
profile/release traces and label unmeasured device characteristics.
REQ-14: WHEN handling GPS, accounts and keys THE SYSTEM SHALL protect private
data, auth boundaries, signed worker dispatch and non-public Git history.
REQ-15: WHEN modifying source THE DEVELOPER SHALL prove a defect, implement
a narrow correction and record full regression and independent review.
REQ-16: WHEN executing full Flutter tests THE AUDIT SHALL report all
unfiltered identities, skips and original-database failures without hiding them.
REQ-17: WHEN the runtime changes THE RELEASE ROLE SHALL prepare a signed
profile-mode field build with source identity, checksum and preserved phone data.
REQ-18: WHEN collecting field trials THE OWNER SHALL retain raw GPS/step
evidence and independent references across all requested scenarios.
REQ-19: WHEN delivering THE ORCHESTRATOR SHALL record the requested three
artifacts, gate blockers, repo state and five distinct GO/NO-GO decisions.

## 6. Non-functional requirements (performance / security / platforms)
iOS and Android app, macOS builder; no cost-incurring hosted service; private
LAN-only Supabase QA; no fabricated physical evidence; no force-push; no
automatic permissions weakening. Resource performance requires actual
profile/release instrumentation and provenance.

## 7. References & anti-references
Agent Company OS `5241f586` local clone, registry, workflow and validators;
Aetron source baseline `871a04a4`; prior audit and RC4 handoff.
Do not rely on old research benchmark verdicts for runtime accuracy or on
Internet connectivity alone to infer LAN backend availability.

## 8. Success criteria (measurable)
- SC-01: account for all 40 registered skills and the 10 retired aliases;
  registry validator exits 0.
- SC-02: capture 100% of source-path inventory classes and all 22 user
  requirement sections; report coverage gaps explicitly.
- SC-03: all 14 architecture negative controls and full Flutter suite run;
  failures/skips are listed by identity.
- SC-04: 233 Deno cases and 8 isolated SQL scripts run, with no production mutation.
- SC-05: profile iOS build includes exact Git revision and valid provisioning;
  the Field RC and original production apps remain installed.
- SC-06: 0 silent raw data loss in automated fault cases; physical-device
  accuracy remains unverified until independent references are supplied.

## 9. Clarifications
| # | Question | Answer | Impact |
| --- | --- | --- | --- |
| 1 | Production allowed? | Explicitly no | Keep production HOLD |
| 2 | Change algorithms? | Only narrowly for reproduced defects | Preserve current methods |
| 3 | Original iPhone backups available? | Not in active test inputs | Full QA gate blocked |
| 4 | Can a second worker independently review? | Worker isolation unavailable | Gate 5b blocked pending real checker |
| 5 | Has a separate playback approval occurred? | Not verified | Gate 0 cannot PASS |

## 10. Assumptions & open items
- [ASSUMPTION] Existing Field account and isolated backend remain the only
  authorized endpoints for these diagnostic tests.
- [TBC] owner: device operator; settle date: 2026-12-08 — physical
  movement and screen-lock trials and independent measuring-wheel references.
- [TBC] owner: Orchestrator; settle date: 2026-12-08 — independent reviewer
  observation and full Gate 0 playback/verbatim archive.

## 11. ROUTING DECISION (per workflow/ROUTING-MATRIX.md)
**Owning module(s)/domain in scope:** Flutter recording/connectivity, native
Core Motion bridges, Isar repository, Supabase QA, field acceptance and security.

**Layers/modules explicitly OUT of scope:** public production deployment,
historical research worktrees, thesis source, web/3D/video reconstruction.

Boundary evidence: `lib/core/providers/connectivity_providers.dart`,
`lib/features/workout/presentation/providers/workout_providers.dart`,
`ios/Runner/AetronStepSensorPlugin.swift` and backend worker entrypoints.

| Order | Role | Routed | Reason | Input → Output |
| --- | --- | --- | --- | --- |
| 0 | orchestrator-intake | Yes | Mandatory intake | Spec, STATUS, coverage |
| 1 | business-analyst + scientific-literature-researcher | Yes | Workflow and method meaning | Acceptance trace |
| 2 | solution-architect + backend-system-design + scientific-method-reviewer | Yes | Boundaries and measurement | Architecture evidence |
| 3 | ui-ux-design | Yes | Field-facing screens | UX/accessibility evidence |
| 4 | security-engineer | Yes | Credentials, GPS, account isolation | STRIDE/permission matrix |
| 5 | developer + Flutter/backend/scientific specialists | Yes | Reproducible repairs | Diff and regression |
| 5b | code-review | Yes | Independent checker requirement | BLOCKED: worker isolation |
| 6 | integration-engineer | Yes | Sync and QA pipeline | E2E evidence |
| 7 | qa-tester + mobile/scientific validation specialists | Yes | Field regression | BLOCKED: private inputs |
| 8 | release-devops | Yes | Field build comparison | Conditional readiness |

12-question routing: stateful behavior yes; architecture yes; visible
interface yes; backend changes no new contract, verification yes; database
mutation no; sensitive data yes; cross-layer join yes; real user yes; field
release yes; reproducible bugfix yes; text-only no; creative redesign no.
Spec Kit tools excluded because the Aetron repo has no initialized
`.specify` workspace. See `FINAL_ROLE_COVERAGE.json` for all 40 IDs.

## 12. REQUIREMENT INVENTORY & SOURCE COVERAGE
| Segment | What the user asked | Type | Handled at | Status |
| --- | --- | --- | --- | --- |
| S-01 | Operating OS framework | requirement | REQ-01, REQ-02 | mapped |
| S-02 | Current product | requirement | REQ-01 | mapped |
| S-03 | Product audit objective | requirement | REQ-15 | mapped |
| S-04 | Role execution | requirement | REQ-02 | mapped |
| S-05 | System inventory | requirement | REQ-03 | mapped |
| S-06 | Recording/scientific | requirement | REQ-04, REQ-05 | mapped |
| S-07 | Custody/sync | requirement | REQ-06, REQ-08 | mapped |
| S-08 | Field networking | requirement | REQ-07 | mapped |
| S-09 | Backend/schema | requirement | REQ-08, REQ-09 | mapped |
| S-10 | Eligibility/achievements | requirement | REQ-10 | mapped |
| S-11 | UI/accessibility | requirement | REQ-11 | mapped |
| S-12 | iOS/Android | requirement | REQ-12 | mapped |
| S-13 | Performance | requirement | REQ-13 | mapped |
| S-14 | Security/privacy | requirement | REQ-14 | mapped |
| S-15 | Code quality/architecture | requirement | REQ-15 | mapped |
| S-16 | Independent review | requirement | REQ-15 | mapped |
| S-17 | Full regression | requirement | REQ-16 | mapped |
| S-18 | Defect correction | requirement | REQ-15 | mapped |
| S-19 | Git cleanup | constraint | REQ-19 | mapped |
| S-20 | Build | requirement | REQ-17 | mapped |
| S-21 | Trial protocol | requirement | REQ-18 | mapped |
| S-22 | Deliverables | requirement | REQ-19 | mapped |

Coverage result for 22 *section-level* segments: Segments: 22 · Mapped: 22 · Unmapped: 0.
Atomic verbatim clause-level mapping remains BLOCKED and must not be
inferred from this section summary.

## 13. Roadmap
| Phase | Scope | Acceptance milestone |
| --- | --- | --- |
| 1 | Registry, intake, prior source evidence | Valid registry; Gate 0 blocked items documented |
| 2 | Scientific, custody and LAN connectivity | Defect reproduced; focused regression |
| 3 | Broader tests and independent review | Evidence-based test ledger; uncovered inputs blocked |
| 4 | Signed Field RC and trials | Verified source/build/device data; manual field gates |
