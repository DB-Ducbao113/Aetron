import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory
import unittest
from uuid import uuid4

from exhaustive_session_major import (
    IMMUTABLE_INPUT, SPOOL_OUTPUT, compare_artifacts, session_major_harness,
)


class SessionMajorPrototypeTest(unittest.TestCase):
    def test_moves_only_the_batch_loop_and_reuses_the_frozen_workout_body(self):
        fixture = """import 'dart:convert';
void main() {
    final sink = File(env['AETRON_INTEGRATED_RECORD']!).openWrite();
        diagnostics.clear();
        final row = await frozenReplay(track);
        sink.writeln(jsonEncode(row));
  }, timeout: const Timeout(Duration(minutes: 30)));
}
"""
        candidate = session_major_harness(fixture)
        self.assertLess(candidate.index("await for (final line"), candidate.index("final track = jsonDecode"))
        self.assertLess(candidate.index("final track = jsonDecode"), candidate.index("index < schedules.length",
                                                                                    candidate.index("final track")))
        self.assertEqual(candidate.count("final row = await frozenReplay(track);"), 1)
        self.assertIn("await _assembleSpools(spools, target);", candidate)

    def test_parity_validates_session_identity_and_roster_while_retaining_timing_artifacts(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            baseline, candidate = root / "control.jsonl", root / "candidate.jsonl"
            session_id = str(uuid4())
            record = {"configuration_id": "ex-w-00000", "id": "track", "host_record_save_us": 321,
                      "reconstructed_path": [[0, 51.0, 1.0]],
                      "worker": {"distance_m": 25.0}, "worker_input": {"workout": {
                          "id": session_id, "client_research_result_json": {
                              "session_id": session_id, "audit": {"preprocessing_latency_us_per_sample": 2},
                          },
                      }}}
            baseline.write_text(json.dumps(record) + "\n")
            workout = record["worker_input"]["workout"]
            workout["id"] = str(uuid4())
            workout["client_research_result_json"]["session_id"] = workout["id"]
            workout["client_research_result_json"]["audit"]["preprocessing_latency_us_per_sample"] = 3
            record["host_record_save_us"] = 111
            candidate.write_text(json.dumps(record) + "\n")
            self.assertEqual(compare_artifacts(baseline, candidate, expected=[("ex-w-00000", "track")],
                                               required_key="worker_input"), 1)
            with self.assertRaisesRegex(ValueError, "Unexpected roster"):
                compare_artifacts(baseline, candidate, expected=[("ex-w-00000", "other track")])

            workout["client_research_result_json"]["session_id"] = str(uuid4())
            candidate.write_text(json.dumps(record) + "\n")
            with self.assertRaisesRegex(ValueError, "claim identity"):
                compare_artifacts(baseline, candidate)

            workout["client_research_result_json"]["session_id"] = workout["id"]
            record["reconstructed_path"][0][2] = 1.01
            candidate.write_text(json.dumps(record) + "\n")
            with self.assertRaisesRegex(ValueError, "Replay differs"):
                compare_artifacts(baseline, candidate)

    @unittest.skipUnless(shutil.which("dart"), "Dart SDK unavailable")
    def test_dart_input_mutation_is_rejected_and_spools_are_assembled_in_cell_order(self):
        body = """
Future<void> main() async {
  final row = jsonDecode('{"events":[[1,"gps"]]}', reviver: _immutableInput) as Map;
  final events = (row['events'] as List).cast<List>();
  if (events.single[0] != 1) throw StateError('Input changed');
  for (final attempt in [
    () => row['events'] = [],
    () => events.clear(),
    () => events.single[0] = 7,
  ]) {
    try {
      attempt();
      throw StateError('Writable fixture');
    } on UnsupportedError {}
  }
  final first = File('first.jsonl');
  final second = File('second.jsonl');
  await first.writeAsString('a1\\na2\\n');
  await second.writeAsString('b1\\nb2\\n');
  final output = File('assembled.jsonl');
  await _assembleSpools([first, second], output);
  if (await output.readAsString() != 'a1\\na2\\nb1\\nb2\\n') throw StateError('Wrong cell order');
}
"""
        with TemporaryDirectory() as directory:
            script = Path(directory) / "smoke.dart"
            script.write_text("import 'dart:collection';\nimport 'dart:convert';\nimport 'dart:io';\n"
                              + IMMUTABLE_INPUT + SPOOL_OUTPUT + body)
            subprocess.run(["dart", str(script)], cwd=directory, check=True, capture_output=True)
