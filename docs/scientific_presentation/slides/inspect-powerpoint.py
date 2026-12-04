"""Render each slide through Quick Look using temporary first-slide copies."""
import argparse
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory
from xml.etree import ElementTree
from zipfile import ZipFile


def inspect(deck: Path, out: Path) -> int:
    out.mkdir(parents=True, exist_ok=True)
    with ZipFile(deck) as archive, TemporaryDirectory(prefix="aetron-deck-") as scratch:
        assert archive.testzip() is None
        index = archive.read("ppt/presentation.xml")
        match = re.search(rb"<p:sldIdLst>(.*?)</p:sldIdLst>", index)
        if match is None:
            raise ValueError("Presentation has no slide list")
        slide_ids = re.findall(rb"<p:sldId [^>]*/>", match.group(1))
        assert len(slide_ids) == 30
        copies = []
        for i, selection in enumerate(slide_ids, 1):
            content = archive.read(f"ppt/slides/slide{i}.xml")
            assert b"<p:sp>" in content
            notes = archive.read(f"ppt/notesSlides/notesSlide{i}.xml")
            assert "Thông điệp" in "".join(ElementTree.fromstring(notes).itertext())
            variant = Path(scratch) / f"slide-{i:02}.pptx"
            copies.append(str(variant))
            with ZipFile(variant, "w") as output:
                for entry in archive.infolist():
                    if entry.filename == "ppt/presentation.xml":
                        data = index[:match.start(1)] + selection + b"".join(
                            candidate for candidate in slide_ids if candidate != selection
                        ) + index[match.end(1):]
                    else:
                        data = archive.read(entry.filename)
                    output.writestr(entry, data)
        subprocess.run(
            ["qlmanage", "-t", "-s", "1280", "-o", str(out), *copies],
            check=True,
            stdout=subprocess.DEVNULL,
        )
    assert all((out / f"slide-{i:02}.pptx.png").is_file() for i in range(1, 31))
    return len(slide_ids)


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("out", type=Path)
    args = cli.parse_args()
    file = Path(__file__).with_name("Aetron_Scientific_Research_Evaluation_EN.pptx")
    print(f"Rendered {inspect(file, args.out.resolve())} Quick Look previews from PowerPoint slide XML.")
