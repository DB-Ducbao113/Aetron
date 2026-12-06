# Thesis defense scope

**A Mobile Fitness Tracking Application for Indoor and Outdoor Activities** evaluates a practical mobile application artifact through DSRM + FEDS, Iterative Development and Formative Evaluation, a fixed Quality-Aware System Benchmark, and pending Physical Field Evaluation. [Current overview](CURRENT_RESEARCH_OVERVIEW.md) governs status; the [unchanged requirement matrix](FUNCTIONAL_REQUIREMENT_AND_PERFORMANCE_COVERAGE.md) preserves every FR-01–FR-32.

The primary scope is Walking, Running and outdoor Cycling; activity-specific GPS processing; actual native pedometer fallback for supported pedestrian intervals; rule-based environment classification; adaptive source switching; one unified engine with exclusive distance accounting; compatible public benchmark endpoints; and independently referenced Android/iOS field trials. Walking and Running share an engine across environments. Cycling has no indoor pedometer/classifier distance path.

| Implemented capability | Scientific evaluation boundary |
|---|---|
| Selected GPS processors | Supported public Walking/Cycling reference endpoints; independent Running accuracy absent |
| Native counters, iOS metres and supported step-length estimates | Constructed capture/ownership tests and scoped Oxford device-reference counts; physical native fallback accuracy untested |
| Joint rule environment classifier | Labeled compatible public epochs; false decisions and abstentions retained; physical transfer untested |
| Arbitration and exclusive accounting | Software/constructed Record/Isar/worker invariants; physical switching timing and true source ownership untested |
| Workout start/pause/resume/stop, route preview, metrics, History, local persistence, synchronization and backend reconciliation | Supporting application features and scoped software contracts; real device lifecycle/offline/remote observations remain FR-31/FR-32 NOT_TESTED |
| Energy/calorie and other derived display metrics | Implementation/canonical consistency only; physiological measurement validity is not established |
| Other existing account, profile, social or product screens | Supporting application functionality, not independently validated by this tracking benchmark or the 32-item denominator |

The thesis does not attempt to invent a novel GPS filter, establish every selected method as globally optimal, develop a new deep-learning classifier, establish clinical/medical validity, validate physiological energy expenditure, or prove superiority over every commercial application. Those exclusions constrain claims; they do not remove existing features, requirements or unfavorable measurements.

24/32 is software requirement verification coverage. FR-25–FR-32 remain physically NOT_TESTED, including outdoor accuracy, native counts/fallback, environment labels, transitions, mixed routes, stationary false movement, device lifecycle and actual synchronization. Existing poor Walking/Cycling/classification results and rejected methods remain evidence. Missing references cannot be replaced by synthetic truth or inferred physical measurements.

The only authoritative manuscript is `docs/thesis/main.tex` / `docs/thesis/main.pdf`. Overleaf sources and older scientific presentations are historical. Research publication is limited to `research/adaptive-tracking`; `main`, production and algorithms are unchanged by this consolidation.
