"""Enforce one StateNotifier publication point across Record modules.

This gate protects the standalone Record feature boundaries and prevents
untracked StateNotifier.state writes or a return to Dart part mixins.
"""
from pathlib import Path
import re


RECORD = Path("lib/features/workout/presentation/screens/record")
DIRECT_WRITE = re.compile(r"(?<![_\w])(?:(?:this|super)\.)?state\s*=")
PART_DIRECTIVE = re.compile(r"(?m)^\s*part\s+['\"]record_")
COMMIT = "void _commitSessionState(WorkoutSessionState next) => state = next;"
DEPRECATED_NOTIFIER_STATE = (
    "_lastAcceptedPositionTime",
    "_stationaryDistanceFixAt",
    "_distanceAnchorPoint",
    "_shouldResetGpsAnchorOnResume",
    "_isRecoveringGpsStream",
    "_lastRecoveryAttemptTime",
    "_lastGpsEventTime",
    "_rawGpsPositions",
    "_rawPositionSequence",
    "_streamingPreprocessor",
    "_lastSessionSteps",
    "_lastObservedActiveSensorSteps",
    "_pausedStepsOffset",
    "_lastOakActivityAt",
    "_oakQuietSince",
    "_speedSamples",
    "_lastStepTime",
    "_lastMotionCapture",
    "_resumedAt",
    "_stepSource",
    "_hasNativeDistanceSupport",
)


def violations(provider: str, parts: dict[str, str]) -> list[str]:
    findings = []
    if provider.count(COMMIT) != 1 or len(DIRECT_WRITE.findall(provider)) != 1:
        findings.append("Record state must have exactly one central commit")
    if PART_DIRECTIVE.search(provider):
        findings.append("Record notifier must not restore Dart part extensions")
    for field in DEPRECATED_NOTIFIER_STATE:
        if re.search(r"\b" + re.escape(field) + r"\b", provider):
            findings.append(f"Deprecated shared runtime state in notifier: {field}")
    for name, source in parts.items():
        if name.startswith("record_") and name.endswith("_part.dart"):
            findings.append(f"Legacy Record part must be extracted: {name}")
        if DIRECT_WRITE.search(source):
            findings.append(f"Direct StateNotifier.state write in {name}")
        if "extends StateNotifier" in source:
            findings.append(f"Processor creates another StateNotifier in {name}")
        # Both producers may ask for canonical metres; neither may update the
        # other producer's credited counter. The shared reducer owns projection.
        if name in ("record_gps_processing_part.dart", "record_gps_feature.dart") and re.search(
            r"\bstepDistanceMeters\s*:", source
        ):
            findings.append("GPS processor writes motion-owned distance")
        if name in ("record_motion_processing_part.dart", "record_motion_feature.dart") and re.search(
            r"\bgpsDistanceMeters\s*:", source
        ):
            findings.append("Motion processor writes GPS-owned distance")
    return findings


def run(root: Path) -> list[str]:
    folder = root / RECORD
    provider = (folder / "record_providers.dart").read_text()
    modules = [*folder.glob("record_*_part.dart"), *folder.glob("record_*_feature.dart")]
    parts = {p.name: p.read_text() for p in modules}
    return violations(provider, parts)


if __name__ == "__main__":
    issues = run(Path(__file__).resolve().parents[2])
    if issues:
        raise SystemExit("\n".join(issues))
    print("Record publication ownership: PASS")
