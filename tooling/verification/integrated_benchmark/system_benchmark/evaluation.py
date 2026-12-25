"""Deterministic, reference-independent-of-inference system benchmark scoring.

The engine receives session['events']; this module alone reads session['truth'].
No interpolation, sampling-rate inference, imputed sensors, or fabricated reference
values are used. The unit of statistical independence is a recording/group, not
its individual timestamped epochs. These functions produce descriptive scores;
they do not establish scientific acceptance or confidence intervals.

Accepted references:
  truth.distance_m / truth.steps: independent whole-recording totals;
  truth.distance_samples / truth.step_samples: timestamped reference snapshots;
  truth.environment_labels: [{timestamp_ms, environment|label}, ...];
  truth.transitions: [{timestamp_ms, to_source}, ...].

Timestamped references are matched to engine snapshots at the SAME timestamp.
The absence of a physical timestamp never justifies inventing a frame interval.
"""

from __future__ import annotations

from collections import Counter
import math
import statistics


MODULES = ("outdoor", "indoor", "environment", "switching", "steps", "coverage", "stationary")
EVALUATED = "EVALUATED"
NOT_TESTED = "NOT_SUPPORTED"  # No eligible independent reference was supplied.
UNAVAILABLE = "UNAVAILABLE"  # Eligible reference, but runtime output is missing.
ENVIRONMENTS = ("indoor", "outdoor")
UNKNOWN = "uncertain"


def _number(value):
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return None
    value = float(value)
    return value if math.isfinite(value) else None


def _name(value):
    return value.strip().lower() if isinstance(value, str) else None


def _normalized_source(value):
    source = _name(value)
    return {"gps": "gnss", "location": "gnss", "step": "steps",
            "pedometer": "steps"}.get(source, source)


def _records(value):
    return [row for row in value if isinstance(row, dict)] if isinstance(value, list) else []


def _timed(rows, field):
    """Keep real numeric timestamps; ignore sample-index-only observations."""
    result = []
    for row in _records(rows):
        time = _number(row.get("timestamp_ms"))
        if time is not None and field in row:
            result.append((time, row[field]))
    return result


def _output_samples(output):
    return _records(output.get("samples")) if isinstance(output, dict) else []


def _by_timestamp(samples):
    # Retain the most recent original record for duplicated timestamps; count
    # duplication separately instead of silently manufacturing more support.
    result = {}
    for sample in samples:
        at = _number(sample.get("timestamp_ms"))
        if at is not None:
            result[at] = sample
    return result


def _unambiguous_timestamps(pairs):
    """Collapse repeated identical labels; exclude conflicting reference times."""
    seen = {}
    ambiguous = set()
    for at, value in pairs:
        if at in seen and seen[at] != value:
            ambiguous.add(at)
        seen[at] = value
    return sorted(((at, value) for at, value in seen.items() if at not in ambiguous)), len(ambiguous)


def _metric_status(status, reason, **fields):
    return {"status": status, "reason": reason, **fields}


def _report_value(source, field, undefined_reason="METRIC_NOT_DEFINED"):
    """Scalar metric view consumed by the shared report/compare API."""
    value = _number(source.get(field))
    if source["status"] == EVALUATED and value is not None:
        return _metric_status(EVALUATED, None, value=value)
    return _metric_status(source["status"] if source["status"] != EVALUATED else NOT_TESTED,
                          source.get("reason") or undefined_reason, value=None)


def _error_metric(pairs, unit):
    """MAPE excludes zero references but retains them in MAE/RMSE/bias."""
    if not pairs:
        return _metric_status(UNAVAILABLE, "NO_MATCHED_OUTPUT", n=0)
    errors = [estimate - reference for reference, estimate in pairs]
    positive_refs = [(r, e) for r, e in pairs if r > 0]
    mape = (statistics.mean(100.0 * abs(e - r) / r for r, e in positive_refs)
            if positive_refs else None)
    return _metric_status(
        EVALUATED, None, n=len(errors),
        **{f"mae_{unit}": statistics.mean(map(abs, errors)),
           f"rmse_{unit}": math.sqrt(statistics.mean(e * e for e in errors)),
           f"bias_{unit}": statistics.mean(errors)},
        mape_pct=mape, mape_n=len(positive_refs),
        zero_reference_n=sum(r == 0 for r, _ in pairs),
        errors=errors,
    )


