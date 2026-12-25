#!/usr/bin/env python3
"""Restore only the frozen FitRec prefix/Nantes member; reuse existing bytes.

This is acquisition, not scientific acceptance. No other dataset is screened.
FitRec is academic-use-only and must never be redistributed. Existing ULISS
assets are audited by the benchmark and are never downloaded by this command.
"""
import argparse
import ast
import hashlib
import io
import json
from pathlib import Path
import urllib.request
import zipfile
import zlib

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "docs/research/FINAL_DATASET_SELECTION.json"


def read_range(url, start, length, total=None):
    req = urllib.request.Request(url, headers={"Range": f"bytes={start}-{start+length-1}"})
    with urllib.request.urlopen(req, timeout=300) as response:
        content_range = response.headers.get("Content-Range", "")
        if response.status != 206 or not content_range.startswith(f"bytes {start}-{start+length-1}/"):
            raise ValueError("Publisher did not honor exact byte range")
        if total is not None and not content_range.endswith("/"+str(total)):
            raise ValueError("Publisher archive size changed")
        data = response.read(length+1)
    if len(data) != length: raise ValueError("Incomplete or oversized byte range")
    return data


class NantesZip(io.RawIOBase):
    def __init__(self, size): self.size, self.pos = size, 0
    def tell(self): return self.pos
    def seek(self, offset, whence=0):
        self.pos = offset + (self.pos if whence == 1 else self.size if whence == 2 else 0)
        return self.pos
    def read(self, length=-1):
        if length < 0: length = self.size-self.pos
        length = min(length, self.size-self.pos)
        if not length: return b""
        value = read_range("https://zenodo.org/records/12566912/files/Android_GNSS_Dataset_Nantes.zip?download=1",
                           self.pos, length, self.size)
        self.pos += len(value)
        return value


def restore(data_root, *, fitrec_partial=None):
    catalog = json.loads(CATALOG.read_text())["selected_additions"]
    fitrec, nantes = catalog["FITREC"], catalog["TAMPERE_NANTES_2024"]
    for item in (fitrec, nantes):
        asset = item["assets"][0]
        dest = data_root / asset["path"]
        if dest.exists():
            value = dest.read_bytes()
        elif item is fitrec:
            size = fitrec["acquisition"]["prefix_bytes"]
            if fitrec_partial:
                with fitrec_partial.open("rb") as stream: prefix = stream.read(size)
            else:
                prefix = read_range(fitrec["source"], 0, size)
            if hashlib.sha256(prefix).hexdigest() != fitrec["acquisition"]["prefix_sha256"]:
                raise ValueError("FitRec raw prefix differs from frozen bytes")
            # Bounded raw prefix, not an archive whose complete CRC was checked.
            text = zlib.decompressobj(31).decompress(prefix, 128*1024*1024).decode("utf8")
            rows = [ast.literal_eval(line) for line in text.splitlines()[:-1]]
            value = "".join(json.dumps(row, separators=(",", ":"))+"\n"
                            for row in rows if row.get("sport") == "run").encode()
        else:
            with zipfile.ZipFile(NantesZip(nantes["publisher_archive_bytes"])) as archive:
                value = archive.read(nantes["selected_zip_member"])
        if hashlib.sha256(value).hexdigest() != asset["sha256"]:
            raise ValueError("Selected member differs from frozen SHA-256: "+asset["path"])
        if not dest.exists():
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(value)
        print(asset["path"]+": SHA256_VERIFIED_REUSED_OR_RESTORED")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data-root", type=Path, required=True)
    parser.add_argument("--fitrec-partial", type=Path,
                        help="Reuse at least the first 8 MiB already downloaded; no duplicate transfer")
    args = parser.parse_args()
    restore(args.data_root, fitrec_partial=args.fitrec_partial)
