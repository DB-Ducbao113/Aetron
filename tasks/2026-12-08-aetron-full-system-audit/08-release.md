# Gate 8 — Field RC6 release engineering (production NO-GO)

Owner: `release-devops`. The only installed target in this task
is a **private diagnostic Field RC**, not production.

## Artifact and rollback

Profile application source:
`ffb6c13a2258e169688c99b0d0f374220ac1e3db`.
Bundle: `com.aetron.app.fieldrc`.
Version: `1.0.1 (6)`.
IPA: `build/field-rc6/aetron-field-rc6-ios.ipa` (private ignored path).
SHA-256: `33ebade281dbf6eaec1be5c99fd704e45bbba7425275f34cd60e13aac15662f5`.
Signing: main/Live Activity codesign verified, paired device
included, provisioning valid until 2026-12-15.
Update: in-place installation and launch PASS.
Data preservation: 3/3 Field Documents paths and SHA-256 unchanged.
Original production bundle `com.aetron.app` remained installed.

**Rollback policy:** preserve the private pre-update Documents copy
and RC5 signed artifact. Only when the owner has stopped recording
and has verified compatible field data, a signed RC5 in-place update
could be considered; no downgrade or uninstall has been performed.
Do not delete or rewrite persisted records as a rollback tactic.

## Release decision

Installation readiness: GO. Controlled diagnostic collection:
CONDITIONAL GO after physical smoke/auth/permission checks.
Scientific accuracy: NO-GO.
Public Git publication: HOLD because sensitive history is uncleared.
Production: NO-GO, no deploy/merge. The OS Gate 8 release checklist
cannot pass while QA/original evidence, independent review and
physical validation are outstanding.
