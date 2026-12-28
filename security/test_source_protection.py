"""Negative tests: staged blobs, source exposure and private-only remotes."""
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import source_protection as guard
import install_hooks


def git(repo, *arguments):
    return subprocess.run(["git", "-C", str(repo), *arguments],
                          check=True, capture_output=True).stdout


class SourceProtectionTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.policy = guard.load_policy()

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="aetron-security-test-")
        self.addCleanup(self.tmp.cleanup)
        self.repo = Path(self.tmp.name)
        git(self.repo, "init", "-q")
        git(self.repo, "config", "user.email", "source-guard-test@example.invalid")
        git(self.repo, "config", "user.name", "Source Guard Test")

    def stage(self, path: str, content: str):
        file = self.repo / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(content)
        git(self.repo, "add", "--", path)

    def test_normal_dart_staged_passes(self):
        self.stage("lib/features/home.dart", "const preview = 'normal code';\n")
        self.assertEqual(guard.scan_index(self.repo, self.policy, "staged"), [])

    def test_staged_copy_not_working_tree_is_scanned(self):
        self.stage("lib/features/home.dart", "const key = 'ghp_" + "a" * 35 + "';")
        (self.repo / "lib/features/home.dart").write_text("// changed after git add")
        issues = guard.scan_index(self.repo, self.policy, "staged")
        self.assertTrue(any("SUSPECTED_SECRET" in issue for issue in issues))
        self.assertTrue(all("ghp_" not in issue for issue in issues))

    def test_forced_add_of_private_study_is_blocked(self):
        self.stage("docs/defense/algorithm-lab/index.html", "<html>private</html>")
        self.assertTrue(any("PROTECTED_PATH" in problem for problem in
                            guard.scan_index(self.repo, self.policy, "staged")))

    def test_source_map_and_keys_blocked(self):
        self.stage("build/web/assets/app.js.map", "test source map")
        self.assertTrue(guard.scan_index(self.repo, self.policy, "staged"))

    def test_high_confidence_secrets_detected_without_value_output(self):
        examples = [
            "-----BEGIN " + "PRIVATE KEY-----",
            "ghp_" + "x" * 35,
            "github_pat_" + "x" * 80,
            "AIza" + "z" * 35,
            "AKIA" + "B" * 16,
            "sk-proj-" + "c" * 35,
        ]
        for example in examples:
            with self.subTest(example=example[:8]):
                self.assertTrue(guard.scan_secret(example.encode()))

    def test_unrecognized_remote_fails_closed(self):
        self.assertIsNone(guard.github_slug("https://example.com/acme/repo.git"))
        self.assertEqual(guard.github_slug("git@github.com:owner/project.git"),
                         "owner/project")
        self.assertEqual(guard.github_slug("https://github.com/owner/project.git"),
                         "owner/project")

    @patch("source_protection.remote_is_private", return_value=(False, "PUBLIC_REPO"))
    def test_public_remote_is_blocked_under_private_only_policy(self, resolver):
        private_policy = dict(self.policy, repository_visibility="private-only")
        result = guard.check_push(self.repo, private_policy,
                                  "https://github.com/example/project.git")
        self.assertEqual(result, ["PUBLIC_REPO"])
        resolver.assert_called_once()

    @patch("source_protection.remote_is_private", return_value=(True, "private"))
    def test_private_remote_is_allowed_under_private_only_policy(self, resolver):
        private_policy = dict(self.policy, repository_visibility="private-only")
        self.assertEqual(guard.check_push(self.repo, private_policy,
                                          "git@github.com:owner/private.git"), [])
        resolver.assert_called_once()

    def test_public_allowed_policy_permits_clean_github_remote_and_blocks_secrets(self):
        public_policy = dict(self.policy, repository_visibility="public-allowed")
        self.stage("lib/features/home.dart", "const ok = true;\n")
        self.assertEqual(
            guard.check_push(self.repo, public_policy,
                             "https://github.com/owner/public.git"),
            [],
        )
        self.assertTrue(
            guard.check_push(self.repo, public_policy,
                             "https://example.com/acme/repo.git")
        )
        self.stage("lib/features/leak.dart", "const key = 'ghp_" + "a" * 35 + "';")
        issues = guard.check_push(self.repo, public_policy,
                                  "https://github.com/owner/public.git")
        self.assertTrue(any("SUSPECTED_SECRET" in issue for issue in issues))

    def test_tested_managed_hooks_cannot_overwrite_custom_hooks(self):
        hooks = install_hooks.common_hooks(self.repo)
        hooks.mkdir(exist_ok=True)
        (hooks / "pre-push").write_text("#!/bin/sh\necho custom\n")
        with self.assertRaisesRegex(ValueError, "Refusing to replace"):
            install_hooks.install(self.repo)
        self.assertFalse((hooks / "pre-commit").exists())

    def test_hooks_install_once_without_overwriting(self):
        paths = install_hooks.install(self.repo)
        self.assertEqual(len(paths), 2)
        self.assertEqual(paths, install_hooks.install(self.repo))
        for path in paths:
            self.assertTrue(path.stat().st_mode & 0o111)
            self.assertIn(install_hooks.MARKER, path.read_text())
            self.assertIn("source_protection.py", path.read_text())

    def test_github_ci_enforces_visibility_policy_and_has_a_real_scan(self):
        ci = (Path(__file__).resolve().parents[1] /
              ".github/workflows/ci.yml").read_text()
        self.assertIn("source-protection:", ci)
        self.assertIn("github.event.repository.private", ci)
        self.assertIn("repository_visibility", ci)
        self.assertIn("security/source_protection.py tracked", ci)
        self.assertIn("unittest discover -s security", ci)


if __name__ == "__main__":
    unittest.main()
