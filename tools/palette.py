"""Shared game palette. Every generated sprite and texture uses only these colours."""

PALETTE = {
    "ink": "1a1626", "night": "2b2540", "plum": "4a3560", "mauve": "7a5478",
    "wine": "6e2438", "red": "b8383f", "coral": "e8705a", "peach": "f6b48a",
    "skin": "f2c9a0", "cream": "fbeccb", "gold": "f0b541", "amber": "c97a2b",
    "bark": "5a3a2e", "clay": "8a5a3c", "sand": "c79a63", "moss": "2f4a3a",
    "leaf": "4a7a45", "lime": "86b04e", "teal": "2a6670", "sky": "4fa3b8",
    "ice": "a9dfe0", "slate": "464a63", "stone": "757a92", "fog": "b0b5c4",
}


def rgb(name: str) -> tuple[int, int, int]:
    h = PALETTE[name]
    return tuple(int(h[i : i + 2], 16) for i in (0, 2, 4))
