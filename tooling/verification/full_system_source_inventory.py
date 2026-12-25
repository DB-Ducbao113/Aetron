"""Read-only static source inventory for Aetron's field-readiness audit.

This is a file-level and SQL-definition inventory, not a manual-review verdict.
Run at the product root:
  python3 tooling/verification/full_system_source_inventory.py
"""

import hashlib
import json
from pathlib import Path
import re
import subprocess


def paths(items):
    return [str(p) for p in sorted(items)]


def main():
    root = Path.cwd()
    lib = root / 'lib'
    dart = [
        p for p in lib.rglob('*.dart')
        if not p.name.endswith(('.g.dart', '.freezed.dart'))
    ]
    migrations = sorted((root / 'backend/supabase/migrations').glob('*.sql'))
    functions = sorted((root / 'backend/supabase/functions').glob('*/index.ts'))
    sql_files = migrations + [root / 'backend/database/schema.sql']
    rpc_pattern = re.compile(
        r'(?im)\bCREATE\s+(?:OR\s+REPLACE\s+)?FUNCTION\s+'
        r'(?:IF\s+NOT\s+EXISTS\s+)?'
        r'((?:"?[a-z_][a-z0-9_]*"?\.)?"?[a-z_][a-z0-9_]*"?)\s*\('
    )
    rpcs = []
    for file in sql_files:
        if not file.exists():
            continue
        data = file.read_text(errors='replace')
        for match in rpc_pattern.finditer(data):
            rpcs.append({
                'name': match.group(1),
                'path': str(file.relative_to(root)),
                'line': data.count('\n', 0, match.start()) + 1,
            })

    def rel(parts):
        return paths(p.relative_to(root) for p in parts)

    items = {
        'handwritten_production_dart_files': rel(dart),
        'screens': rel(p for p in dart if '/screens/' in p.as_posix()),
        'widgets': rel(p for p in dart if '/widgets/' in p.as_posix()),
        'providers': rel(p for p in dart if 'provider' in p.name),
        'services': rel(p for p in dart if 'service' in p.name),
        'repositories': rel(p for p in dart if 'repository' in p.name),
        'scientific_service_sources': rel(
            p for p in dart if '/workout/domain/services/' in p.as_posix()
        ),
        'native_ios': rel(
            p for p in (root/'ios').rglob('*.swift')
            if '/Pods/' not in p.as_posix() and '/build/' not in p.as_posix()
        ),
        'native_android': rel(
            p for p in (root/'android/app/src/main').rglob('*')
            if p.suffix in ('.kt', '.java')
        ),
        'database_migrations': rel(migrations),
        'database_function_definitions': rpcs,
        'edge_entrypoints': rel(functions),
        'flutter_unit_widget_tests': rel((root/'test').rglob('*test.dart')),
        'flutter_integration_tests': rel(
            (root/'integration_test').rglob('*test.dart')
        ),
    }
    data = {
        'scope': 'Static discovery only, excludes generated Dart and runtime dynamic calls; not a manual-review or execution claim',
        'source_revision': subprocess.check_output(
            ['git', 'rev-parse', 'HEAD'], text=True
        ).strip(),
        'counts': {key: len(value) for key, value in items.items()},
        'items': items,
    }
    out = root/'docs/integration/FULL_SYSTEM_SOURCE_INVENTORY.json'
    out.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n')
    print(json.dumps({
        'counts': data['counts'],
        'inventory_sha256': hashlib.sha256(out.read_bytes()).hexdigest(),
    }))


if __name__ == '__main__':
    main()