def _reference_pairs(truth, samples, scalar, series, sample_field, unit, output=None):
    """Use paired timed snapshots when present; otherwise use final total only."""
    snap = _by_timestamp(samples)
    if series in truth and isinstance(truth[series], list):
        references = [(at, _number(value)) for at, value in _timed(truth[series], sample_field)]
        references = [(at, value) for at, value in references if value is not None and value >= 0]
        references, conflicting_n = _unambiguous_timestamps(references)
        if not references:
            return _metric_status(NOT_TESTED, "NO_UNAMBIGUOUS_TIMED_REFERENCE", n=0,
                                  conflicting_reference_timestamps_n=conflicting_n)
        pairs = []
        for at, ref in references:
            engine = snap.get(at)
            estimate = _number(engine.get(sample_field)) if engine is not None else None
            if estimate is not None and estimate >= 0:
                pairs.append((ref, estimate))
        metric = _error_metric(pairs, unit)
        metric.update(reference_n=len(references), matched_n=len(pairs),
                      coverage=len(pairs) / len(references), alignment="exact_timestamp",
                      conflicting_reference_timestamps_n=conflicting_n)
        return metric

    reference = _number(truth.get(scalar))
    if reference is None or reference < 0:
        return _metric_status(NOT_TESTED, "NO_INDEPENDENT_REFERENCE", n=0)
    # A whole-session total is compared to the last chronological engine
    # snapshot, not to each epoch (which would create false observations).
    terminal = None
    for sample in sorted(samples, key=lambda row: _number(row.get("timestamp_ms"))
                         if _number(row.get("timestamp_ms")) is not None else -math.inf):
        at = _number(sample.get("timestamp_ms"))
        if at is not None:
            terminal = sample
    if terminal is None:
        return _metric_status(UNAVAILABLE, "NO_ENGINE_SAMPLES", n=0, reference_n=1, matched_n=0, coverage=0.0)
    # Workout-level totals are exported after *all* replay events. The last
    # event may be IMU/pressure, which has no per-event distance field.
    # Use the actual engine's final exported total when available rather than
    # treating a trailing non-distance sensor as a tracking failure.
    estimate = _number(output.get(sample_field)) if isinstance(output, dict) else None
    if estimate is None:
        estimate = _number(terminal.get(sample_field))
    if estimate is None or estimate < 0:
        return _metric_status(UNAVAILABLE, "INVALID_TERMINAL_OUTPUT", n=0,
                              reference_n=1, matched_n=0, coverage=0.0)
    metric = _error_metric([(reference, estimate)], unit)
    metric.update(reference_n=1, matched_n=1, coverage=1.0,
                  terminal_timestamp_ms=terminal.get("timestamp_ms"),
                  alignment="whole_recording_terminal")
    return metric


def _available(channel):
    """Only explicit false availability may invalidate a claimed source."""
    if isinstance(channel, bool):
        return channel
    if isinstance(channel, dict) and isinstance(channel.get("available"), bool):
        return channel["available"]
    return None


def _source_channel(source):
    if source in ("gnss", "gps", "location"):
        return ("gnss", "gps", "location")
    if source in ("pdr", "step", "steps", "pedometer"):
        return ("steps", "step", "pedometer")
    if source in ("imu", "inertial"):
        return ("imu", "inertial", "accelerometer")
    return ()  # Fused and unknown names cannot be assumed invalid.


