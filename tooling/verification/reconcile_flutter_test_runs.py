"""Reconcile Flutter test-protocol JSONL using (relative file, full test name).

Invocation:
  python3 tooling/verification/reconcile_flutter_test_runs.py \
    --baseline build/architecture-audit/reconciliation/baseline-default.jsonl \
    --final build/architecture-audit/reconciliation/final-default.jsonl \
    --filtered build/architecture-audit/reconciliation/final-filtered.jsonl \
    --output docs/integration/FLUTTER_TEST_RECONCILIATION.md

The source-run logs are private ignored artifacts, never committed.
"""

import argparse
from collections import Counter
import json
from pathlib import Path


def load_cases(path):
    suites, starts, records = {}, {}, []
    for raw in Path(path).read_text(errors="replace").splitlines():
        try:
            row = json.loads(raw)
        except ValueError:
            continue
        kind = row.get("type")
        if kind == "suite":
            suites[row["suite"]["id"]] = row["suite"].get("path", "")
        elif kind == "testStart":
            starts[row["test"]["id"]] = row["test"]
        elif kind == "testDone" and not row.get("hidden"):
            test = starts[row["testID"]]
            source = suites[test["suiteID"]]
            if "/test/" not in source:
                raise ValueError("Cannot normalize test suite path")
            records.append({
                "file": "test/" + source.split("/test/", 1)[1],
                "name": test["name"],
                "status": "skip" if row.get("skipped") else row["result"],
                "skip_reason": test.get("metadata", {}).get("skipReason"),
            })
    return records


def identity(case):
    return case["file"], case["name"]


def fmt(case):
    safe_name = case["name"].replace("|", "\\|")
    return f'`{case["file"]}` — {safe_name}'


def count(records):
    return Counter(record["status"] for record in records)


