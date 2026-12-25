# Aetron — thesis manuscript

**A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**

The dedicated local `report/thesis` branch contains academic manuscript materials only.

For the **active 67-page nine-records thesis report**, open [LaTeX source](docs/thesis/nine-records/main.tex), [compiled PDF](docs/thesis/nine-records/NguyenDucBao-ITITIU22238-ThesisReport.pdf), or [remaining lecturer checklist](docs/thesis/nine-records/TODO-LECTURER-27.md). This 52-file source set is synced from `research/final-refinement` (`1f19298e`); see [thesis rules](docs/thesis/AGENTS.md).

The historical 65-page `docs/thesis/` baseline at `e24c5805` (local tag `archive/20261225/report-thesis-pre-nine-records`) remains intact: [LaTeX source](docs/thesis/main.tex), [compiled PDF](docs/thesis/main.pdf), or [build instructions](docs/thesis/README.md).

The authoritative full pre-condensation baseline is commit `c5f2526394dadcfa0ed1936b8f18e8493a1cdf7f` (local tag `archive/20261208/thesis-pre-condensation`). Its original 84-page PDF is retained in Git history. The active condensed manuscript is 65 pages with five chapters and four appendices. The immediate editorial comparison baseline is `e4ab308a`. No final physical or institutional acceptance is claimed.

Application development and research belong to `research/final-refinement`; `main` is production. Historical research evidence is accessed by immutable revision through the evidence checker. No application source or development dependencies are tracked in the thesis branch tip. Historical defense and scientific presentation files remain recoverable from the baseline commit.

From this repository, run `./docs/thesis/build.sh release` to verify historical evidence and compile the manuscript. This requires local Git objects for the pinned research revisions, Python and Tectonic. Field evaluation remains NOT_TESTED; a passing build is not submission acceptance.

The active evaluation prioritizes equation-to-code verification and independently referenced field trials; the seven historical benchmark tables remain in Appendix B. See [field recording handoff](docs/thesis/FIELD_RECORD_HANDOFF.md).

The implementation verification includes 17 exact source excerpts and 11 passing deterministic Dart component tests at b30d0fa2. The final recording build and physical field validation remain pending.

The active 65-page manuscript presents Database Design and its complete physical ERD on one landscape page. See review/EDITORIAL_CORRECTIVE_ACTIONS.md and review/SUPABASE_ERD_TRACEABILITY.md (under docs/thesis/). External References and project evidence are separate; the latter remains verifiable.