def _source_audit(session, output):
    samples = _output_samples(output)
    channels = session.get("channels", {})
    channels = channels if isinstance(channels, dict) else {}
    backwards = same_time = same_time_gain = same_time_gain_n = negative_delta = 0
    missing_time = invalid_distance = missing_source = conflicting_disposition = 0
    unsupported_sources = Counter()
    source_changes = 0
    credit_ids = set()
    credit_n = unverified_gain_n = 0
    duplicate_credit_m = 0.0
    previous_credit_end = None
    prev_t = prev_d = prev_d_t = prev_source = None
    for row in samples:
        timestamp = _number(row.get("timestamp_ms"))
        distance = _number(row.get("distance_m"))
        source = _normalized_source(row.get("active_source"))
        if timestamp is None:
            missing_time += 1
        elif prev_t is not None:
            backwards += timestamp < prev_t
            same_time += timestamp == prev_t
        if "distance_m" in row and (distance is None or distance < 0):
            invalid_distance += 1
        if timestamp is not None and distance is not None and distance >= 0:
            gain = max(0.0, distance - (prev_d if prev_d is not None else 0.0))
            start, end = _number(row.get("credit_start_ms")), _number(row.get("credit_end_ms"))
            credit_id = row.get("credit_id")
            if isinstance(credit_id, str) and start is not None and end is not None and start < end <= timestamp:
                credit_n += 1
                if credit_id in credit_ids or (previous_credit_end is not None and start < previous_credit_end):
                    duplicate_credit_m += gain
                credit_ids.add(credit_id)
                previous_credit_end = max(end, previous_credit_end or end)
            elif gain > 1e-9:
                unverified_gain_n += 1
            if prev_d is not None and prev_d_t is not None:
                delta = distance - prev_d
                if delta < -1e-9:
                    negative_delta += 1
                if timestamp == prev_d_t and delta > 1e-9:
                    same_time_gain += delta
                    same_time_gain_n += 1
            prev_d = distance
            prev_d_t = timestamp
        if source is None or source in ("", "unknown", "uncertain", "none"):
            missing_source += 1
        else:
            if timestamp is not None and prev_source is not None and prev_source != source:
                source_changes += 1
            if timestamp is not None:
                prev_source = source
            keys = _source_channel(source)
            explicitly_declared = [_available(channels[k]) for k in keys if k in channels]
            if explicitly_declared and all(v is False for v in explicitly_declared):
                unsupported_sources[source] += 1
        if row.get("accepted") is True and row.get("rejected") is True:
            conflicting_disposition += 1
        if timestamp is not None:
            prev_t = timestamp
    return {
        "sample_n": len(samples), "missing_timestamp_n": missing_time,
        "backward_timestamp_n": backwards, "duplicate_timestamp_n": same_time,
        "same_timestamp_distance_gain_n": same_time_gain_n,
        "same_timestamp_distance_gain_m": same_time_gain,
        # Co-timed snapshots can precede a valid GPS interval closure. Time
        # coincidence alone is not evidence of duplicated measurement credit.
        "suspected_duplicate_distance_m": None,
        "confirmed_duplicate_distance_m": duplicate_credit_m if credit_n and not unverified_gain_n else None,
        "credited_intervals_checked_n": credit_n,
        "unverified_distance_gain_n": unverified_gain_n,
        "distance_decrease_n": negative_delta,
        "invalid_distance_n": invalid_distance,
        "missing_or_uncertain_source_n": missing_source,
        "source_change_n": source_changes,
        "explicitly_unavailable_source_n": sum(unsupported_sources.values()),
        "explicitly_unavailable_sources": dict(sorted(unsupported_sources.items())),
        "accepted_and_rejected_n": conflicting_disposition,
        # Do not accidentally duplicate private route or sensor details in a
        # scientific report merely because a runtime diagnostic contains them.
        "engine_diagnostics_present": isinstance(output, dict) and isinstance(output.get("diagnostics"), dict),
        "engine_coverage_present": isinstance(output, dict) and isinstance(output.get("coverage"), dict),
    }


