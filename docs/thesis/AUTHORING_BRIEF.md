# Thesis rewrite — final architecture and DSRM/FEDS

The user selected `docs/thesis` as the active LaTeX manuscript on 5 December 2026. The manuscript remains English and reuses the institutional template, author/supervisor identities and logo from the tracked `origin/ekf` thesis. Work is isolated from the owner's uncommitted files. `docs/thesis_overleaf`, `ekf`, `main`, application code and production data are preserved.

The user's final directive and `docs/research/AETRON_FINAL_RESEARCH_REPORT.md` govern the rewrite. The algorithm families are fixed. Parameter refinement is allowed with justified provenance and complete coverage/regression reporting. DSRM/FEDS structures the thesis; the contribution is the integrated mobile application. Primary Android/iOS Field Evaluation remains unperformed.

The owner-approved title is **A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**. One adaptive engine distinguishes Activity, Environment and Distance Source, with GPS primary and supported native fallback, including outdoors. Cycling remains outdoor-only/GPS-only. Personal calibration is optional where supported.

The corrected System Benchmark uses runtime `9c7800d2e77475b801787752f089a97a8a2af6f7` and scorer `1.2.0`. The preceding Full Thesis source at `74b190e` supplies the same-scorer paired baseline. The historical PRE proxy and its `1.1.0` comparison remain archived; they are not substituted for a corrected-runtime comparison. Severe Walking loss, residual complete abstention, false environment predictions and missing references remain visible. Physical results are not invented.

Read the claim traceability matrix, pending results register, revision changelog and build validation report for the exact completion boundary. The build checks document structure and numerical tables against sealed outputs using the existing benchmark reader and summary logic. It does not rerun sensor experiments, tune the engine, create new historical benchmark stages or deploy anything.
