#!/usr/bin/env python3
"""Makes the browser version start sooner. Its package gets tiny copies of the big surface pictures; the
real ones become files of their own, which the page fetches while the game already gets ready.

    web_split.py build/web build/web_pictures

Before it, tools/web_pictures.gd made the copies and Godot imported them. See tools/export.sh."""

import hashlib
import json
import re
import struct
import sys
from pathlib import Path

HEADER = 112  # bytes before the first file, as in Godot's own packages
ALIGN = 32
#: Only needed before the page shows the game, or by other systems.
LEAVE_OUT = (
    "mountain/ui/app_icon.png",
    "mountain/ui/opening_start.png",
    "mountain/ui/opening.json",
    "mountain/web/opening_night.webp",
    "mountain/web/opening_dawn.webp",
    "mountain/web/farewell.js",
    "mountain/web/page.html",
    "mountain/web/music.m4a",
)


def read_package(path):
    data = path.read_bytes()
    magic, version, *engine = struct.unpack_from("<4s4I", data)
    flags, base, directory = struct.unpack_from("<IQQ", data, 20)
    assert magic == b"GDPC" and version in (3, 4) and flags == 2, "Godot packs differently now"
    count, at = struct.unpack_from("<I", data, directory)[0], directory + 4
    files = {}
    for _ in range(count):
        size = struct.unpack_from("<I", data, at)[0]
        name = data[at + 4 : at + 4 + size].rstrip(b"\0").decode()
        at += 4 + size
        begin, length = struct.unpack_from("<QQ", data, at)
        at += 16 + 16 + 4
        files[name] = data[base + begin : base + begin + length]
    return (version, *engine), files


def write_package(path, version, files):
    body, table = bytearray(), bytearray(struct.pack("<I", len(files)))
    for name, data in files.items():
        body += bytes(-len(body) % ALIGN)
        text = name.encode()
        text += bytes(-len(text) % 4)
        table += struct.pack("<I", len(text)) + text + struct.pack("<QQ", len(body), len(data))
        table += hashlib.md5(data).digest() + struct.pack("<I", 0)
        body += data
    head = struct.pack("<4s4IIQQ", b"GDPC", *version, 2, HEADER, HEADER + len(body))
    path.write_bytes(head.ljust(HEADER, b"\0") + body + table)


def main():
    web, small = Path(sys.argv[1]), Path(sys.argv[2])
    version, files = read_package(web / "index.pck")
    before = sum(map(len, files.values()))
    for name in LEAVE_OUT:
        for found in [f for f in files if f == name or f"/{Path(name).name}-" in f]:
            files.pop(found)
    folder = web / "pictures"
    folder.mkdir()

    def put(name, data):
        """The name changes with the content, so a browser keeps what stays the same in a new version."""
        file = f"{name}-{hashlib.sha256(data).hexdigest()[:10]}.bin"
        (folder / file).write_bytes(data)
        return [file, len(data)]

    page_list = []
    for path, made in json.loads((small / "list.json").read_text()).items():
        where = f".godot/imported/{made['import']}"
        if where not in files:
            continue  # belongs to something that is not in the browser version
        sizes = {"full": put(Path(path).stem, files[where])}
        for size in ("light", "tiny"):
            if size in made:
                data = next((small / ".godot/imported").glob(f"{made[size]}-*.ctex*")).read_bytes()
                if size == "tiny":
                    files[where] = data
                else:
                    sizes[size] = put(Path(made[size]).stem, data)
        page_list.append({"path": path, **sizes})
    write_package(web / "index.pck", version, files)
    size = (web / "index.pck").stat().st_size
    page = web / "index.html"
    text = page.read_text().replace('"PICTURE_LIST"', json.dumps(page_list))
    opening = json.loads(Path("game/mountain/ui/opening.json").read_text())
    text = text.replace('"OPENING_LINE"', json.dumps(opening["line"], separators=(",", ":")))
    text = text.replace("OPENING_SMALL", opening["small"])
    page.write_text(re.sub(r'"index\.pck":\s*\d+', f'"index.pck":{size}', text))
    phone = sum((p.get("light") or p["full"])[1] for p in page_list)
    print(
        f"package {before / 1e6:.1f} MB -> {sum(map(len, files.values())) / 1e6:.1f} MB, then pictures: "
        f"{phone / 1e6:.1f} MB for phones, {sum(p['full'][1] for p in page_list) / 1e6:.1f} MB for computers"
    )


if __name__ == "__main__":
    main()
