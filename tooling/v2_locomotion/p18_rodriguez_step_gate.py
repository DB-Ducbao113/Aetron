"""Reference architecture scaffold for Rodriguez et al. (2018) [P18].

Citation:
  Rodriguez, G., Casado, F. E., Iglesias, R., Regueiro, C. V., & Nieto, A.
  (2018). Robust Step Counting for Inertial Navigation with Mobile Phones.
  Sensors, 18(9), 3157. DOI: 10.3390/s18093157

IMPORTANT PROVENANCE NOTE:
  Original pre-trained SVM ensemble weights and Kalman quaternion parameters
  were NOT published by the authors. This module faithfully implements the
  published recursive Bayesian state filter:
      p(x_t | y_{1:t}) = alpha * p(y_t | x_t) * p(x_t | y_{1:t-1})
  and the standard-deviation logistic likelihood estimator, with a pluggable
  SVM-ensemble probability hook (requires authorized dev-split fitting before
  empirical scoring). Classified as L2_ADAPTATION_REQUIRES_DEV_FIT.
"""

from __future__ import annotations

import math
from dataclasses import dataclass
from typing import Callable, List, Optional, Sequence


@dataclass(frozen=True)
class P18BayesStepState:
    window_index: int
    std_acc: float
    p_std_walk: float
    p_svm_walk: Optional[float]
    posterior_walk: float
    is_walking: bool


class P18BayesianWalkingFilter:
    """Recursive Bayesian walking probability tracker (Rodriguez et al. 2018)."""

    def __init__(
        self,
        *,
        std_midpoint: float = 1.2,
        std_slope: float = 3.0,
        p_stay_walk: float = 0.85,
        p_stay_nonwalk: float = 0.85,
        walk_threshold: float = 0.5,
        svm_prob_fn: Optional[Callable[[Sequence[float]], float]] = None,
    ) -> None:
        self.std_midpoint = std_midpoint
        self.std_slope = std_slope
        self.p_stay_walk = p_stay_walk
        self.p_stay_nonwalk = p_stay_nonwalk
        self.walk_threshold = walk_threshold
        self.svm_prob_fn = svm_prob_fn
        self._posterior = 0.1  # Conservative initial prior (stationary)
        self._window_idx = 0

    def reset(self) -> None:
        self._posterior = 0.1
        self._window_idx = 0

    def _std_likelihood(self, std_val: float) -> float:
        z = self.std_slope * (std_val - self.std_midpoint)
        z = max(-30.0, min(30.0, z))
        return 1.0 / (1.0 + math.exp(-z))

    def update(self, window_acc_mag: Sequence[float]) -> P18BayesStepState:
        n = len(window_acc_mag)
        if n < 2:
            std_val = 0.0
        else:
            mu = sum(window_acc_mag) / n
            std_val = math.sqrt(sum((v - mu) ** 2 for v in window_acc_mag) / n)

        p_std = self._std_likelihood(std_val)
        p_svm = self.svm_prob_fn(window_acc_mag) if self.svm_prob_fn is not None else None

        # Combined observation likelihood p(y_t | x_t = walk)
        obs_walk = p_std if p_svm is None else 0.5 * (p_std + p_svm)
        obs_walk = max(1e-4, min(1.0 - 1e-4, obs_walk))
        obs_nonwalk = 1.0 - obs_walk

        # Transition prediction p(x_t | y_{1:t-1})
        pred_walk = (
            self._posterior * self.p_stay_walk
            + (1.0 - self._posterior) * (1.0 - self.p_stay_nonwalk)
        )
        pred_nonwalk = 1.0 - pred_walk

        # Bayes update
        num = obs_walk * pred_walk
        den = num + obs_nonwalk * pred_nonwalk
        self._posterior = num / den if den > 0 else 0.0

        state = P18BayesStepState(
            window_index=self._window_idx,
            std_acc=std_val,
            p_std_walk=p_std,
            p_svm_walk=p_svm,
            posterior_walk=self._posterior,
            is_walking=self._posterior >= self.walk_threshold,
        )
        self._window_idx += 1
        return state