def _environment_metric(truth, samples):
    references = _records(truth.get("environment_labels"))
    labels = [(at, row.get("environment", row.get("label"))) for row in references
              if (at := _number(row.get("timestamp_ms"))) is not None]
    alignment = "exact_timestamp"
    if not labels:
        # Some published recordings have reference labels per indexed epoch
        # but no measured clock. Classification remains valid on the explicitly
        # paired observation index; temporal transition latency does not.
        for row in references:
            idx = _number(row.get("sample_index"))
            label = row.get("environment", row.get("label"))
            if idx is not None:
                labels.append((idx, label))
        alignment = "explicit_sample_index_no_physical_time"
    labels = [(at, _name(label)) for at, label in labels]
    labels = [(at, label) for at, label in labels if label in ENVIRONMENTS]
    labels, conflicting_n = _unambiguous_timestamps(labels)
    if not labels:
        return _metric_status(NOT_TESTED, "NO_UNAMBIGUOUS_TIMED_ENVIRONMENT_LABELS",
                              support=0, conflicting_reference_timestamps_n=conflicting_n)

    if alignment == "exact_timestamp":
        samples_at = _by_timestamp(samples)
    else:
        samples_at = {idx: row for row in samples
                      if (idx := _number(row.get("sample_index"))) is not None}
    confusion = {truth_label: {pred: 0 for pred in (*ENVIRONMENTS, UNKNOWN)}
                 for truth_label in ENVIRONMENTS}
    observed = classified = correct = 0
    for at, target in labels:
        output = samples_at.get(at)
        if output is not None:
            observed += 1
        predicted = _name(output.get("environment")) if output else None
        if predicted not in ENVIRONMENTS:
            predicted = UNKNOWN
        else:
            classified += 1
        confusion[target][predicted] += 1
        correct += predicted == target

    per_class = {}
    for label in ENVIRONMENTS:
        tp = confusion[label][label]
        fp = sum(confusion[other][label] for other in ENVIRONMENTS if other != label)
        fn = sum(confusion[label][other] for other in (*ENVIRONMENTS, UNKNOWN) if other != label)
        support = tp + fn
        precision = tp / (tp + fp) if tp + fp else None
        recall = tp / support if support else None
        f1 = 2 * tp / (2 * tp + fp + fn) if 2 * tp + fp + fn else None
        per_class[label] = {"tp": tp, "fp": fp, "fn": fn, "support": support,
                            "precision": precision, "recall": recall, "f1": f1}
    defined = [c["f1"] for c in per_class.values() if c["f1"] is not None]
    total = len(labels)
    return _metric_status(
        EVALUATED if observed else UNAVAILABLE,
        None if observed else "NO_MATCHED_ENVIRONMENT_OUTPUT",
        support=total, observed_n=observed, classified_n=classified,
        unknown_n=total - classified, accuracy=correct / total,
        coverage=classified / total, observation_coverage=observed / total,
        confusion=confusion, per_class=per_class,
        macro_f1=statistics.mean(defined) if defined else None,
        alignment=alignment, conflicting_reference_timestamps_n=conflicting_n,
    )


def _percentile(values, percentile):
    values = sorted(values)
    if not values:
        return None
    position = (len(values) - 1) * percentile
    lo = math.floor(position)
    hi = math.ceil(position)
    return values[lo] + (values[hi] - values[lo]) * (position - lo)


