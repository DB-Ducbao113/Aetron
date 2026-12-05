"""Synthetic contract tests only; these inputs never enter scientific runs."""

from __future__ import annotations

from copy import deepcopy
from argparse import Namespace
import csv
import json
from pathlib import Path
from types import SimpleNamespace
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from system_benchmark import datasets, reporting, cli, engine
from test_field_evaluation import field as synthetic_field
from system_benchmark.field_evaluation import validate_field


class DataRootDiscovery(unittest.TestCase):
    def _make_source(self, root: Path, dataset_id: str) -> None:
        source = datasets._source_file(root / "tooling/data", dataset_id)
        source.parent.mkdir(parents=True, exist_ok=True)
        source.touch()

    def test_worktree_metadata_directory_does_not_hide_main_archives(self):
        with tempfile.TemporaryDirectory() as temporary:
            sandbox = Path(temporary)
            isolated = sandbox / "isolated"
            main = sandbox / "main"
            (isolated / "tooling/data/adaptive_tracking_candidates").mkdir(parents=True)
            self._make_source(main, "caramaschi")
            self._make_source(main, "tu-wien-cycling")
            with mock.patch.object(cli, "ROOT", isolated), mock.patch.object(
                    cli.subprocess, "run",
                    return_value=SimpleNamespace(stdout=str(main / ".git") + "\n")):
                self.assertEqual(cli._default_data_root(), main / "tooling/data")

    def test_local_complete_store_wins_over_incomplete_main_store(self):
        with tempfile.TemporaryDirectory() as temporary:
            sandbox = Path(temporary)
            isolated = sandbox / "isolated"
            main = sandbox / "main"
            self._make_source(isolated, "caramaschi")
            self._make_source(isolated, "tu-wien-walking")
            self._make_source(main, "caramaschi")
            with mock.patch.object(cli, "ROOT", isolated), mock.patch.object(
                    cli.subprocess, "run",
                    return_value=SimpleNamespace(stdout=str(main / ".git") + "\n")):
                self.assertEqual(cli._default_data_root(), isolated / "tooling/data")

    def test_absent_git_metadata_falls_back_without_inventing_a_source(self):
        with tempfile.TemporaryDirectory() as temporary:
            isolated = Path(temporary) / "isolated"
            with mock.patch.object(cli, "ROOT", isolated), mock.patch.object(
                    cli.subprocess, "run",
                    side_effect=FileNotFoundError("git unavailable")):
                self.assertEqual(cli._default_data_root(), isolated / "tooling/data")


