# Active thesis authoring brief

**A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**

The sole active manuscript branch is `report/thesis`. Preserve the institutional template, six research objectives, five research questions, DSRM/FEDS and the full pre-condensation baseline `c5f2526394dadcfa0ed1936b8f18e8493a1cdf7f`.

The implementation described in Chapter 3 is pinned to `b30d0fa25dca7acccea006f5f3394b327b102c78`. The default four-state EKF/P02 and earlier activity-specific comparators must remain distinct. Method selection is justified by compatible observations and evidence, not by historical algorithm-family locks.

Keep the November component report, corrected benchmark (`9c7800d2`) and quality-aware benchmark (`3cbc3333`) separate. No score is transferred to the later implementation. Preserve adverse findings, unsupported endpoints, observation coverage and uncertainty. Final physical evaluation is NOT_TESTED; RQ5 remains unanswered.

Use `./build.sh release` to verify the historical evidence and compile the document. Consult the claim traceability matrix, pending-results register and ARPS quality gates for the current limits. Do not change digests, application source or physical-result status to obtain a passing report.

The 84-page baseline is immutable in Git. Global editorial condensation is preserved in history; the current 65-page manuscript prioritizes Software Engineering design, mathematical verification and field assessment; final scientific acceptance and physical evaluation remain outstanding.

The implementation verification includes 17 exact source excerpts and 11 passing deterministic Dart component tests at b30d0fa2. The final recording build and physical field validation remain pending.

## Mandatory safeguards after owner review

- Use the original paper or scholarly book for mathematical and methodological claims; use publisher dataset records for data provenance and official platform documentation for API semantics. Check author, title, DOI, and the relevant equation/section before attributing a method or a numerical parameter. Distinguish bibliographic identity checks, abstracts and full-content verification. If a source cannot be read, state the limit or label the parameter as project-specific.
- Project GitHub records are not scholarly literature. Keep the project evidence register in review/internal_evidence.bib and the claim map separately; never use its citations as external scientific support. Do not replace a measured Aetron result with a citation to a paper that did not report that result. The release validator rejects project URLs in references.bib.
- ERDs of the deployed database require read-only catalog verification (PK/FK/unique/index constraints and nullability), not merely a migration file or similarly named IDs. Mark active and legacy tables separately; derive cardinalities from constraints. Do not invent FK edges or claim the migrations have all been deployed. Record the schema snapshot and query scope; do not export user rows or credentials.
- Before committing, verify the original evidence link roster, numerical table values, citations, diagram semantics and readable PDF layout. A successful compilation alone is not full academic verification.

## Database presentation constraint
Keep Database Design and one physical ERD on a single landscape page. The owner requires a Supabase Schema Visualizer-style diagram containing every public base-table attribute, PostgreSQL type, primary/foreign-key membership, single-column unique constraint and nullability, with lines joining actual referenced PK and FK rows. Do not substitute a key-only graph or split into multiple plates. Preserve composite and conditional constraints and view dependencies in the companion catalog; include auth.users.id only as the external identity. Vector output must remain legible when zoomed; inspect rendered page and verify column and edge coverage before release.