def _switching_metric(truth, samples):
    transitions = []
    for row in _records(truth.get("transitions")):
        at = _number(row.get("timestamp_ms"))
        target = _normalized_source(row.get("to_source", row.get("active_source")))
        basis = _name(row.get("timestamp_basis", row.get("time_basis")))
        # A frame index or synthetic interval is not a physically observed time.
        if at is not None and target not in (None, "", UNKNOWN, "unknown") and basis not in (
                "sample_index", "frame_index", "synthetic", "estimated", "inferred"):
            transitions.append((at, target))
    transitions, conflicting_n = _unambiguous_timestamps(transitions)
    if not transitions:
        return _metric_status(NOT_TESTED, "NO_PHYSICALLY_TIMED_SOURCE_TRANSITIONS",
                              reference_n=0, conflicting_reference_timestamps_n=conflicting_n)

    timed_sources = []
    for row in samples:
        at = _number(row.get("timestamp_ms"))
        source = _normalized_source(row.get("active_source"))
        if at is not None and source not in (None, "", UNKNOWN, "unknown", "none"):
            timed_sources.append((at, source))
    timed_sources.sort(key=lambda pair: pair[0])
    transitions.sort(key=lambda pair: pair[0])

    latencies = []
    premature = missed = unobservable = 0
    for index, (at, target) in enumerate(transitions):
        cutoff = transitions[index + 1][0] if index + 1 < len(transitions) else math.inf
        before = [source for t, source in timed_sources if t < at]
        if not before:
            unobservable += 1
            missed += 1
            continue  # First appearance of a source is not an observed switch.
        if before and before[-1] == target:
            premature += 1
            continue  # Already in target before event: cannot assert positive latency.
        matched = next((t for t, source in timed_sources if at <= t < cutoff and source == target), None)
        if matched is None:
            missed += 1
        else:
            latencies.append((matched - at) / 1000.0)

    return _metric_status(
        EVALUATED if timed_sources else UNAVAILABLE,
        None if timed_sources else "NO_TIMED_SOURCE_OUTPUT",
        reference_n=len(transitions), matched_n=len(latencies),
        missed_n=missed, premature_n=premature, unobservable_n=unobservable,
        coverage=len(latencies) / len(transitions),
        latencies_s=latencies,
        mean_latency_s=statistics.mean(latencies) if latencies else None,
        median_latency_s=statistics.median(latencies) if latencies else None,
        p95_latency_s=_percentile(latencies, 0.95),
        alignment="observed_physical_timestamp_ms",
        conflicting_reference_timestamps_n=conflicting_n,
    )


def _environment_transition_metric(truth, samples):
    """Doorway transition delay with independently timed, directional labels.

    Direction must be explicitly labeled; the prior engine prediction is not
    permitted to manufacture the independent 'from' reference.
    """
    references = []
    for row in _records(truth.get("transitions")):
        at = _number(row.get("timestamp_ms"))
        basis = _name(row.get("timestamp_basis", row.get("time_basis")))
        if at is None or basis in ("sample_index", "frame_index", "synthetic", "estimated", "inferred"):
            continue
        source = _name(row.get("from_environment", row.get("from")))
        target = _name(row.get("to_environment", row.get("to")))
        explicit_direction = _name(row.get("transition"))
        if explicit_direction in ("indoor_to_outdoor", "outdoor_to_indoor"):
            source, target = explicit_direction.split("_to_")
        if source in ENVIRONMENTS and target in ENVIRONMENTS and source != target:
            references.append((at, (source, target)))
    references, conflicting_n = _unambiguous_timestamps(references)
    observations = sorted(
        [(at, env) for sample in samples
         if (at := _number(sample.get("timestamp_ms"))) is not None
         and (env := _name(sample.get("environment"))) in ENVIRONMENTS],
        key=lambda item: item[0],
    )
    outcomes = {"indoor_to_outdoor": [], "outdoor_to_indoor": []}
    for index, (at, (source, target)) in enumerate(references):
        direction = f"{source}_to_{target}"
        cutoff = references[index + 1][0] if index + 1 < len(references) else math.inf
        before = [label for t, label in observations if t < at]
        if not before:
            outcomes[direction].append(("unobservable", None))
        elif before[-1] == target:
            outcomes[direction].append(("premature", None))
        else:
            first = next((t for t, label in observations if at <= t < cutoff and label == target), None)
            outcomes[direction].append(("matched", (first - at) / 1000.0)
                                       if first is not None else ("missed", None))
    details = {}
    for direction, decisions in outcomes.items():
        latencies = [lat for state, lat in decisions if state == "matched"]
        status = (NOT_TESTED if not decisions else
                  UNAVAILABLE if not observations else EVALUATED)
        details[direction] = _metric_status(
            status, "NO_DIRECTION_REFERENCE" if not decisions else
            "NO_TIMED_ENVIRONMENT_OUTPUT" if not observations else None,
            reference_n=len(decisions), matched_n=len(latencies),
            premature_n=sum(state == "premature" for state, _ in decisions),
            missed_n=sum(state in ("missed", "unobservable") for state, _ in decisions),
            unobservable_n=sum(state == "unobservable" for state, _ in decisions),
            coverage=len(latencies) / len(decisions) if decisions else None,
            latencies_s=latencies,
            mean_latency_s=statistics.mean(latencies) if latencies else None,
        )
    status = (EVALUATED if any(v["status"] == EVALUATED for v in details.values()) else
              UNAVAILABLE if any(v["status"] == UNAVAILABLE for v in details.values()) else NOT_TESTED)
    return _metric_status(
        status, None if status == EVALUATED else "NO_TIMED_ENVIRONMENT_TRANSITIONS",
        reference_n=len(references),
        matched_n=sum(v["matched_n"] for v in details.values()),
        conflicting_reference_timestamps_n=conflicting_n,
        directions=details, alignment="observed_physical_timestamp_ms",
    )


