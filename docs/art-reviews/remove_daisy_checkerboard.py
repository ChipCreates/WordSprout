"""User-authorized removal of the baked neutral checkerboard; preserve color art."""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

root = Path(__file__).resolve().parents[2]
source = root / 'assets/backgrounds/parallax/botanical/daisy-fern-clump-v1.png'
target = source.with_name('daisy-fern-clump-transparent-v2.png')
rgb = np.asarray(Image.open(source).convert('RGB')).astype(np.float32)
spread = rgb.max(axis=2) - rgb.min(axis=2)
# Checkerboard is neutral gray/white, whereas petals retain warm/cool painted
# color. Protect dark foliage and softly isolate colored antialiased edges.
neutral_alpha = np.clip((spread - 3.0) / 15.0, 0.0, 1.0)
bright_weight = np.clip((rgb.min(axis=2) - 115.0) / 30.0, 0.0, 1.0)
alpha = 1.0 - bright_weight * (1.0 - neutral_alpha)
# Remove only background regions connected to the canvas perimeter, preserving
# neutral white highlights enclosed by the painted flower silhouettes.
candidate = alpha < 0.9
labels, count = ndimage.label(candidate)
border_ids = np.unique(np.concatenate([labels[0], labels[-1], labels[:,0], labels[:,-1]]))
border_ids = border_ids[border_ids != 0]
background = np.isin(labels, border_ids)
# Close tiny breaks in painted outlines and recover neutral petal interiors.
foreground = ndimage.binary_closing(~background, iterations=2)
foreground = ndimage.binary_fill_holes(foreground)
yy, xx = np.indices(alpha.shape)
flower_region = np.zeros(alpha.shape, dtype=bool)
for cx, cy, rx, ry in [(505,385,165,130),(805,355,115,100),(850,540,115,105),(1190,535,145,115),(1450,635,85,75),(660,635,115,90),(315,515,125,100),(865,267,45,65)]:
    flower_region |= ((xx-cx)/rx)**2 + ((yy-cy)/ry)**2 < 1
alpha[foreground & flower_region] = 1.0
components, _ = ndimage.label(alpha > 0.05)
sizes = np.bincount(components.ravel())
alpha[(sizes[components] < 100) | (components == 0)] = 0.0
rgba = np.concatenate([rgb, np.round(alpha[..., None] * 255)], axis=2).astype(np.uint8)
rgba[rgba[..., 3] == 0, :3] = 0
Image.fromarray(rgba).save(target)
print(f'{target}: RGBA, {np.sum(rgba[...,3] == 0)} fully transparent pixels')
background = Image.new('RGBA', (rgba.shape[1], rgba.shape[0]), (24, 40, 47, 255))
background.alpha_composite(Image.fromarray(rgba))
background.convert('RGB').save(Path(__file__).with_name('daisy-alpha-dark-preview.png'))
