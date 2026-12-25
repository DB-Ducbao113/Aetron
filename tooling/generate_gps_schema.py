#!/usr/bin/env python3
"""Regenerate GPS Isar bindings, preserving native IDs and existing web stubs."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
TARGET = 'lib/features/workout/data/local/schema/local_gps_point.g.dart'


def main():
    generated = subprocess.check_output(
        ['git', 'ls-files', 'lib/**/*.g.dart', 'lib/**/*.freezed.dart'],
        cwd=ROOT, text=True,
    ).splitlines()
    backups = {name: (ROOT / name).read_bytes() for name in generated}
    try:
        subprocess.run([
            'dart', 'run', 'build_runner', 'build',
            f'--build-filter={TARGET}', '--delete-conflicting-outputs',
        ], cwd=ROOT, check=True)
    except BaseException:
        (ROOT / TARGET).write_bytes(backups[TARGET])
        raise
    finally:
        # A fresh build_runner cache removes conflicting outputs even outside
        # its build filter. Preserve those unrelated generated files verbatim.
        for name, content in backups.items():
            if name != TARGET:
                (ROOT / name).write_bytes(content)

    path = ROOT / TARGET
    source = path.read_text()
    # Isar 3 generates int64 literals that dart2js cannot represent. Retain the
    # existing browser placeholders without truncating the native database IDs.
    for native_id, web_id in [(3435071770331508665, 2), (6949518585047923839, 1)]:
        marker = f'id: {native_id},'
        high, low = divmod(native_id, 1 << 32)
        if marker not in source and f'({high} * 0x100000000 + {low})' in source:
            continue  # Cached, already postprocessed output.
        if source.count(marker) != 1:
            raise ValueError(f'Unexpected generated Isar ID: {native_id}')
        source = source.replace(marker, (
            "id: const bool.fromEnvironment('dart.library.js_interop')\n"
            f'      ? {web_id}\n      : ({high} * 0x100000000 + {low}),'
        ))
    path.write_text(source)
    subprocess.run(['dart', 'format', TARGET], cwd=ROOT, check=True)


if __name__ == '__main__':
    main()