def evaluate(session, output, module):
    """Evaluate one recording for outdoor, indoor, environment, or switching.

    Inputs are unmodified. Unknown module names are programmer errors; missing
    reference and output are explicit metric statuses, never silent zeroes.
    """
    if module not in MODULES:
        raise ValueError(f"Unknown system benchmark module {module!r}; expected {MODULES}")
    if not isinstance(session, dict):
        raise TypeError("session must be a dictionary")
    if output is not None and not isinstance(output, dict):
        raise TypeError("output must be a dictionary or None")

    truth = session.get("truth")
    truth = truth if isinstance(truth, dict) else {}
    samples = _output_samples(output)
    metrics = {}
    if module in ("outdoor", "indoor", "stationary"):
        if module == "indoor" and _name(session.get("activity")) == "cycling":
            metrics["distance"] = _metric_status(NOT_TESTED, "INDOOR_CYCLING_DISTANCE_UNSUPPORTED", n=0)
        else:
            metrics["distance"] = _reference_pairs(
                truth, samples, "distance_m", "distance_samples", "distance_m", "m", output)
        metrics["steps"] = _reference_pairs(
            truth, samples, "steps", "step_samples", "step_count", "steps", output)
        metrics["distance_mape_pct"] = _report_value(metrics["distance"], "mape_pct",
                                                     "ZERO_DISTANCE_REFERENCE")
        metrics["step_count_percentage_error"] = _report_value(
            metrics["steps"], "mape_pct", "ZERO_STEP_REFERENCE")
        if module in ("outdoor", "stationary"):
            if (truth.get("distance_m") == 0 and
                    metrics["distance"]["status"] == EVALUATED):
                metrics["stationary_false_distance_m"] = _report_value(
                    metrics["distance"], "mae_m")
            else:
                metrics["stationary_false_distance_m"] = _metric_status(
                    NOT_TESTED, "NO_VERIFIED_STATIONARY_ZERO_DISTANCE_REFERENCE",
                    value=None)
            runtime_coverage = output.get("coverage", {}) if output else {}
            accepted = runtime_coverage.get("gps_accepted")
            rejected = runtime_coverage.get("gps_rejected")
            if (type(accepted) is int and type(rejected) is int and
                    accepted >= 0 and rejected >= 0 and accepted + rejected > 0):
                metrics["gps_observation_admission"] = {
                    "status": EVALUATED,
                    "reason": None,
                    "accepted_n": accepted,
                    "rejected_n": rejected,
                    "total_n": accepted + rejected,
                    "admission_rate": accepted / (accepted + rejected),
                }
            else:
                metrics["gps_observation_admission"] = _metric_status(
                    UNAVAILABLE, "NO_GPS_ADMISSION_COUNTS")
    elif module == "steps":
        metrics["steps"] = _reference_pairs(
            truth, samples, "steps", "step_samples", "step_count", "steps", output)
        metrics["step_count_percentage_error"] = _report_value(metrics["steps"], "mape_pct")
    elif module == "coverage":
        runtime = output.get("coverage", {}) if output else {}
        metrics["observed_input_coverage"] = _metric_status(
            EVALUATED if samples else UNAVAILABLE,
            "OPERATIONAL_DIAGNOSTIC_NO_ACCURACY_REFERENCE", sample_n=len(samples),
            input_n=len(session.get("events", [])),
            gps_accepted=runtime.get("gps_accepted"), gps_rejected=runtime.get("gps_rejected"))
    elif module == "environment":
        metrics["environment"] = _environment_metric(truth, samples)
        metrics["macro_f1"] = _report_value(metrics["environment"], "macro_f1")
    else:
        metrics["switching"] = _switching_metric(truth, samples)
        metrics["environment_transitions"] = _environment_transition_metric(truth, samples)
        metrics["distance"] = _reference_pairs(
            truth, samples, "distance_m", "distance_samples", "distance_m", "m", output)
        metrics["mixed_route_distance_error_m"] = _report_value(metrics["distance"], "mae_m")
        for direction in ("indoor_to_outdoor", "outdoor_to_indoor"):
            metrics[f"{direction}_latency_s"] = _report_value(
                metrics["environment_transitions"]["directions"][direction], "mean_latency_s",
                "NO_MATCHED_PHYSICAL_TRANSITIONS")

    # Operational observations (e.g. GPS admission rate) are diagnostic only:
    # they must never promote a session with no independent target to EVALUATED.
    statuses = [metrics[key]["status"] for key in (
        ("steps",) if module == "steps" else
        ("observed_input_coverage",) if module == "coverage" else
        ("distance", "steps") if module in ("outdoor", "indoor", "stationary") else
        ("environment",) if module == "environment" else
        ("switching", "environment_transitions", "distance"))]
    status = (EVALUATED if EVALUATED in statuses else
              UNAVAILABLE if UNAVAILABLE in statuses else NOT_TESTED)
    keys = ("dataset_id", "session_id", "activity", "participant_id", "device_id",
            "recording_id", "group_id", "reference_tier", "evaluation_domain", "designation")
    result = {key: session.get(key) for key in keys}
    diagnostics = _source_audit(session, output)
    if isinstance(output, dict):
        runtime_coverage = output.get("coverage")
        if isinstance(runtime_coverage, dict):
            diagnostics["engine_coverage"] = {
                key: runtime_coverage[key]
                for key in ("gps_accepted", "gps_rejected", "sample_count",
                            "pause_events", "scope")
                if key in runtime_coverage
            }
    result.update(module=module, status=status, metrics=metrics,
                  diagnostics=diagnostics,
                  workout_duration_ms=output.get("duration_ms") if isinstance(output, dict) else None)
    if module == "environment" and "confusion" in metrics["environment"]:
        result["confusion_matrix"] = metrics["environment"]["confusion"]
    reference_metrics = [metric for name, metric in metrics.items() if name in (
        "distance", "steps", "environment", "switching", "environment_transitions")]
    eligible_n = sum(metric.get("reference_n", metric.get("support", 0))
                     for metric in reference_metrics if metric["status"] != NOT_TESTED)
    matched_n = sum(metric.get("matched_n", metric.get("classified_n", 0))
                    for metric in reference_metrics if metric["status"] != NOT_TESTED)
    result["coverage"] = {"eligible_reference_n": eligible_n, "matched_n": matched_n,
                          "fraction": matched_n / eligible_n if eligible_n else None}
    return result


