"""Fetch and verify only the registered CiTIUS study files."""

import argparse
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha1, sha256
import json
from pathlib import Path
from urllib.parse import urlencode
from urllib.request import urlopen

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('output', type=Path)
parser.add_argument('registration', type=Path)
args = parser.parse_args()
ROOT = args.output
PROJECT = 'https://gitlab.citius.gal/api/v4/projects/1369/repository'
registration = json.loads(args.registration.read_text())
pin = registration['pinned_git_commit']
protected = registration['splits']['protected_z3']
folders = {'DATA/' + name for name in protected['recordings']}
roles = {'main_ACC', 'GT', 'GTBinary', 'leftFoot_GT', 'rightFoot_GT', 'leftFoot_ACC', 'rightFoot_ACC'}
assets = []
for page in range(1, 101):
    query = urlencode({'ref': pin, 'path': 'DATA', 'recursive': 'true', 'per_page': 100, 'page': page})
    with urlopen(f'{PROJECT}/tree?{query}', timeout=20) as response:
        entries = json.load(response)
    for entry in entries:
        path = Path(entry['path'])
        if entry['type'] == 'blob' and str(path.parent) in folders:
            assets.append(entry)
    if len(entries) < 100:
        break
assert len(assets) == protected['file_count']
verified = sha256(json.dumps(sorted((r['path'],r['id']) for r in assets),separators=(',',':')).encode()).hexdigest()
assert verified == '02c371165882c8c53a3cb3e0b2c255e172cbce50fd58edb372c16b399a760641'
assets = [r for r in assets if Path(r['path']).stem.split('@')[-1] in roles]
def download(entry):
    out = ROOT / entry['path']
    out.parent.mkdir(parents=True, exist_ok=True)
    blob = entry['id']
    if out.is_file():
        source = out.read_bytes()
    else:
        for attempt in range(3):
            try:
                with urlopen(f'{PROJECT}/blobs/{blob}/raw', timeout=45) as response:
                    source = response.read()
                break
            except OSError:
                if attempt == 2:
                    raise
    assert sha1(f'blob {len(source)}\0'.encode() + source).hexdigest() == blob, entry['path']
    if not out.is_file():
        out.write_bytes(source)
    return {'path':entry['path'], 'blob':blob, 'sha256':sha256(source).hexdigest(), 'bytes':len(source)}
with ThreadPoolExecutor(max_workers=8) as executor:
    downloads = sorted(executor.map(download, assets),key=lambda row:row['path'])
(ROOT / 'source-assets.json').write_text(json.dumps({'sha':pin,'tree_sha256':verified,'files':downloads},indent=2)+'\n')
print('Git blobs verified', len(downloads), 'bytes', sum(r['bytes'] for r in downloads))
