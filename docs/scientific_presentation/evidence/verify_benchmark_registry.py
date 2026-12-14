"""Verify the publication registry against retained Git evidence. Runs no benchmark."""

from functools import cache
import hashlib
import json
import math
from pathlib import Path
import re
from statistics import mean
import subprocess


ROOT = Path(__file__).resolve().parents[3]
REGISTRY = Path(__file__).with_name("benchmark-registry.json")
GOVERNANCE = "ca18f524b72b4911fe390758a5cc2c425835e168"
INDEPENDENT = "5cfbbacbc699a59643e5cb94f261e9e337f2b613"
CONTRAST = "76c3c2ff22f06498e0ab6ab12fb94dfaad216d4e"
P6 = "19c22acd91bb040876456fe7082ca4e5a695911f"
P8 = "c62fc93c7135407cc69169b752083d6f1999775b"
GITHUB = "https://github.com/DB-Ducbao113/Aetron/blob/"


@cache
def blob(commit, path):
    return subprocess.check_output(["git", "show", f"{commit}:{path}"], cwd=ROOT)


def evidence(stem, commit=GOVERNANCE):
    return json.loads(blob(commit, f"docs/research/{stem}_20261201.json"))


data = json.loads(REGISTRY.read_bytes())
rows = {row["id"]: row for row in data["entries"]}
charts = {chart["id"]: chart for chart in data["charts"]}
assert len(rows) == len(data["entries"])
assert len(charts) == len(data["charts"])
assert data["accepted_governance_commit"] == GOVERNANCE
assert not data["protected_membership"]

checked_values = set()


def check(key, observed, sample_count=None):
    row = rows[key]
    if isinstance(observed, (int, float)):
        assert math.isclose(row["value"], observed, rel_tol=1e-12, abs_tol=1e-12), (key, observed)
    else:
        assert row["value"] == observed, (key, observed)
    if sample_count is not None:
        assert row["sample_count"] == sample_count, (key, sample_count)
    checked_values.add(key)


def pooled_rmse(scores):
    return math.sqrt(sum(v["n"] * v["rmse_m"] ** 2 for v in scores) / sum(v["n"] for v in scores))


def macro_count_accuracy(trials, truth, estimate):
    return 100 * mean(1 - abs(r[estimate] - r[truth]) / r[truth] for r in trials)


def mean_count_error(trials, truth, estimate):
    return mean(abs(r[estimate] - r[truth]) for r in trials)


required = set("id work_package method evidence_tier source_citation source_doi source_locator dataset "
               "sample_count metric unit value comparison_direction protocol_identity comparison_eligible "
               "runtime_status decision evidence_commit evidence_url limitations".split())
for row in rows.values():
    assert required <= row.keys(), row["id"]
    assert row["evidence_url"].startswith(GITHUB + row["evidence_commit"] + "/")
    path, _, anchor = row["evidence_url"][len(GITHUB + row["evidence_commit"] + "/"):].partition("#")
    body = blob(row["evidence_commit"], path)
    match = re.fullmatch(r"L(\d+)(?:-L(\d+))?", anchor)
    if match:
        first = int(match[1])
        last = int(match[2] or first)
        assert 1 <= first <= last <= len(body.splitlines()), row["evidence_url"]
    if row["comparison_eligible"]:
        assert isinstance(row["value"], (int, float)) and row["sample_count"] > 0, row["id"]
    if "denominator" in row:
        assert 0 <= row["value"] <= row["denominator"], row["id"]

bib = blob(data["provisional_thesis_commit"], "docs/thesis_overleaf/references.bib").decode()
for row in rows.values():
    if row["source_doi"]:
        pattern = rf"(?ms)^@\w+\{{{re.escape(row['source_citation'])},(.*?)(?=^@|\Z)"
        match = re.search(pattern, bib)
        assert match and row["source_doi"].lower() in match[1].lower(), row["id"]

for chart in charts.values():
    assert all(chart[key] for key in ("title", "metric", "unit", "dataset", "support", "limitation", "summary"))
    for group in chart["groups"]:
        assert group["entries"] and all(id in rows for id in group["entries"])