class MethodReceiptIntegrity(unittest.TestCase):
    def test_frozen_engine_rejects_changed_runtime_source(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            receipt = root / "docs/research/FINAL_ENGINE_FREEZE.json"
            receipt.parent.mkdir(parents=True)
            receipt.write_text(json.dumps({"runtime_commit": "a"*40, "configuration": {}}))
            with mock.patch.object(engine, "_git", side_effect=lambda _, *args:
                                   "lib/changed.dart" if args[0] == "diff" else ""):
                with self.assertRaisesRegex(ValueError, "Frozen engine source differs"):
                    engine.engine_info("full-thesis", root)

    def test_scoring_receipt_covers_cli_field_reporting_and_source_adapters(self):
        expected = {"cli.py", "field_evaluation.py", "reporting.py",
                    "evaluation.py", "engine_replay.dart.in", "datasets.py"}
        self.assertTrue(expected <= set(cli.SCORING_SOURCE_FILES))
        self.assertIn("tooling/verification/audit_system_datasets.py",
                      cli.SCORING_DEPENDENCY_FILES)
        self.assertIn("tooling/verification/integrated_benchmark/multisport.py",
                      cli.SCORING_DEPENDENCY_FILES)
        original = cli._scoring_code_hash()
        sha = cli._sha
        for changed in ("cli.py", "field_evaluation.py", "reporting.py",
                        "audit_system_datasets.py"):
            with self.subTest(changed=changed):
                with mock.patch.object(
                        cli, "_sha",
                        side_effect=lambda path: "0" * 64 if path.name == changed
                        else sha(path)):
                    self.assertNotEqual(cli._scoring_code_hash(), original)


class DatasetContract(unittest.TestCase):
    def test_nine_registry_members_and_provenance(self):
        self.assertEqual(len(datasets.TITLES), 9)
        self.assertEqual(len(datasets.DATASET_IDS), 12)
        for item in datasets.inventory(Path("/absent")):
            self.assertEqual(item["designation"], "EXPOSED_DEVELOPMENT")
            self.assertIs(item["independent_eligible"], False)
            self.assertEqual(item["status"], "MISSING")

    def test_event_timestamp_and_native_steps_units(self):
        self.assertEqual(datasets._event([1_234_567, "gps", 48, 16, 4, 1, 90, 200]),
                         {"timestamp_ms": 1235, "type": "gps",
                          "latitude": 48, "longitude": 16,
                          "horizontal_accuracy_m": 4, "speed_mps": 1,
                          "heading_deg": 90, "altitude_m": 200})
        self.assertEqual(
            datasets._event([1234000, "steps", 12, 1200000])["native_step_count"], 12)
        self.assertEqual(datasets._event([1234000, "steps", 12, 1200000])[
            "sensor_capture_timestamp_ms"], 1200)

    def test_missing_observation_channels_remain_null(self):
        reading = datasets._event([2_000_000, "gps", 48, 16, None, None, None, None])
        self.assertIsNone(reading["horizontal_accuracy_m"])
        self.assertIsNone(reading["speed_mps"])
        self.assertNotIn("native_step_count", reading)

    def test_normalized_iod_scopes_and_label_separation(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            (root / "har_pmd").mkdir()
            source = root / "har_pmd/public_iod_epochs.csv"
            source.write_text(
                "recording,cluster,scenario,label,second,daytime,light,mag,acc,gps_accuracy,gps_speed,pressure,pressure_delta_10s\n"
                "A_running,1,running,indoor,0,1,200,45,1,,,,\n"
                "A_running,1,running,outdoor,1,1,210,46,2,,,,\n",
                encoding="utf-8")
            record, = list(datasets._normalized_epoch(root, "har-pmd"))
            self.assertEqual(record["activity"], "running")
            self.assertEqual(len(record["events"]), 2)
            self.assertEqual([e["timestamp_ms"] for e in record["events"]], [1000, 2000])
            self.assertEqual([e["label"] for e in record["truth"]["environment_labels"]],
                             ["indoor", "outdoor"])
            self.assertNotIn("label", record["events"][0])
            self.assertFalse(record["channels"]["magnetic_variance"])

    def test_missing_native_pedometer_prevents_indoor_claim(self):
        record = {
            "activity": "running", "channels": {"native_steps": False},
            "events": [{"type": "imu", "timestamp_ms": 0}],
            "truth": {"distance_m": 100, "steps": 125,
                      "indoor_reference_verified": True},
        }
        self.assertEqual(cli._eligible(record, "indoor"),
                         (False, "Native platform pedometer channel unavailable"))
        record["channels"]["native_steps"] = {"available": False,
                                                "reason": "permission_denied"}
        self.assertFalse(cli._eligible(record, "indoor")[0])

    def test_independent_observed_indoor_course_enables_field_indoor_only(self):
        raw = synthetic_field()
        raw["references"].pop("transitions")
        raw["references"]["scene"] = {
            "measurement_method": "observer_whole_recording",
            "environment": "indoor", "observer_id": "observer-a",
            "evidence_id": "scene-log", "independent_from_app": True,
        }
        raw["channels"]["native_steps"] = {
            "available": True, "origin": "phone_native",
            "native_api": "CMPedometer", "source_device_id": raw["device_id"],
        }
        session = validate_field(raw)
        self.assertTrue(cli._eligible(session, "indoor")[0])
        self.assertFalse(cli._eligible(session, "outdoor")[0])

    def test_cycling_environment_exclusion(self):
        session = {"activity": "cycling",
                   "truth": {"environment_labels": [{"timestamp_ms": 0, "label": "outdoor"}]},
                   "events": [{"timestamp_ms": 0, "type": "gps"}]}
        self.assertFalse(cli._eligible(session, "environment")[0])

    def test_missing_physical_transitions_not_zero_latency(self):
        self.assertFalse(cli._eligible({"activity": "walking", "truth": {}}, "switching")[0])

    def test_component_only_original_count_and_static_source_cannot_be_upgraded_to_workout(self):
        for activity, module in [
            ("walking", "indoor"),
            ("stationary", "outdoor"),
        ]:
            candidate = {
                "activity": activity,
                "component_only": True,
                "channels": {"gps": True, "native_steps": True},
                "truth": {
                    "distance_m": 0,
                    "steps": 20,
                    "indoor_reference_verified": True,
                    "outdoor_reference_verified": True,
                },
                "events": [{"type": "gps", "timestamp_ms": 1000}],
                "scoped_support": {
                    "indoor_distance": "NOT_SUPPORTED",
                    "outdoor_moving_distance": "NOT_SUPPORTED",
                },
            }
            allowed, reason = cli._eligible(candidate, module)
            self.assertFalse(allowed)
            self.assertIn("SCOPED_COMPONENT_ONLY_NOT_SUPPORTED", reason)




class EngineBoundary(unittest.TestCase):
    def fixture(self):
        return {"dataset_id": "har-pmd", "session_id": "walking_indoor_label",
                "recording_id": "walking_indoor_label",
                "activity": "walking",
                "channels": {"gps": False, "native_steps": False},
                "events": [{"timestamp_ms": 0, "sample_index": 0,
                            "type": "environment", "ambient_lux": 20,
                            "other_unknown_feature": "not sent to runtime"}],
                "truth": {"environment_labels": [{"sample_index": 0, "label": "indoor"}]}}

    def test_truth_never_sent_to_engine_and_input_not_mutated(self):
        input_record = self.fixture()
        untouched = deepcopy(input_record)
        observed = cli._engine_view(input_record)
        self.assertNotIn("truth", observed)
        self.assertNotIn("recording_id", observed)
        self.assertNotIn("indoor", json.dumps(observed))
        self.assertNotIn("other_unknown_feature", json.dumps(observed))
        self.assertEqual(input_record, untouched)
        self.assertEqual(cli._engine_view(input_record), observed)

    def test_reject_labels_in_events(self):
        record = self.fixture()
        record["events"][0]["ground_truth_environment_label"] = "indoor"
        with self.assertRaisesRegex(ValueError, "leaked"):
            cli._engine_view(record)

    def test_pinned_historical_engine_revision_declared(self):
        self.assertEqual(engine.REGISTRY["pre-thesis"], engine.PRE_PIN)
        self.assertIsNone(engine.REGISTRY["full-thesis"])
        with mock.patch.object(engine, "_git", side_effect=lambda path, command, *args:
                               "commit" if command == "cat-file" else engine.PRE_PIN):
            info = engine.engine_info("pre-thesis", Path("."))
        self.assertFalse(info["verified_as_original_pre_thesis_release"])
        self.assertEqual(info["status"], "HISTORICAL_PRE_PROXY")
        with self.assertRaises(ValueError):
            engine.engine_info("invented-baseline", Path("."))

    def test_native_harness_uses_actual_dart_services(self):
        dart = engine._materialize_template(is_pre=False)
        self.assertIn("tracker.evaluateGpsUpdate(", dart)
        self.assertIn("RuleBasedEnvironmentClassifier()", dart)
        self.assertIn("GpsSmoothingService.forActivity", dart)
        self.assertNotIn("@@", dart)
        pre = engine._materialize_template(is_pre=True)
        self.assertNotIn("RuleBasedEnvironmentClassifier()", pre)
        self.assertIn("const GpsSmoothingService()", pre)

    def test_channel_presence_is_projected_without_ground_truth_or_evidence_metadata(self):
        record = self.fixture()
        record["channels"]["gps"] = {
            "available": True,
            "origin": "phone_native",
            "source_device_id": "phone-private",
            "observer_evidence": {"reference_distance_m": 400.0},
        }
        record["channels"]["native_steps"] = {
            "available": False,
            "reason": "permission_denied",
        }
        original = deepcopy(record)
        observed = cli._engine_view(record)
        self.assertEqual(observed["channels"], {"gps": True, "native_steps": False})
        self.assertNotIn("reference_distance_m", json.dumps(observed))
        self.assertNotIn("phone-private", json.dumps(observed))
        self.assertEqual(record, original)


    def test_channel_label_key_and_nested_event_oracle_fail_closed(self):
        record = self.fixture()
        record["channels"]["truth_label"] = "indoor"
        with self.assertRaisesRegex(ValueError, "leaked into channels"):
            cli._engine_view(record)
        del record["channels"]["truth_label"]
        record["events"][0]["magnetometer"] = {
            "x": 2.0, "ground_truth": "indoor",
        }
        with self.assertRaisesRegex(ValueError, "Nested/untrusted"):
            cli._engine_view(record)


    def test_dirty_current_engine_cannot_misattribute_uncommitted_dart_to_git_sha(self):
        # The no-freeze mode rejects any dirty working tree. Use a temporary
        # checkout without FINAL_ENGINE_FREEZE.json so this branch remains
        # independent of the real repository's recently added freeze receipt.
        with tempfile.TemporaryDirectory() as checkout:
            with mock.patch.object(
                engine,
                "_git",
                side_effect=lambda root, *args: (
                    " M lib/features/workout/domain/services/gps_smoothing_service.dart"
                    if args[0] == "status" else "e" * 40
                ),
            ):
                with self.assertRaisesRegex(ValueError, "dirty"):
                    engine.engine_info("full-thesis", Path(checkout))

    def test_frozen_engine_refuses_uncommitted_or_different_production_source(self):
        # A frozen receipt allows evaluation tooling changes but must reject
        # changes under the captured production source directories.
        with mock.patch.object(
            engine, "_git",
            side_effect=lambda root, *args: (
                "lib/features/workout/domain/services/gps_smoothing_service.dart"
                if args[0] == "diff" else
                "" if args[0] == "ls-files" else
                "e" * 40
            ),
        ):
            with self.assertRaisesRegex(ValueError, "Frozen engine source differs"):
                engine.engine_info("full-thesis", Path("."))




class ResultsAndComparison(unittest.TestCase):
    def record(self, name, error):
        return {"dataset_id": "tu-wien-walking", "session_id": name,
                "recording_id": name, "group_id": "same-physical-ride",
                "reference_tier": "phase", "module": "outdoor", "activity": "walking",
                "status": "EVALUATED", "metrics": {
                    "distance_mape_pct": {"status": "EVALUATED", "value": error}},
                "diagnostics": {}}

    def fixture_run(self, name, rows):
        return {"run_id": name, "engine_id": "pre-thesis", "engine_commit": engine.PRE_PIN,
                "algorithm_version": "test", "configuration_hash": "test",
                "dataset_manifest_hash": "fixture-manifest",
                "methodology_hash": "fixture-method",
                "scoring_source_sha256": "a" * 64,
                "designation": "EXPOSED_DEVELOPMENT",
                "benchmark_version": reporting.BENCHMARK_VERSION, "results": rows}

    def test_correlated_reference_views_clustered(self):
        rows = [self.record("a", 10), self.record("b", 90)]
        value, groups, datasets_count = reporting._grouped_metric(rows, "distance_mape_pct")
        self.assertEqual((value, groups, datasets_count), (50.0, 1, 1))
        rows[0]["metrics"]["distance"] = {"status": "EVALUATED", "mae_m": 12}
        rows[1]["metrics"]["distance"] = {"status": "EVALUATED", "mae_m": 8}
        self.assertEqual(reporting._grouped_metric(rows, "distance.mae_m"),
                         (10, 1, 1))

    def test_missing_metrics_remain_not_supported(self):
        table = reporting.metric_table([self.record("a", 15)])
        self.assertEqual(len(table), 12)
        by_label = {row["label"]: row for row in table}
        self.assertEqual(by_label["Outdoor Running MAPE"]["status"], "NOT_SUPPORTED")
        self.assertIsNone(by_label["Environment macro F1"]["value"])

    def test_component_not_supported_is_counted_and_never_renamed_not_tested(self):
        rows = [
            {"dataset_id": "oxford-wpd", "session_id": "w1", "module": "indoor",
             "activity": "walking", "status": "NOT_SUPPORTED", "metrics": {}},
            {"dataset_id": "oxford-wpd", "session_id": "w2", "module": "indoor",
             "activity": "walking", "status": "NOT_TESTED", "metrics": {}},
            {"dataset_id": "hervanta", "session_id": "h1", "module": "outdoor",
             "activity": "stationary", "status": "NOT_SUPPORTED", "metrics": {}},
            {"dataset_id": "hervanta", "session_id": "h2", "module": "outdoor",
             "activity": "stationary", "status": "UNAVAILABLE", "metrics": {}},
            self.record("a", 12),
        ]
        groups = {r["dataset_id"]: r for r in reporting.coverage_rows(rows)}
        self.assertEqual(groups["oxford-wpd"]["not_supported_units"], 1)
        self.assertEqual(groups["oxford-wpd"]["not_tested_units"], 1)
        self.assertEqual(groups["hervanta"]["not_supported_units"], 1)
        self.assertEqual(groups["hervanta"]["unavailable_units"], 1)
        for group in groups.values():
            self.assertEqual(group["attempted_units"], sum(group[name] for name in
                ("evaluated_units", "not_tested_units", "not_supported_units",
                 "unavailable_units", "failed_units")))
        only_unsupported = reporting.metric_table([rows[0]])
        indoor = next(r for r in only_unsupported if r["label"] == "Walking fallback distance MAPE")
        self.assertEqual(indoor["status"], "NOT_SUPPORTED")
        self.assertIsNone(indoor["value"])
        with tempfile.TemporaryDirectory() as directory:
            destination = reporting.new_result_directory(Path(directory))
            doc = self.fixture_run(destination.name, rows)
            reporting.publish_run(destination, doc)
            with (destination / "coverage.csv").open(newline="") as source:
                exported = list(csv.DictReader(source))
            self.assertEqual(len(exported), 3)
            self.assertEqual(
                next(r for r in exported if r["dataset_id"] == "oxford-wpd")
                ["not_supported_units"], "1")
            self.assertIn("Not supported", (destination / "report.md").read_text())
            self.assertIn("NOT_SUPPORTED: 2", reporting.baseline_markdown(doc))
            self.assertEqual(reporting.read_run(destination)["results"], rows)

    def test_unknown_result_status_fails_closed(self):
        with self.assertRaisesRegex(ValueError, "Unsupported benchmark result status"):
            reporting.coverage_rows([{"dataset_id": "unknown", "status": "REALLY_GOOD"}])

    def test_immutable_run_result_and_file_types(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            result_dir = reporting.new_result_directory(root)
            document = self.fixture_run(result_dir.name, [self.record("real", 14)])
            reporting.publish_run(result_dir, document)
            self.assertEqual(reporting.read_run(result_dir)["run_id"], result_dir.name)
            receipt = reporting.baseline_markdown(document)
            self.assertIn(document["run_id"], receipt)
            self.assertIn("Outdoor Walking MAPE", receipt)
            self.assertIn("NOT_TESTED", receipt)
            for name in ("run.json", "sessions.csv", "sessions.jsonl", "metrics.csv",
                         "coverage.csv", "dataset_metrics.csv", "activity_metrics.csv",
                         "artifacts_sha256.json", "report.md", "charts/distance-errors.svg",
                         "charts/environment-confusion.svg", "charts/coverage.svg"):
                self.assertTrue((result_dir / name).is_file(), name)
            with self.assertRaises(FileExistsError):
                reporting.publish_run(result_dir, document)
            with (result_dir / "sessions.csv").open("a") as handle:
                handle.write("\n# tampered")
            with self.assertRaisesRegex(ValueError, "checksum"):
                reporting.read_run(result_dir)

    def test_sealed_v100_and_v101_remain_readable_but_not_method_comparable(self):
        for version in ("1.0.0", "1.0.1"):
            with self.subTest(version=version), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary)
                directory = reporting.new_result_directory(root)
                original = self.fixture_run(directory.name, [self.record("old", 12)])
                original["benchmark_version"] = version
                reporting.publish_run(directory, original)
                observed = reporting.read_run(directory)
                self.assertEqual(observed["benchmark_version"], version)
                self.assertEqual(observed["results"], original["results"])
                current = self.fixture_run("current", [self.record("old", 11)])
                with self.assertRaisesRegex(ValueError, "benchmark_version"):
                    reporting.compare_runs(observed, current)
                with (directory / "sessions.csv").open("a") as output:
                    output.write("\n# tampered legacy result")
                with self.assertRaisesRegex(ValueError, "checksum"):
                    reporting.read_run(directory)

    def test_comparison_requires_identical_method_and_manifest(self):
        old = self.fixture_run("old", [self.record("a", 50)])
        new = self.fixture_run("new", [self.record("a", 35)])
        diff = reporting.compare_runs(old, new)
        self.assertEqual(diff["matched_units"], 1)
        self.assertEqual(diff["matched_evaluable_units"], 1)
        metric = next(row for row in diff["table"]
                      if row["label"] == "Outdoor Walking MAPE")
        self.assertEqual(metric["difference"], -15)
        new["dataset_manifest_hash"] = "different"
        with self.assertRaisesRegex(ValueError, "manifest"):
            reporting.compare_runs(old, new)
        new["dataset_manifest_hash"] = "fixture-manifest"
        new["methodology_hash"] = "different"
        with self.assertRaisesRegex(ValueError, "methodology"):
            reporting.compare_runs(old, new)
        new["methodology_hash"] = "fixture-method"
        old["scoring_source_sha256"] = "b" * 64
        new["scoring_source_sha256"] = "c" * 64
        with self.assertRaisesRegex(ValueError, "scoring_source"):
            reporting.compare_runs(old, new)
        old.pop("scoring_source_sha256")
        with self.assertRaisesRegex(ValueError, "receipt missing"):
            reporting.compare_runs(old, new)

    def test_comparison_reports_actual_and_common_coverage(self):
        old = self.fixture_run("old", [self.record("a", 10), self.record("b", 20)])
        candidate = self.fixture_run("new", [self.record("a", 5)])
        result = reporting.compare_runs(old, candidate)
        self.assertEqual(result["matched_units"], 1)
        self.assertEqual(result["matched_evaluable_units"], 1)
        table = next(row for row in result["table"]
                     if row["label"] == "Outdoor Walking MAPE")
        self.assertEqual(table["common_physical_groups"], 1)
        self.assertEqual(table["candidate_actual_groups"], 1)
        self.assertEqual(table["baseline_actual_groups"], 1)

    def test_equal_comparison_renders_zero_and_preserves_missing_support(self):
        old = self.fixture_run("old", [self.record("a", 10)])
        new = self.fixture_run("new", [self.record("a", 10)])
        comparison = reporting.compare_runs(old, new)
        unsupported = next(row for row in comparison["table"]
                           if row["label"] == "Outdoor Running MAPE")
        with tempfile.TemporaryDirectory() as directory:
            destination = Path(directory)
            reporting.publish_comparison(destination, comparison)
            svg = (destination / "comparison-distance-mape.svg").read_text()
            self.assertIn('width="0"', svg)
            self.assertIn("0.000%", svg)
            self.assertIn("NO_SCORE", svg)
            self.assertTrue((destination / "artifacts_sha256.json").is_file())
        self.assertEqual(unsupported["status"], "NOT_SUPPORTED")

    def test_comparison_missing_legacy_classifier_is_unavailable(self):
        unavailable = {**self.record("a", 10), "module": "environment",
                       "status": "UNAVAILABLE", "metrics": {}}
        old = self.fixture_run("old", [unavailable])
        new = self.fixture_run("new", [unavailable])
        environment = next(row for row in reporting.compare_runs(old, new)["table"]
                           if row["label"] == "Environment macro F1")
        self.assertEqual(environment["status"], "UNAVAILABLE")



    def test_component_not_supported_is_counted_and_never_renamed_not_tested(self):
        rows = [
            {"dataset_id": "oxford-wpd", "session_id": "w1", "module": "indoor",
             "activity": "walking", "status": "NOT_SUPPORTED", "metrics": {}},
            {"dataset_id": "oxford-wpd", "session_id": "w2", "module": "indoor",
             "activity": "walking", "status": "NOT_TESTED", "metrics": {}},
            {"dataset_id": "hervanta", "session_id": "h1", "module": "outdoor",
             "activity": "stationary", "status": "NOT_SUPPORTED", "metrics": {}},
            {"dataset_id": "hervanta", "session_id": "h2", "module": "outdoor",
             "activity": "stationary", "status": "UNAVAILABLE", "metrics": {}},
            self.record("a", 12),
        ]
        groups = {r["dataset_id"]: r for r in reporting.coverage_rows(rows)}
        self.assertEqual(groups["oxford-wpd"]["not_supported_units"], 1)
        self.assertEqual(groups["oxford-wpd"]["not_tested_units"], 1)
        self.assertEqual(groups["hervanta"]["not_supported_units"], 1)
        self.assertEqual(groups["hervanta"]["unavailable_units"], 1)
        for group in groups.values():
            self.assertEqual(group["attempted_units"], sum(group[name] for name in
                ("evaluated_units", "not_tested_units", "not_supported_units",
                 "unavailable_units", "failed_units")))
        only_unsupported = reporting.metric_table([rows[0]])
        indoor = next(r for r in only_unsupported if r["label"] == "Walking fallback distance MAPE")
        self.assertEqual(indoor["status"], "NOT_SUPPORTED")
        self.assertIsNone(indoor["value"])
        with tempfile.TemporaryDirectory() as directory:
            destination = reporting.new_result_directory(Path(directory))
            doc = self.fixture_run(destination.name, rows)
            reporting.publish_run(destination, doc)
            with (destination / "coverage.csv").open(newline="") as source:
                exported = list(csv.DictReader(source))
            self.assertEqual(len(exported), 3)
            self.assertEqual(
                next(r for r in exported if r["dataset_id"] == "oxford-wpd")
                ["not_supported_units"], "1")
            self.assertIn("Not supported", (destination / "report.md").read_text())
            self.assertIn("NOT_SUPPORTED: 2", reporting.baseline_markdown(doc))
            self.assertEqual(reporting.read_run(destination)["results"], rows)


    def test_unknown_result_status_fails_closed(self):
        with self.assertRaisesRegex(ValueError, "Unsupported benchmark result status"):
            reporting.coverage_rows([{"dataset_id": "unknown", "status": "REALLY_GOOD"}])




class FieldCliBridge(unittest.TestCase):
    def test_domain_replay_does_not_claim_native_indoor_distance(self):
        replay = {"diagnostics": {"scope": "host_domain_services"}}
        outcome = {
            "status": "EVALUATED", "metrics": {
                "distance": {"status": "EVALUATED", "mae_m": 100},
                "distance_mape_pct": {"status": "EVALUATED", "value": 100},
                "steps": {"status": "EVALUATED", "mae_steps": 2},
            },
            "diagnostics": {},
        }
        corrected = cli._enforce_runtime_scope(outcome, "indoor", replay)
        self.assertEqual(corrected["status"], "EVALUATED")  # Step count only
        self.assertEqual(corrected["metrics"]["distance"]["status"], "UNAVAILABLE")
        self.assertIsNone(corrected["metrics"]["distance_mape_pct"]["value"])
        self.assertEqual(corrected["metrics"]["steps"]["mae_steps"], 2)

    def test_domain_replay_does_not_claim_mixed_route_source_handover(self):
        replay = {"diagnostics": {"scope": "host_domain_services"}}
        outcome = {
            "status": "EVALUATED", "metrics": {
                "switching": {"status": "EVALUATED", "mean_latency_s": 0.0},
                "distance": {"status": "EVALUATED", "mae_m": 0},
                "mixed_route_distance_error_m": {"status": "EVALUATED", "value": 0},
                "environment_transitions": {"status": "NOT_TESTED"},
            },
        }
        corrected = cli._enforce_runtime_scope(outcome, "switching", replay)
        self.assertEqual(corrected["status"], "UNAVAILABLE")
        self.assertEqual(corrected["metrics"]["switching"]["status"], "UNAVAILABLE")
        self.assertIsNone(corrected["metrics"]["mixed_route_distance_error_m"]["value"])

    def test_synthetic_field_import_reuses_runner_without_historical_split_leak(self):
        """Software-only fixture in temp dir; never published as science."""
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            input_path = root / "recording.json"
            input_path.write_text(json.dumps(synthetic_field()), encoding="utf-8")
            args = Namespace(
                field=input_path, dataset=None, engine="full-thesis",
                data_root=root, results_root=root / "results",
                checkout=Path("."), module="switching", limit=None)
            def native(engine_id, sessions, checkout):
                self.assertEqual(len(sessions), 1)
                record = sessions[0]
                self.assertNotIn("truth", record)
                self.assertNotIn("references", record)
                self.assertNotIn("wheel", json.dumps(record))
                return [{
                    "session_id": record["session_id"],
                    "samples": [
                        {"timestamp_ms": 100, "environment": "indoor",
                         "active_source": "gps", "distance_m": 0},
                        {"timestamp_ms": 4000, "environment": "outdoor",
                         "active_source": "gps", "distance_m": 25},
                        {"timestamp_ms": 9000, "environment": "indoor",
                         "active_source": "gps", "distance_m": 85},
                    ],
                    "distance_m": 100, "step_count": 0,
                    "coverage": {}, "diagnostics": {},
                }]
            with mock.patch.object(engine, "engine_info", return_value={
                "commit": "f" * 40, "algorithm_version": "synthetic",
                "config_hash": "d" * 64,
            }), mock.patch.object(engine, "run_batch", side_effect=native):
                self.assertEqual(cli.run_command(args), 0)
            result_path, = (root / "results").glob("run-*")
            recorded = reporting.read_run(result_path)
            self.assertEqual(recorded["designation"], "INDEPENDENT_FIELD")
            self.assertTrue(recorded["invocation"]["field_import"])
            self.assertEqual(recorded["results"][0]["status"], "EVALUATED")
            self.assertEqual(recorded["results"][0]["dataset_id"], "future-field-study")
            self.assertEqual(len(recorded["scoring_source_sha256"]), 64)


if __name__ == "__main__":
    unittest.main()
