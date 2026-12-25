/// Selects how admitted GPS fixes are smoothed; admission is handled separately.
/// Record defaults to [ekf4State] with adaptive GNSS correction and bearing ledger.
/// Other modes are explicit comparison or December-baseline selections.
enum GpsSmoothingMode {
  caramaschi1d,
  adaptiveIirSpeed,
  bicycleCausal,
  ekf4State,
  fixedAlpha,
  acceptedGnss,
  cartesianCv,
  traceletCv,
  oneEuro,
}
