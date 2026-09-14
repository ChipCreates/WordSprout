"""Build resolution tiers from the approved, plain puzzle background masters."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]

for master in (ROOT / "assets/backgrounds/puzzles").glob("*/source.png"):
    image = Image.open(master).convert("RGB")
    for tier in (1, 2, 3):
        image.resize((512 * tier, 512 * tier), Image.Resampling.LANCZOS).save(
            master.parent / f"background-{tier}x.png"
        )
    print(f"{master.parent.name}: background 1x, 2x, 3x")