def aggregate(rows):
    """Descriptive aggregation preserving recording/group counts and exclusions.

    Returns per-recording metrics and macro summaries, not spurious epoch-level
    confidence intervals or pooled estimates presented as independent trials.
    """
    if not isinstance(rows, (list, tuple)):
        raise TypeError("rows must be a list or tuple of evaluate() results")
    by_module = {}
    for module in MODULES:
        selected = [row for row in rows if row.get("module") == module]
        if not selected:
            continue
        scores = {}
        for metric_name in ("distance", "steps", "environment", "switching"):
            metric_rows = [row["metrics"][metric_name] for row in selected
                           if metric_name in row.get("metrics", {})]
            if not metric_rows:
                continue
            status_counts = Counter(metric["status"] for metric in metric_rows)
            active = [metric for metric in metric_rows if metric["status"] == EVALUATED]
            report = {"status_counts": dict(sorted(status_counts.items())),
                      "recording_n": len(metric_rows), "evaluated_recording_n": len(active)}
            eligible = [metric for metric in metric_rows if metric["status"] != NOT_TESTED]
            total_ref = sum(metric.get("reference_n", metric.get("support", 0)) for metric in eligible)
            matched_ref = sum(metric.get("matched_n", metric.get("classified_n", 0)) for metric in eligible)
            report.update(reference_n=total_ref, matched_n=matched_ref,
                          reference_coverage=matched_ref / total_ref if total_ref else None)
            if metric_name in ("distance", "steps"):
                suffix = "m" if metric_name == "distance" else "steps"
                for field in (f"mae_{suffix}", f"rmse_{suffix}", f"bias_{suffix}", "mape_pct"):
                    values = [v for metric in active if (v := _number(metric.get(field))) is not None]
                    report[f"mean_recording_{field}"] = statistics.mean(values) if values else None
                report["mape_recording_n"] = sum(metric.get("mape_n", 0) > 0 for metric in active)
            elif metric_name == "environment":
                matrix = {label: {pred: 0 for pred in (*ENVIRONMENTS, UNKNOWN)}
                          for label in ENVIRONMENTS}
                # An entirely missing runtime contributes an explicit uncertain
                # prediction for every labeled epoch, reducing accuracy/coverage.
                for metric in eligible:
                    if "confusion" not in metric:
                        continue
                    for label in ENVIRONMENTS:
                        for pred in (*ENVIRONMENTS, UNKNOWN):
                            matrix[label][pred] += metric["confusion"][label][pred]
                support = sum(sum(row.values()) for row in matrix.values())
                report.update(confusion=matrix, support=support,
                              accuracy=sum(matrix[label][label] for label in ENVIRONMENTS) / support
                              if support else None,
                              coverage=sum(matrix[t][p] for t in ENVIRONMENTS for p in ENVIRONMENTS) / support
                              if support else None)
            else:
                latencies = [lat for metric in active for lat in metric.get("latencies_s", [])]
                report.update(matched_n=len(latencies),
                              premature_n=sum(metric.get("premature_n", 0) for metric in eligible),
                              missed_n=sum(metric.get("missed_n", 0) for metric in eligible),
                              unobservable_n=sum(metric.get("unobservable_n", 0) for metric in eligible),
                              mean_latency_s=statistics.mean(latencies) if latencies else None,
                              p95_latency_s=_percentile(latencies, 0.95))
            scores[metric_name] = report
        group_ids = {row.get("group_id") or row.get("recording_id") or row.get("session_id")
                     for row in selected}
        by_module[module] = {"recording_n": len(selected), "group_n": len(group_ids),
                             "status_counts": dict(sorted(Counter(row["status"] for row in selected).items())),
                             "metrics": scores}
    return {"modules": by_module, "per_recording": list(rows),
            "inference": "DESCRIPTIVE_ONLY; grouped uncertainty not estimated"}