for id in ("wp08-freehand-published", "wp12-spang-gps-published", "wp12-spang-gps-replay",
           "wp12-legacy-resume", "wp12-imm-resume", "wp13-advio-full-runtime"):
    assert not rows[id]["comparison_eligible"], id

independent = evidence("p7_independent_hypothesis_arithmetic", INDEPENDENT)
for filename, value in independent["files_sha256"].items():
    path = f"docs/research/{filename}"
    assert hashlib.sha256(blob(data["frozen_runtime_commit"], path)).hexdigest() == value, path

position = evidence("wp04_results")["groups"]
distance = evidence("wp05_results")["cohorts"]
for cohort in ("walk", "cycle", "pedroam"):
    pos = position[cohort]["routes"]
    dist = distance[cohort]["sessions"]
    assert {r["session"] for r in pos} == {r["session"] for r in dist}
    for method in ("raw", "aekf", "fixed_alpha"):
        scores = [r["position_errors"][method] for r in pos]
        check(f"wp04-{cohort}-{method.replace('_', '-')}-rmse", pooled_rmse(scores), sum(v["n"] for v in scores))
    for method in ("raw", "live", "fixed_alpha"):
        check(f"wp05-{cohort}-{method.replace('_', '-')}-mae",
              mean(abs(r["distance_m"][method] - r["reference_distance_m"]) for r in dist), len(dist))
    improve = sum(abs(r["distance_m"]["live"] - r["reference_distance_m"])
                  < abs(r["distance_m"]["raw"] - r["reference_distance_m"]) for r in dist)
    check(f"wp05-{cohort}-route-improvements", improve, len(dist))

p01 = evidence("wp02_factor_targeted_results")["result"]
for id, method in (("off", "legacy_ekf"), ("on", "p01_ekf")):
    result = p01["models"][method]
    check("wp02-p01-" + id, result["rmse_m"], result["n"])
assert rows["wp02-p01-on"]["value"] == rows["wp02-p01-off"]["value"]
coverage = evidence("wp06_results")["routes"]
for mode in ("walking", "cycling"):
    eligible = [r["score"] for key, r in coverage.items() if key.startswith(mode + "-") and r.get("score")]
    for method, id in (("linearChord", "linear"), ("fritschCarlsonS2", "s2")):
        scores = [r[method] for r in eligible]
        check(f"wp06-{mode}-{id}", pooled_rmse(scores), sum(v["n"] for v in scores))

oak = evidence("wp07_results")["results"]
for dataset in ("total", "oxford", "cambridge", "pedeval", "shake"):
    group = [r for r in oak if dataset in ("total", r["dataset"])]
    check("wp07-parity-" + dataset, sum(r["author"] == r["aetron"] for r in group), len(group))
errors = [r["author"] - r["aetron"] for r in oak if r["author"] != r["aetron"]]
check("wp07-parity-undercounts", errors.count(1), len(oak))
check("wp07-parity-max-discrepancy", max(map(abs, errors)), len(oak))
for method in ("aetron", "adapter"):
    check("wp07-shake-" + method, sum(r[method] > 0 for r in oak if r["dataset"] == "shake"), 290)

xu = evidence("wp08_results")["rows"]
contrast = evidence("wp08_wp09_noise_contrast_results", CONTRAST)
wp14 = evidence("wp14_closure_evidence")
fixed = wp14["xu_streaming"]
free = [r for r in xu if r["condition"] == "unconstrained"]
free_contrast = [r for r in contrast["author_records"] if r["condition"] == "unconstrained"]
free_fixed = fixed["per_trial_author"]["unconstrained"]
check("wp08-freehand-published", mean(r["table5_published_xu_accuracy_pct"] for r in free), 25)
for row in free:
    row["offline"] = row["inferred"]["offline_reference"]
check("wp08-freehand-offline", macro_count_accuracy(free, "table5_truth_steps", "offline"), 25)
check("wp08-workbook-offline", macro_count_accuracy(free, "workbook_truth_steps", "offline"), 25)
for label, ck, fk in (("freehand", "table5_truth", "table5_reference_steps"),
                      ("workbook", "workbook_truth", "reference_steps")):
    check("wp08-" + label + "-stock", macro_count_accuracy(free_contrast, ck, "stock_steps"), 25)
    check("wp08-" + label + "-contrast", macro_count_accuracy(free_contrast, ck, "contrast_steps"), 25)
    check("wp08-" + label + "-fixed", macro_count_accuracy(free_fixed, fk, "streaming_fixed_table_steps"), 25)

