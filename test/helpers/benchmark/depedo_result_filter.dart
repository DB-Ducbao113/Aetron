enum DePedoPrediction { negativeStep, leftStep, rightStep }

/// Filters 20 Hz CNN predictions according to Algorithm 2 of Shao et al.
/// https://doi.org/10.1109/ICC.2018.8422308
class DePedoResultFilter {
  static const _minimumNegativeStepCycles = 6;
  int _negativeCycles = 0;
  bool _readyForNewStep = false;

  bool addPrediction(DePedoPrediction prediction) {
    if (prediction == DePedoPrediction.negativeStep) {
      _negativeCycles++;
      if (_negativeCycles > _minimumNegativeStepCycles) {
        _readyForNewStep = true;
      }
      return false;
    }

    _negativeCycles = 0;
    final emitStep = _readyForNewStep;
    _readyForNewStep = false;
    return emitStep;
  }
}
