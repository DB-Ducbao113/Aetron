# Final core engine execution — 2026-12-05

The owner’s final implementation brief and Final Dataset Selection and Benchmark Policy supersede earlier One Euro selection, universal Android calibration, and independent-holdout execution prerequisites. This is implementation authorization, not a production release.

WHEN executing the System Benchmark, Aetron SHALL use the nine verified groups (Caramaschi, TU Wien Walking, TU Wien Cycling, Oxford WPD, Hervanta, SHL, CIOD, HAR-PMD, ADVIO) for every supported observation/reference endpoint. Missing references/channels SHALL mark only affected metrics NOT_SUPPORTED with reasons. Physical experiments not performed SHALL remain NOT_TESTED. Independent public holdouts, algorithm superiority and complete coverage SHALL NOT gate scoped execution.

Aetron SHALL assess only FitRec raw and Nantes/ULISS as additions, reuse existing archives/adapters, then stop screening. Indoor walking/running fallback SHALL be tested through compatible mixed recordings and controlled GNSS outages, without separate collection searches. Ground truth SHALL remain evaluator-only. Historical exposure SHALL remain development evidence.

Walking SHALL use Caramaschi two independent coordinate/velocity Kalman filters, published Q and observation variance, with documented initialization/projection/timing adaptations. Running SHALL filter GNSS speed with an explicitly documented adaptive IIR implementation and one distance authority, preserving independent map geometry. Cycling SHALL use causal bicycle quality/speed checks and Haversine, without environment/native-distance authority. Android walking SHALL use Pratama height coefficients; Android running SHALL require measured calibration. iOS SHALL reuse native distance. Existing exclusive ownership/pause/recovery and canonical metrics SHALL be preserved.

Scientific literature supplies method rationale; deterministic software verification establishes implementation correctness; scoped System Benchmark provides supporting empirical evidence; Physical Field Evaluation is the primary assessment of the completed application. Missing physical calibration SHALL NOT block unrelated implementation.

Work proceeds on an isolated checkout of research/adaptive-tracking, publishing verified checkpoints to that remote as explicitly requested in the attached brief. Preserve ekf/main and unrelated uncommitted work. No production merge/deployment.
