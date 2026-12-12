"""Check Compose interpolation without starting services or exposing environment values."""

import json
import os
from pathlib import Path
import subprocess
import unittest

BACKEND = Path(__file__).resolve().parents[1]
KEY = "AETRON_WORKER_DISPATCH_SECRET"
WORKERS = {"deterministic-finalize-worker", "route-correction-worker"}


def compose_services(secret=None):
    env = {"PATH": os.environ.get("PATH", "")}
    if secret is not None:
        env[KEY] = secret
    result = subprocess.run(
        ["docker", "compose", "--env-file", os.devnull, "config", "--format", "json"],
        cwd=BACKEND,
        env=env,
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode:
        raise AssertionError("Compose config failed")
    return json.loads(result.stdout)["services"]


class ComposeWorkerEnvironmentTest(unittest.TestCase):
    def test_only_workers_receive_the_supplied_value(self):
        synthetic = "synthetic-dispatch-test-" + "x" * 32
        services = compose_services(synthetic)
        self.assertTrue(WORKERS <= services.keys(), "worker services missing")
        for name, service in services.items():
            environment = service.get("environment", {})
            if name in WORKERS:
                self.assertTrue(environment.get(KEY) == synthetic, name)
            else:
                self.assertTrue(KEY not in environment, name)

    def test_missing_value_has_no_committed_default(self):
        services = compose_services()
        for name in WORKERS:
            environment = services[name].get("environment", {})
            self.assertTrue(KEY in environment, name)
            self.assertTrue(environment[KEY] is None, name)


if __name__ == "__main__":
    unittest.main()
