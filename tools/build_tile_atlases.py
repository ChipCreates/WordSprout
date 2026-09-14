"""Pack generated 6x5 letter sheets into aligned 1x/2x/3x game atlases."""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[1]


def bands(projection, threshold):
    positions = np.flatnonzero(projection > threshold)
    groups = np.split(positions, np.flatnonzero(np.diff(positions) > 1) + 1)
    return [(int(g[0]), int(g[-1]) + 1) for g in groups if len(g) > 12]


def pack(source, destination):
    image = Image.open(source).convert("RGBA")
    alpha = np.asarray(image)[:, :, 3]
    columns = bands((alpha > 200).sum(axis=0), image.height * 0.20)
    rows = bands((alpha > 200).sum(axis=1), image.width * 0.20)
    if len(columns) != 6 or len(rows) != 5:
        raise ValueError(f"Inspect atlas alignment: {source}: {columns}, {rows}")
    destination.mkdir(parents=True, exist_ok=True)
    for tier in (1, 2, 3):
        cell = 96 * tier
        atlas = Image.new("RGBA", (cell * 6, cell * 5))
        for row, (top, bottom) in enumerate(rows):
            for col, (left, right) in enumerate(columns):
                # Crop each sprite independently; a square crop can include
                # neighboring rows when a generated sheet has narrow gutters.
                sprite = image.crop((left - 4, top - 4, right + 4, bottom + 4))
                sprite = ImageOps.contain(sprite, (cell - 4 * tier, cell - 4 * tier), Image.Resampling.LANCZOS)
                atlas.paste(sprite, (col * cell + (cell - sprite.width) // 2,
                                     row * cell + (cell - sprite.height) // 2))
        atlas.save(destination / f"letters-{tier}x.png")


if __name__ == "__main__":
    manifest = json.loads((ROOT / "assets/tiles/art-manifest.json").read_text())
    for region, entry in manifest.items():
        pack(ROOT / entry["source"], ROOT / "assets/tiles" / region)
        print(f"{region}: packed 1x, 2x, 3x")
