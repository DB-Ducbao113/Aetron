"""Execute preregistered UR-D-C1 in isolated worker copies, never the product tree."""

import argparse
import ast
from collections import Counter
import hashlib
import inspect
import json
from pathlib import Path
import subprocess

from final_replay import project_identical_gps_rows
from group_d_archive_audit import rows, sha256

REPO = Path(__file__).resolve().parents[3]
PROTOCOL = "docs/research/group_d_refinement_protocol_20261205.json"
PROTOCOL_PIN = "5cc5c25"
WORKER = "backend/supabase/functions/deterministic-finalize-worker/index.ts"
MARKER = 'case "cycling":\n      return {\n        minPaceSecPerKm: 180,'

RUNNER = r'''
import { computeCanonicalMetrics as baseline } from "./baseline.ts";
import { computeCanonicalMetrics as reciprocal } from "./reciprocal.ts";
import { computeCanonicalMetrics as disabled } from "./disabled.ts";
const methods = {baseline, reciprocal, disabled};
function scalars(m: ReturnType<typeof baseline>) {
  return {distance_m:m.distanceKm*1000,duration_s:m.durationSec,
    moving_s:m.movingTimeSec,steps:m.steps,calories_kcal:m.caloriesKcal};
}
const data=JSON.parse(Deno.readTextFileSync(Deno.args[0]));
const output=data.map((row:any)=>{
  const modern=Object.fromEntries(Object.entries(methods).map(([name,f])=>[name,scalars(f(row.input))]));
  let raw:any=null;
  if(row.cycling){
    const input=structuredClone(row.input);
    delete input.workout.client_research_result_json;
    delete input.workout.filtered_route_json;
    input.workout.distance_km=null;input.workout.moving_time_sec=null;
    input.workout.avg_speed_kmh=null;input.workout.calories_kcal=null;
    raw=Object.fromEntries(Object.entries(methods).map(([name,f])=>{
      const m=f(input);return [name,{...scalars(m),
        reasons:m.segmentAudits.map(a=>a.reason),
        accepted_points:m.routeMatchMetricsJson.accepted_point_count,
        gaps:m.routeMatchMetricsJson.gps_gap_count}];
    }));
  }
  return {id:row.id,modern,raw};
});
function synthetic(activity:string,speed:number,dt=1,positions?:number[][]){
  const start=Date.parse("2026-12-05T00:00:00Z");
  const samples=positions??Array.from({length:61},(_,i)=>[i*dt,i*dt*speed]);
  const points=samples.map(([time,metres])=>({
    timestamp:new Date(start+time*1000).toISOString(),
    latitude:positions?metres/111320:metres/6371000*180/Math.PI,longitude:0,
    altitude:null,speed:positions?null:speed,accuracy:8,heading:null,device_source:"synthetic_refinement"}));
  const input={workout:{id:"synthetic",user_id:"synthetic",activity_type:activity,mode:"outdoor",
    started_at:points[0].timestamp,ended_at:points.at(-1)!.timestamp,
    duration_sec:positions?300:60*dt,moving_time_sec:null,distance_km:null,avg_speed_kmh:null,
    calories_kcal:null,steps:null},rawGpsPoints:points,rawStepIntervals:[],userProfile:null};
  return {activity,speed_mps:speed,interval_s:dt,
    results:Object.fromEntries(Object.entries(methods).map(([name,f])=>{
      const m=f(input);return [name,{...scalars(m),reasons:[...new Set(m.segmentAudits.map(a=>a.reason))]}];
    }))};
}
const witnesses=[synthetic("cycling",0),synthetic("cycling",30/3.6),
  synthetic("cycling",80/3.6),synthetic("cycling",2/3.6),
  synthetic("walking",1.2),synthetic("running",3),synthetic("cycling",4,6)];
// Post-hoc dependency validation: preserve the old fixture, not a new search arm.
const spikeGap=synthetic("cycling",0,1,[[0,0],[1,4],[2,80],[7,8]]);
console.log(JSON.stringify({output,witnesses,spikeGap}));
'''