for id, case_range in (("run", range(11, 16)), ("stroll", range(1, 6))):
    cp = [r for r in contrast["author_records"] if r["condition"] == "constrained" and r["case"] in case_range]
    fp = [r for r in fixed["per_trial_author"]["constrained"] if r["id"] in case_range]
    assert len(cp) == len(fp) == 5
    check(f"wp09-{id}-mae-stock", mean_count_error(cp, "table5_truth", "stock_steps"), 5)
    check(f"wp09-{id}-mae-contrast", mean_count_error(cp, "table5_truth", "contrast_steps"), 5)
    check(f"wp09-{id}-mae-fixed", mean_count_error(fp, "table5_reference_steps", "streaming_fixed_table_steps"), 5)

totals = dict(stock=0, contrast=0, fixed=0)
for posture in ("sitting", "standing"):
    cr = [r for r in contrast["shake_records"] if r["posture"] == posture]
    fr = [r for r in fixed["per_trial_shake"] if r["posture"] == posture]
    join = lambda r: (r["participant"], r["trial"], r["duration_ms"], r["eligible"], r["stock_steps"])
    assert sorted(map(join, cr)) == sorted(map(join, fr))
    for arm, cohort in (("stock", cr), ("contrast", cr), ("fixed", fr)):
        counts = [r[f"{arm}_steps"] for r in cohort]
        check(f"wp09-{posture}-rate-{arm}", 60000 * sum(counts) / sum(r["duration_ms"] for r in cohort), 290)
        positive = sum(x > 0 for x in counts)
        check(f"wp09-{posture}-positive-{arm}", positive, 290)
        totals[arm] += positive
    for participant in {r["participant"] for r in cr}:
        group = [r for r in cr if r["participant"] == participant]
        assert sum(r["contrast_steps"] for r in group) <= sum(r["stock_steps"] for r in group)
for arm, n in totals.items():
    check("wp09-nuisance-positive-" + arm, n, 580)
check("wp09-contrast-worsening-trials", sum(r["contrast_steps"] > r["stock_steps"] for r in contrast["shake_records"]), 580)

cadence = evidence("wp10_results")["uliss"]["sessions"]
stride_n = sum(row["stride_labels"] for row in cadence)
for id, field in (("window", "cadence_app_mae_spm"), ("spectral", "cadence_spectral_mae_spm")):
    check("wp10-uliss-" + id, sum(r[field] * r["stride_labels"] for r in cadence) / stride_n, stride_n)

length = evidence("wp11_results")
for mode in ("walking", "running"):
    sessions = length["fits"][mode]["sessions"]
    for id, key in (("height", "old_step_m"), ("adaptive", "predicted_step_m")):
        check(f"wp11-{mode}-{id}", mean(abs(r["signed_error_cm"][key]) for r in sessions), len(sessions))
for id, key in (("height", "step_fallback_mae_cm"), ("adaptive", "step_app_mae_cm")):
    check("wp11-uliss-" + id, sum(r[key] * r["stride_labels"] for r in cadence) / stride_n, stride_n)

spang = evidence("wp12_results")["author"]["gps"]["after_merge_all_samples"]
check("wp12-spang-gps-replay", 100 * 2 * spang["tp"] / (2 * spang["tp"] + spang["fp"] + spang["fn"]),
      sum(spang[k] for k in ("tp", "fp", "fn", "tn")))

stop = evidence("wp12_staga_fixed_results")["results"]["scores"]
for id, method in (("legacy", "legacy_speed_gate_0_5ms"), ("imm", "imm_1988_causal_historical")):
    r = stop[method]
    n = sum(r[k] for k in ("tp", "fp", "fn", "tn"))
    check(f"wp12-{id}-f1", 100 * 2 * r["tp"] / (2 * r["tp"] + r["fp"] + r["fn"]), n)
    check(f"wp12-{id}-false-epochs", r["fp"], n)
    check(f"wp12-{id}-false-onsets", r["false_stop_events"], n)
    timing = r["transition_timing"]["resume"]
    check(f"wp12-{id}-resume", timing["median_delay_seconds"], timing["matched_transitions"])
    check(f"wp12-{id}-resume-n", timing["matched_transitions"], timing["reference_transitions"])

