"""Open the official SHL ZIPs from local downloads or HTTP byte ranges."""

from contextlib import contextmanager
import io
from pathlib import Path
from urllib.request import Request, urlopen
from zipfile import ZipFile

BASE = "http://www.shl-dataset.org/wp-content/uploads/"
PREVIEW = [
    (f"release_SHLDataset_preview_v1/SHLDataset_preview_v1_part{part}.zip", size)
    for part, size in enumerate((2897265364, 2498178215, 2281498329), 1)
]
COMPLETE = [
    (f"SHLDataset_User1Hips_v2/SHLDataset_User1Hips_v2.zip.{part:03d}", size)
    for part, size in enumerate((4294967296,) * 4 + (2824473933,), 1)
]
RELEASES = {f"preview-{i}": [p] for i, p in enumerate(PREVIEW, 1)}
RELEASES["complete-hips"] = COMPLETE


class Segments(io.RawIOBase):
    """Expose one seekable ZIP stream over the publisher's archive parts."""

    def __init__(self, parts, directory):
        self.parts = parts
        self.directory = directory
        self.offset = 0
        self.length = sum(size for _, size in parts)

    def readable(self):
        return True

    def seekable(self):
        return True

    def tell(self):
        return self.offset

    def seek(self, offset, whence=io.SEEK_SET):
        self.offset = {
            io.SEEK_SET: 0, io.SEEK_CUR: self.offset, io.SEEK_END: self.length,
        }[whence] + offset
        if self.offset < 0:
            raise OSError("Negative ZIP offset")
        return self.offset

    def read(self, length=-1):
        available = max(0, self.length - self.offset)
        remaining = available if length < 0 else min(length, available)
        data = bytearray()
        start = 0
        for name, size in self.parts:
            offset = max(0, self.offset - start)
            start += size
            if offset >= size or not remaining:
                continue
            count = min(remaining, size - offset)
            local = self.directory / Path(name).name
            chunk = b""
            if local.is_file() and local.stat().st_size >= offset + count:
                with local.open("rb") as stream:
                    stream.seek(offset)
                    chunk = stream.read(count)
            if len(chunk) != count:
                end = offset + count - 1
                request = Request(BASE + name, headers={"Range": f"bytes={offset}-{end}"})
                with urlopen(request, timeout=30) as response:
                    expected = f"bytes {offset}-{end}/{size}"
                    if response.status != 206 or response.headers["Content-Range"] != expected:
                        raise OSError(f"Unexpected SHL range for {name}: {response.status}")
                    chunk = response.read(count)
            if len(chunk) != count:
                raise OSError(f"Truncated SHL archive segment: {name}")
            data.extend(chunk)
            remaining -= count
            self.offset += count
        return bytes(data)

    def readinto(self, buffer):
        chunk = self.read(len(buffer))
        buffer[:len(chunk)] = chunk
        return len(chunk)


@contextmanager
def archive(release, directory):
    with io.BufferedReader(Segments(RELEASES[release], directory), 64 * 1024) as stream:
        with ZipFile(stream) as zipped:
            yield zipped