def execute(archive, output):
    protocol_bytes = subprocess.check_output(["git", "show", f"{PROTOCOL_PIN}:{PROTOCOL}"], cwd=REPO)
    if (REPO / PROTOCOL).read_bytes() != protocol_bytes:
        raise ValueError("Protocol differs from published preregistration")
    protocol = json.loads(protocol_bytes)
    archive_checks = {}
    for name, expected in protocol["archive_hashes"].items():
        archive_checks[name] = sha256(archive / name) == expected
        if not archive_checks[name]:
            raise ValueError(f"Archive changed: {name}")
    source = subprocess.check_output(
        ["git", "show", f"{protocol['baseline_runtime']}:{WORKER}"], cwd=REPO, text=True)
    if hashlib.sha256(source.encode()).hexdigest() != protocol["source_sha256"] or source.count(MARKER) != 1:
        raise ValueError("Baseline worker differs or edit is ambiguous")
    output.mkdir(parents=True, exist_ok=True)
    functions = output / "functions"
    functions.mkdir(exist_ok=True)
    shared = functions / "_shared"
    if shared.is_symlink():
        shared.unlink()  # Replace only this runner's earlier mutable scratch link.
    shared.mkdir(exist_ok=True)
    shared_hashes = {}
    prefix = "backend/supabase/functions/_shared/"
    for path in subprocess.check_output(["git", "ls-tree", "-r", "--name-only",
            protocol["baseline_runtime"], "--", prefix], cwd=REPO, text=True).splitlines():
        code = subprocess.check_output(["git", "show", f"{protocol['baseline_runtime']}:{path}"], cwd=REPO)
        target = shared / path.removeprefix(prefix)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(code)
        shared_hashes[path] = hashlib.sha256(code).hexdigest()
    bridge_source = subprocess.check_output(["git", "show", f"{protocol['baseline_runtime']}:tooling/verification/integrated_benchmark/final_replay.py"], cwd=REPO, text=True)
    node = next(n for n in ast.parse(bridge_source).body if isinstance(n, ast.FunctionDef) and n.name == "project_identical_gps_rows")
    pinned_bridge = "\n".join(bridge_source.splitlines()[node.lineno - 1:node.end_lineno])
    if inspect.getsource(project_identical_gps_rows).strip() != pinned_bridge.strip():
        raise ValueError("PostgreSQL-key bridge differs from pinned baseline")
    work = functions / "worker"
    work.mkdir(exist_ok=True)
    variants = {"baseline": source, "reciprocal": source.replace(MARKER, MARKER.replace("180", "50")),
                "disabled": source.replace(MARKER, MARKER.replace("180", "0"))}
    for name, code in variants.items():
        (work / (name + ".ts")).write_text(code)
    (work / "run.ts").write_text(RUNNER)
    inputs = []
    for row in rows(archive / "post-client.jsonl"):
        claim = row["worker_input"]
        claim["rawGpsPoints"] = project_identical_gps_rows(claim["rawGpsPoints"])
        inputs.append({"id": row["id"], "input": claim, "cycling": row["id"].startswith("cycling/")})
    input_path = output / "inputs.json"
    input_path.write_text(json.dumps(inputs, allow_nan=False))
    result_path = output / "results.json"
    with result_path.open("w") as stream:
        subprocess.run(["deno", "run", "--cached-only", "--allow-read", "--allow-env",
                        str(work / "run.ts"), str(input_path)], stdout=stream, check=True)
    results = json.loads(result_path.read_text())
    old = {row["id"]: row["worker"] for row in rows(archive / "post-results.jsonl")}
    reference = json.loads((archive / "reference.json").read_text())
    checks = {"archive_guards": all(archive_checks.values()), "complete_roster":
              len(results["output"]) == len(old) == 1752 and {r["id"] for r in results["output"]} == old.keys()}
    counts = Counter()
    component = []
    for row in results["output"]:
        for name, measured in row["modern"].items():
            if all(abs(measured[k] - old[row["id"]][k]) <= (0.001 if k == "distance_m" else 0)
                   for k in measured):
                counts[name + "_archived_scalar_agreement"] += 1
            if measured == row["modern"]["baseline"]:
                counts[name + "_baseline_scalar_agreement"] += 1
        if row["raw"] is not None:
            split = next(k for k, ids in protocol["membership"].items() if row["id"] in ids)
            ref = reference[row["id"]]
            component.append({"id": row["id"], "group": ref["group"], "split": split,
                              "reference_m": ref["distance_m"], "raw": row["raw"]})
    checks["modern_scalar_parity"] = all(counts[f"{name}_{kind}_scalar_agreement"] == 1752
        for name in variants for kind in ("archived", "baseline"))
    checks["component_roster"] = len(component) == 28
    checks["sensitivity_equivalence"] = all(row["raw"]["reciprocal"] == row["raw"]["disabled"] for row in component)
    summaries = {}
    for split in protocol["membership"]:
        chosen = [r for r in component if r["split"] == split]
        summaries[split] = {}
        for name in variants:
            errors = [r["raw"][name]["distance_m"] - r["reference_m"] for r in chosen]
            summaries[split][name] = {"n": len(errors), "groups": sorted({r["group"] for r in chosen}),
                "mae_m": sum(map(abs, errors)) / len(errors), "bias_m": sum(errors) / len(errors),
                "max_absolute_error_m": max(map(abs, errors)),
                "changed_cases": sum(r["raw"][name] != r["raw"]["baseline"] for r in chosen)}
    controls = results["witnesses"]
    checks["30kmh_control_corrected"] = controls[1]["results"]["baseline"]["distance_m"] == 0 and all(
        controls[1]["results"][v]["distance_m"] > 0 for v in ("reciprocal", "disabled"))
    checks["unaffected_controls"] = all(len({json.dumps(v, sort_keys=True) for v in controls[i]["results"].values()}) == 1
                                       for i in (0, 2, 3, 4, 5, 6))
    if not all(checks.values()):
        raise ValueError(checks)
    eligible = all(summaries[s]["reciprocal"][metric] <= summaries[s]["baseline"][metric] + 1e-9
                   for s in summaries for metric in ("mae_m", "max_absolute_error_m")) and any(
                       r["raw"]["reciprocal"] != r["raw"]["baseline"] for r in component)
    dependency = results["spikeGap"]
    dependency_pass = dependency["results"]["reciprocal"]["distance_m"] == dependency["results"]["baseline"]["distance_m"]
    receipt = {"protocol": "UR-D-C1", "preregistration_commit": subprocess.check_output(
        ["git", "rev-parse", PROTOCOL_PIN], cwd=REPO, text=True).strip(),
        "protocol_sha256": hashlib.sha256(protocol_bytes).hexdigest(),
        "runner_sha256": sha256(Path(__file__)), "variant_sha256": {n: hashlib.sha256(c.encode()).hexdigest() for n, c in variants.items()},
        "shared_closure_sha256": shared_hashes,
        "transport_helper_sha256": hashlib.sha256(pinned_bridge.encode()).hexdigest(),
        "checks": checks, "counts": counts, "summaries": summaries, "component": component,
        "synthetic_controls": controls, "passes_preregistered_numerical_gate": eligible,
        "posthoc_dependency_fixture": dependency,
        "integration_dependency_checks": {"spike_gap_distance_preserved": dependency_pass},
        "decision": "ELIGIBLE_FOR_INTEGRATION_REVIEW" if eligible and dependency_pass else "RETAIN_BASELINE",
        "scope": "Controlled worker-only development experiment; no new full Record/Isar benchmark or original-method reproduction",
        "limitations": ["Previously exposed data; only4 ride groups, no independent generalization claim.",
                        "No labeled legitimate/error workouts; FAR/FRR unavailable.",
                        "Point-speed publication and aggregate pace adaptation have different support."],
        "protected_payloads_opened": 0, "benchmark_1b": "SEALED", "benchmark_2": "NOT TESTED"}
    (output / "receipt.json").write_text(json.dumps(receipt, indent=2, allow_nan=False) + "\n")
    print(json.dumps({"checks": checks, "summaries": summaries, "decision": receipt["decision"]}, indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    execute(args.archive, args.output)
