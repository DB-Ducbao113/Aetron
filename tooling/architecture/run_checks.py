"""Rebuild source evidence and check boundaries using the installed Flutter SDK."""
import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
from urllib.parse import unquote, urlparse


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--flutter', default=shutil.which('flutter'))
    parser.add_argument('--output', type=Path, default=Path('build/architecture-audit'))
    args = parser.parse_args()
    if not args.flutter:
        parser.error('flutter is not on PATH; pass --flutter /path/to/flutter')
    root = Path(__file__).resolve().parents[2]
    flutter = Path(args.flutter).resolve()
    package_config = flutter.parents[1] / 'packages/flutter_tools/.dart_tool/package_config.json'
    packages = json.loads(package_config.read_text())['packages']
    analyzer = next(p for p in packages if p['name'] == 'analyzer')
    uri = urlparse(analyzer['rootUri'])
    analyzer_root = Path(unquote(uri.path)) if uri.scheme == 'file' else package_config.parent / unquote(analyzer['rootUri'])
    version = re.search(r'^version:\s*(\S+)', (analyzer_root / 'pubspec.yaml').read_text(), re.MULTILINE).group(1)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    with (output / 'source_inventory.json').open('w') as stream:
        subprocess.run([str(flutter.with_name('dart')), f'--packages={package_config}', 'tooling/architecture/source_inventory.dart', version], cwd=root, stdout=stream, check=True)
    subprocess.run(['python3', 'tooling/architecture/check_boundaries.py', str(output / 'source_inventory.json'), '--output', str(output)], cwd=root, check=True)
    subprocess.run(['python3', 'tooling/architecture/check_record_state_ownership.py'], cwd=root, check=True)
    subprocess.run(['python3', '-m', 'unittest', 'discover', '-s', 'tooling/architecture', '-p', 'test_*.py', '-v'], cwd=root, check=True)


if __name__ == '__main__':
    main()