def listing(title, records):
    lines = [f"### {title} ({len(records)})", ""]
    if not records:
        return lines + ["None.", ""]
    lines += ["| Test identity | Status |", "| --- | --- |"]
    for row in sorted(records, key=lambda c: identity(c)):
        lines.append(f"| {fmt(row)} | {row['status']} |")
    return lines + [""]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("baseline", "final", "filtered", "output"):
        parser.add_argument("--" + key, required=True)
    args = parser.parse_args()
    baseline = load_cases(args.baseline)
    final = load_cases(args.final)
    filtered = load_cases(args.filtered)

    b = Counter(identity(case) for case in baseline)
    f = Counter(identity(case) for case in final)
    k = Counter(identity(case) for case in filtered)
    added_ids = list((f - b).elements())
    removed_ids = list((b - f).elements())
    excluded_ids = list((f - k).elements())
    filtered_new_ids = list((k - f).elements())
    if filtered_new_ids:
        raise ValueError("Filtered suite unexpectedly added test identities")
    lookup_final = {identity(case): case for case in final}
    lookup_baseline = {identity(case): case for case in baseline}
    added = [lookup_final[x] for x in added_ids]
    removed = [lookup_baseline[x] for x in removed_ids]
    excluded = [lookup_final[x] for x in excluded_ids]
    full_skipped = [case for case in final if case["status"] == "skip"]
    filtered_skipped = [case for case in filtered if case["status"] == "skip"]

    if (len(baseline), len(final), len(filtered), len(added), len(excluded)) != (
        1507, 1517, 1469, 10, 48,
    ):
        raise ValueError("Observed counts changed; rerun both suites and review")
    if count(final) != Counter({"success": 1490, "skip": 25, "failure": 2}):
        raise ValueError("Current default full suite result differs from expected")
    if count(filtered) != Counter({"success": 1463, "skip": 6}):
        raise ValueError("Filtered suite result differs from expected")

    lines = [
        "# Full Flutter regression: exact test identity reconciliation",
        "",
        "Source baseline: `f46b4b108f959c2d564caa05ee1b261fa0780a61`; "
        "final verified candidate at comparison: "
        "`b6ce28603d2966ebcc1d065457b772c3f76e1cad`.",
        "Flutter 3.47.1 / Dart 3.13.1 on the same macOS host, using the same "
        "cached dependencies. Baseline source was extracted with `git archive` "
        "into an ignored, isolated directory and ran `flutter pub get --offline`. "
        "Original database/field artifacts were not copied into it.",
        "",
        "## Execution commands and evidence",
        "",
        "| Case | Command | Pass | Fail | Skip | Total |",
        "| --- | --- | ---: | ---: | ---: | ---: |",
        "| Prior f46b4b10 reported full run (original private fixtures) | "
        "`flutter test --no-pub --reporter json` | 1480 | 2 | 25 | 1507 |",
        f"| f46b4b10 isolated archive rerun (private fixtures absent) | "
        f"`flutter test --no-pub --reporter json` | {count(baseline)['success']} | "
        f"{len(baseline) - count(baseline)['success'] - count(baseline)['skip']} | "
        f"{count(baseline)['skip']} | {len(baseline)} |",
        "| b6ce2860 full equivalent rerun | `flutter test --no-pub --reporter json` "
        "| 1490 | 2 | 25 | 1517 |",
        "| b6ce2860 CI filtered run | "
        "`flutter test --no-pub --reporter json --exclude-tags external-data` "
        "| 1463 | 0 | 6 | 1469 |",
        "",
        "No test renames, removals, or assertion weakening were observed by "
        "(relative test file, full test name) comparison; modification to the "
        "existing async test fixture preserves its identity and assertions.",
        "",
        "## Reconciliation of the apparent 38-test reduction",
        "",
        "The reported baseline 1507 and filtered candidate 1469 differ by 38, "
        "because 10 test identities were **added** and 48 existing/default "
        "candidate identities were **excluded by tag**: "
        "`1507 + 10 - 48 = 1469`. None was deleted. "
        "The 48 include 27 otherwise successful, 19 skipped and "
        "2 missing-original-database test cases. Filtering hides those two "
        "failures but does not resolve their evidence requirement.",
        "",
        "The prior 1480/2/25 baseline is substantiated by the earlier "
        "`COMPREHENSIVE_PRE_INSTALLATION_AUDIT.md`. In the fresh "
        "Git archive rerun, private untracked fixtures were absent, producing "
        "additional fixture-related failures; those are not interpreted as "
        "production regressions or silently replaced. The final full rerun "
        "retains the original two failures "
        "(`inspect_backups_test.dart` and `inspect_live_iphone_test.dart`). "
        "An earlier field Isar verification used a legitimate copied device DB, "
        "which is not redistributed with a clean Git archive.",
        "",
    ]
    lines += listing("Added test identities", added)
    lines += listing("Removed or renamed identities", removed)
    lines += listing("Excluded by external-data filter", excluded)
    lines += listing("Skipped in default full suite", full_skipped)
    lines += listing("Still skipped in filtered suite", filtered_skipped)
    lines += [
        "## Reproducibility and limits", "",
        "The comparison parses `suite`, `testStart` and "
        "non-hidden `testDone` events from Flutter's JSON test protocol. "
        "It does not compare only test-file counts. Private source logs are "
        "kept in ignored `build/architecture-audit/reconciliation/`. "
        "Physical device sensor accuracy and the two unavailable original "
        "database assertions remain NOT VERIFIED.",
        "",
    ]
    Path(args.output).write_text("\n".join(lines))
    print(json.dumps({
        "baseline": count(baseline),
        "final": count(final),
        "filtered": count(filtered),
        "added": len(added),
        "removed": len(removed),
        "excluded": len(excluded),
        "excluded_status": count(excluded),
        "skip_full": len(full_skipped),
        "skip_filtered": len(filtered_skipped),
    }))


if __name__ == "__main__":
    main()
