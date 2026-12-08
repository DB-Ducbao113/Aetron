# Safe remote publication review — Aetron Field RC 4

Date: 2026-12-08. Intended candidate source: the canonical local
`integration/final-system-rc` branch descended from `b6ce2860`.

**Decision: HOLD. Do not push this branch, any unpublished ancestor, or private
archive refs to the public origin.** No remote references were modified.

## Full reachable object enumeration

The read-only audit ran:

```sh
python3 tooling/verification/reachable_git_audit.py HEAD \
  --output build/architecture-audit/reachable-current.json
```

At `b6ce2860`, the exact source revision examined before additional native
changes, `git rev-list --objects HEAD` enumerated **15,779 reachable Git
objects**: 760 commits, 6,703 trees and 8,316 blobs (670,518,445 bytes of
blob payload). Every object was consumed by Git's object stream. The script
classified 1,990 blobs as binary, retained only object IDs/paths/flags in an
ignored local report and emitted no secret values or GPS coordinates.

The preliminary marker scan flagged **48 objects**: 10 potential JWT matches,
30 potential location-evidence matches, four sensitive-assignment matches,
and five path-risk matches (categories can overlap). These are **screening
signals**, not proof that each marker is a valid credential or an individual's
location; equally, unflagged text or binary objects are not certified safe.
The earlier `REPOSITORY_CONSOLIDATION.md` already documented private field-case
metadata in unpublished commits. This independent pass does not revoke that
finding. An object reachable anywhere in ancestry can be transmitted when
publishing the branch, even if the current tree no longer contains that file.

The audit's private JSON report remains ignored under `build/`. Re-run the
checker after the final source commit; added test/docs objects must be included
in the publication decision. Do not paste or upload flagged object contents.

## Permitted preparation route; publication remains gated

1. Preserve the existing full-history private recovery bundle and archive
   checksums outside the public repository. Verify recoverability from a
   disconnected or private store before considering any pruning. Do not delete
   original branch, research, thesis, worktree or archive refs.
2. Construct a **new source-only snapshot** in an ignored private directory
   using an explicit reviewed path allowlist and content scanning. Exclude
   field GPS traces, Isar/SQLite files, device dumps, backups, all local
   environment and credentials, private exports, field fixtures and archives.
3. Review all included text and binary artifacts for secrets, private
   geolocation, account identities, embedded tokens and provenance/licensing;
   preserve needed public research attributions. Verify a source-only
   checkout can still build and run required tests with synthetic fixtures.
4. If a public repository is approved, publish that sanitized snapshot as the
   **root commit of a new history** or to a newly approved private repository.
   It must not inherit the original unpublished ancestry. Never force-update
   `main`, existing shared branches or tags.
5. Require explicit owner clearance for the final snapshot and destination.
   Upload only after redaction review; a positive regex scan or clean worktree
   cannot establish privacy clearance.

Nothing in this plan licenses disclosure of the private backup itself. The
product and research histories remain fully recoverable locally. The current
revision is useful for private field validation, **not** approved for public
remote publication.
