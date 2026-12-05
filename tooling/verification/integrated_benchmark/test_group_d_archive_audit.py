"""Archive-custody guards on the retained development artifacts, not synthetic truth."""

import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import group_d_archive_audit as subject


@unittest.skipUnless(os.environ.get("AETRON_GROUP_D_ARCHIVE"), "Retained Round 1 archive required")
class ArchiveGuards(unittest.TestCase):
    def test_changed_receipt_is_rejected(self):
        root = Path(os.environ["AETRON_GROUP_D_ARCHIVE"])
        with tempfile.TemporaryDirectory() as folder:
            target = Path(folder)
            for name in ("input_manifest.json", "post-client.jsonl", "post-results.jsonl", "sensor-input.jsonl", "reference.json"):
                (target / name).symlink_to((root / name).resolve())
            receipt = json.loads((root / "post-receipt.json").read_text())
            receipt["runtime_sha"] = "unverified"
            (target / "post-receipt.json").write_text(json.dumps(receipt))
            with self.assertRaisesRegex(ValueError, "'receipt': False"):
                subject.audit(target)

    def test_duplicate_client_id_is_rejected(self):
        root = Path(os.environ["AETRON_GROUP_D_ARCHIVE"])
        original = subject.rows

        def duplicate(path):
            if path.name == "post-client.jsonl":
                first = next(original(path))
                return iter([first, first])
            return original(path)

        with patch.object(subject, "rows", duplicate):
            with self.assertRaisesRegex(ValueError, "Duplicate client ID"):
                subject.audit(root)

    def test_missing_result_roster_is_rejected(self):
        root = Path(os.environ["AETRON_GROUP_D_ARCHIVE"])
        original = subject.rows
        with patch.object(subject, "rows", lambda path: iter([]) if path.name == "post-results.jsonl" else original(path)):
            with self.assertRaisesRegex(ValueError, "'complete_unique_roster': False"):
                subject.audit(root)


if __name__ == "__main__":
    unittest.main()
