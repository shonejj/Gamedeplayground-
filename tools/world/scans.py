"""Real surfaces, measured and photographed by Poly Haven (polyhaven.com) and given away under CC0.

    from scans import scan
    s = scan("cliff")      # s.color, s.rough, s.height, s.nx, s.ny: arrays that repeat without seams

The files are fetched once into .tools/scans and checked against the fingerprints below, so every rebuild
starts from the very same photographs. They are not kept in the repository; the finished textures are.
"""
import hashlib
import io
import urllib.request
from collections import namedtuple
from pathlib import Path

import numpy as np
from PIL import Image

HOME = "https://dl.polyhaven.org/file/ph-assets/Textures"
CACHE = Path(__file__).parents[2] / ".tools/scans"
Scan = namedtuple("Scan", "color rough height nx ny")

# Name here: name there, metres across, then the fingerprints of colour, slope, roughness and height.
SCANS = {
    "cliff": ("marble_cliff_06", 8.1,
        "ec48fed2c231b340f536ca492bc342ee", "6634001ef9f32ff3d210cd0fea0bab60",
        "f5ff846256ed94be9d42754302cfa6b7", "367c2f7c4dd7df6a4539a8e7f9f0e601"),
    "slab": ("marble_cliff_05", 20.0,
        "84d207d6f6d8a52c41da48144b951eab", "3a3853fd1f2cdc069957ed215a9a08cc",
        "105bba43b8ddc9a889e41a94ff36f6c9", "37d2dc5682cc393c854021b50f065086"),
    "timber": ("rough_wood", 0.5,
        "92d4b3dd46bab95248f5a7680b7882e7", "ea6bbad7d900eced8179813e8e485a60",
        "ef62954e4ea0e9cd78757ce79e6eeb58", "7f7cce46cd6460e7f6ab3f544b821d62"),
    "wall": ("japanese_stone_wall", 1.9,
        "b4c088dad912242317866f042ccb83ab", "2923a8ec0fe5c0991d8313e4a35a1446",
        "7944f089e4e78185ac708e8743f2b3d1", "fe166b3113d8da6fe051b207874a9e4c"),
    "plate": ("metal_plate_02", 2.0,
        "531b7e067dc537e0b3c7962175e04ffd", "02714bb17f2c62e03dd0f685757d7721",
        "1fa97d5031aa575656a316bfd404ca4d", "1d7b2d6f44083c6ee7a00c3e4f9202eb"),
    "coat": ("green_metal_rust", 1.0,
        "f69d8c507961f0629019652162090917", "3b87d730e991f800ebbb906244380d9d",
        "22cb8ebbd84cd90667a2734114fc4732", "eb5ecd5da1da4af65a87f8f030559ed4"),
    "concrete": ("concrete_wall_006", 2.0,
        "62ac61307a3321ecec26e1abd045f2ab", "e2ca74ee33d9ba56afe0af383a264a2f",
        "660e38696f8c92d1585b17b7cc01cc06", "b699ce5f1344075ff51fb495b01d84e0"),
    "shakes": ("roof_slates_02", 3.0,
        "d7683ac63f6d46159790186f2e19919f", "f70d1e8aa06bcf3ea20d640a9e5f1589",
        "90922aa9a6fe1bd6b6fc59548e476705", "7745b0dddd9331f74b4867d255455865"),
}


def fetch(there, part, kind, mark):
    path = CACHE / f"{there}_{part}_1k.{kind}"
    if not path.exists():
        url = f"{HOME}/{kind}/1k/{there}/{path.name}"
        ask = urllib.request.Request(url, headers={"User-Agent": "game-asset-build"})
        data = urllib.request.urlopen(ask, timeout=120).read()
        CACHE.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
    data = path.read_bytes()
    if hashlib.md5(data).hexdigest() != mark:
        path.unlink()
        raise SystemExit(f"{path.name} is not the file this was made with: try again")
    return Image.open(io.BytesIO(data))


def scan(name, size=1024):
    there, _metres, *marks = SCANS[name]
    parts = zip(("diff", "nor_dx", "rough", "disp"), ("jpg", "jpg", "jpg", "png"), marks)
    color, slope, rough, height = (fetch(there, part, kind, mark) for part, kind, mark in parts)
    if size != color.size[0]:
        color, slope, rough = (i.resize((size, size), Image.LANCZOS) for i in (color, slope, rough))
    height = np.asarray(height, "f4")
    height = height if height.ndim == 2 else height[..., 0]
    height = (height - height.min()) / max(np.ptp(height), 1)
    if size != height.shape[0]:
        height = np.asarray(Image.fromarray(height).resize((size, size), Image.LANCZOS))
    slope = np.asarray(slope.convert("RGB"), "f4") / 255
    grey = np.asarray(rough.convert("L"), "f4") / 255
    return Scan(np.asarray(color.convert("RGB"), "f4") / 255, grey, height, slope[..., 0], slope[..., 1])