day = evidence("wp13_g04_results")["cohort_outputs"]["day"]
for cohort, platform, slug in (
    ("ciod", "ios", "ciod"), ("har_pmd", "ios", "har-pmd"),
    ("advio", "ios_without_gps_barometer", "advio-masked"), ("advio", "ios", "advio-full"),
):
    for arm in ("runtime",) if slug == "advio-full" else ("runtime", "candidate"):
        p = day[cohort]["report"]["platforms"][platform][arm]
        indoor, outdoor = p["confusion"]["indoor"], p["confusion"]["outdoor"]
        n = sum(indoor + outdoor)
        f1_in = 2 * indoor[0] / (sum(indoor) + indoor[0] + outdoor[0])
        f1_out = 2 * outdoor[1] / (sum(outdoor) + outdoor[1] + indoor[1])
        check(f"wp13-{slug}-{arm}", 100 * mean((f1_in, f1_out)), n)

gaps = wp14["uliss_fixed"]["per_gap"]
assert len(gaps) == 28 and len({r["participant_group"] for r in gaps}) == 2
matched = [g for g in gaps if g["common_position_epochs"] == 10]
assert len(matched) == 27
for id, method in (("velocity", "constant_velocity"), ("inherited", "aetron_pdr_imu"), ("gyro", "pdr_gyro_heading")):
    n = sum(r["arms"][method]["common_position_n"] for r in matched)
    sse = sum(r["arms"][method]["common_sse_m2"] for r in matched)
    check(f"wp14-{id}-rmse", math.sqrt(sse / n), n)
    check(f"wp14-{id}-gap-mae", mean(abs(r["arms"][method]["signed_distance_error_m"]) for r in matched), len(matched))
    check(f"wp14-{id}-coverage", sum(r["arms"][method]["position_n"] for r in gaps), sum(r["reference_epochs"] for r in gaps))

canonical = evidence("p6_final_independent_canonical", P6)
cv = canonical["strict_replay"]["canonical_distance_exact"]
for arm in ("historical", "corrected"):
    check("wp16-canonical-" + arm, cv[arm], cv["total"])
check("wp16-custody-saved-routes", sum(v["exact_distance"] for v in canonical["saved_worker_custody"].values()), 28)
check("wp16-custody-client-archive", canonical["strict_replay"]["client_case_distance_step_and_both_raw_payloads_exact"], 23)
active = canonical["fresh_test_runs"]["pb_active_worker"]
check("wp16-active-provenance", active["passed"], active["passed"] + active["failed"])
retained = canonical["retained_full_regression"]["retained_results"]
for arm, field in (("pass", "passed"), ("skip", "skipped"), ("fail", "failed")):
    check("p7-" + arm, retained["full-flutter"][field])
check("p7-deno", retained["deno-full"]["passed"], 147)

sim = evidence("p8_simulator_functional", P8)
p = sim["local_isar_aggregate"]["route_match_metrics_json"]["coverage"]
assert p["elapsed_active_ms"] == p["supported_moving_ms"] + p["confirmed_stationary_ms"] + p["unknown_active_ms"]
for id, key in (("elapsed", "elapsed_active_ms"), ("moving", "supported_moving_ms"),
                ("stationary", "confirmed_stationary_ms"), ("unknown", "unknown_active_ms"),
                ("paused", "manual_paused_ms")):
    check("p8-sim-" + id, p[key], 1)
for id, status in sim["observations"]["physical_scenarios"].items():
    assert status == "NOT TESTED"
    check("p8-physical-" + id.lower(), None)
    assert rows["p8-physical-" + id.lower()]["decision"] == status
assert len(sim["observations"]["physical_scenarios"]) == 14

print(f"Verified {len(rows)} unique entries, {len(charts)} chart definitions, "
      f"{len(checked_values)} independent row oracles, and ten frozen input digests.")
