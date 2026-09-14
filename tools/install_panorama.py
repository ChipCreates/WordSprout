"""Register the approved panorama and its editable route in the journey scene."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
WIDTH = 7306 / 6
HEIGHT = 768
# Shared boundary elevations, followed by interior points traced from the artwork.
edges = [.49,.62,.63,.49,.64,.66,.67,.60,.83,.64,.62,.80,.62,.64,.68,.43,.50,.65,.60,.44,.34,.62,.44,.40,.45,.45,.49]
interiors = [
 [.49,.58,.64,.63,.65], [.61,.55,.45,.49,.56],
 [.63,.66,.66,.60,.53], [.47,.47,.55,.62,.64],
 [.63,.65,.68,.67,.66], [.66,.66,.66,.65,.66],
 [.66,.65,.62,.60,.59], [.63,.64,.61,.60,.71],
 [.77,.75,.73,.69,.65], [.66,.70,.80,.80,.70],
 [.52,.36,.43,.46,.53], [.58,.43,.42,.48,.57],
 [.65,.70,.71,.70,.66], [.58,.58,.60,.61,.64],
 [.62,.58,.52,.47,.45], [.47,.49,.52,.54,.54],
 [.53,.58,.62,.63,.64], [.61,.57,.49,.50,.56],
 [.60,.61,.58,.52,.47], [.40,.43,.46,.45,.40],
 [.37,.42,.45,.48,.54], [.62,.58,.54,.50,.47],
 [.44,.44,.45,.44,.40], [.41,.43,.46,.50,.53],
 [.45,.50,.52,.55,.53], [.52,.54,.51,.50,.56],
]
paths_dir = ROOT / 'paths/panorama'
paths_dir.mkdir(parents=True, exist_ok=True)
for index, middle in enumerate(interiors):
    points = [(x * WIDTH / 6, y * HEIGHT) for x, y in enumerate([edges[index], *middle, edges[index+1]])]
    if index == 10:
        points = [(x*WIDTH,y*HEIGHT) for x,y in [(0,.62),(.17,.52),(.34,.36),(.50,.50),(.67,.39),(.84,.38),(.94,.34),(.98,.72),(1,.80)]]
    entries = []
    for i, (x, y) in enumerate(points):
        tangent = min(WIDTH/18, (points[min(i+1,len(points)-1)][0]-points[max(0,i-1)][0])/6)
        slope = 0 if i in (0, len(points)-1) else (points[i+1][1]-points[i-1][1])/6
        entries.extend([-tangent, -slope, tangent, slope, x, y])
    packed = ', '.join(f'{v:.6f}' for v in entries)
    (paths_dir / f'slice-{index+1:02}.tres').write_text(
        '[gd_resource type="Curve2D" format=3]\n\n[resource]\nbake_interval = 4.0\n'
        f'_data = {{\n"points": PackedVector2Array({packed})\n}}\npoint_count = {len(points)}\n', encoding='utf-8')

# Subsequent runs refresh authored curves without rewriting runtime customizations.
if 'const REGION_SIZE := JourneyPanorama.SIZE' in (ROOT / 'scripts/levels_view.gd').read_text(encoding='utf-8'):
    print('Updated editable panorama routes.')
    raise SystemExit(0)

file = ROOT / 'scripts/levels_view.gd'
text = file.read_text(encoding='utf-8')
start = text.index('const REGION_SIZE')
end = text.index('const REGION_TINTS')
text = text[:start] + '''const REGION_SIZE := JourneyPanorama.SIZE
const PANEL_OVERLAP := 0.0
const PANEL_STEP := REGION_SIZE.x
const PAN_SPEED := 118.0
const LEVEL_COMPLETE_SEEDS := 50
const PANEL_ART := [
''' + ''.join(f'\t"res://assets/backgrounds/levels/panorama/Slice-{n:02}-1x.png",\n' for n in range(1,27)) + ''']
const PANEL_REGION_INDEX := JourneyPanorama.REGION_INDEX
const SCENERY_CHAPTERS := {
    20: ["The Luminous Beyond", "Follow the glow into a world of living light."],
    21: ["The Luminous Beyond", "Follow the glow into a world of living light."],
    22: ["The Luminous Beyond", "Follow the glow into a world of living light."],
    23: ["The Luminous Beyond", "Follow the glow into a world of living light."],
    24: ["The Returning Dawn", "Every ending holds a new beginning."],
    25: ["The Returning Dawn", "Every ending holds a new beginning."],
}

''' + text[end:]
text = text.replace('var _current_panel_index := -1', 'var _current_panel_index := -1\nvar _last_level := 130\nvar _panel_count := 26')
text = text.replace('_world_width = PANEL_STEP * float(PANEL_ART.size() - 1) + REGION_SIZE.x', '''_last_level = maxi(130, _highest_unlocked + 5)
\tvar loops := int(ceil(float(_last_level) / JourneyPanorama.LEVELS_PER_LOOP))
\t_panel_count = JourneyPanorama.PANEL_COUNT * loops
\t_world_width = PANEL_STEP * _panel_count
\tJourneyPanorama.build_paths(path_authoring, loops)''')
start = text.index('func _build_regions()')
end = text.index('func _build_botanical_layers()', start)
text = text[:start] + '''func _build_regions() -> void:
\t# The approved artwork already contains its terrain and vegetation.
\t# Keep it opaque, uncropped and untinted so adjoining pixels stay registered.
\tfor index in range(_panel_count):
\t\tvar background := Sprite2D.new()
\t\tbackground.centered = false
\t\tbackground.position = Vector2(index * PANEL_STEP, 0)
\t\tregion_layer.add_child(background)
\t\t_region_backgrounds.append(background)

func _refresh_backgrounds() -> void:
\tvar half_view := float(world_viewport.size.x) / camera.zoom.x * 0.5
\tvar first := maxi(0, int(floor((camera.position.x - half_view) / PANEL_STEP)) - 1)
\tvar last := mini(_panel_count - 1, int(floor((camera.position.x + half_view) / PANEL_STEP)) + 1)
\tvar pixel_scale := maxf(1.0, camera.zoom.x * REGION_SIZE.y / 1536.0)
\tfor index in range(_region_backgrounds.size()):
\t\tvar background := _region_backgrounds[index]
\t\tif index < first or index > last:
\t\t\tbackground.texture = null
\t\t\tcontinue
\t\tvar selected_path := JourneyArtResolution.select_path(JourneyPanorama.art_path(index), pixel_scale)
\t\tif background.texture != null and background.texture.resource_path == selected_path:
\t\t\tcontinue
\t\tbackground.texture = load(selected_path) as Texture2D
\t\tif background.texture != null:
\t\t\tbackground.scale = REGION_SIZE / Vector2(background.texture.get_size())

''' + text[end:]
text = text.replace('JourneyPathLayout.sample_levels(path_authoring.get_children())', 'JourneyPanorama.sample_levels(path_authoring.get_children(), _last_level)')
text = text.replace('for level in range(1, 101):', 'for level in range(1, _last_level + 1):')
text = text.replace('route_layer.add_child(route_shadow)', 'route_shadow.visible = false\n\troute_layer.add_child(route_shadow)')
text = text.replace('route_layer.add_child(route)', 'route.visible = false\n\troute_layer.add_child(route)')
start = text.index('\tfor index in range(_region_backgrounds.size()):', text.index('func _on_resized()'))
end = text.index('\t_clamp_camera()', start)
text = text[:start] + '\t_refresh_backgrounds()\n' + text[end:]
text = text.replace('\tvar center := camera.get_screen_center_position()', '\t_refresh_backgrounds()\n\tvar center := camera.get_screen_center_position()')
text = text.replace('clampi(int(floor((camera.position.x + PANEL_OVERLAP * 0.5) / PANEL_STEP)), 0, PANEL_REGION_INDEX.size() - 1)', 'posmod(clampi(int(floor(camera.position.x / PANEL_STEP)), 0, _panel_count - 1), JourneyPanorama.PANEL_COUNT)')
file.write_text(text, encoding='utf-8')

# Runtime paths come from the same editable resources as the authoring scene.
scene = ROOT / 'scenes/levels_view.tscn'
text = scene.read_text(encoding='utf-8')
text = re.sub(r'^\[ext_resource type="Curve2D".*\n', '', text, flags=re.M)
text = re.sub(r'\[node name="P\d+[^\n]+type="Path2D"[^\n]*\]\n.*?(?=\[node)', '', text, flags=re.S)
text = re.sub(r'load_steps=\d+', 'load_steps=2', text, count=1)
scene.write_text(text, encoding='utf-8')

authoring = ['[gd_scene load_steps=54 format=3]', '', '[ext_resource type="Script" path="res://scripts/journey_authoring_preview.gd" id="preview"]']
for n in range(1,27):
    authoring += [f'[ext_resource type="Texture2D" path="res://assets/backgrounds/levels/panorama/Slice-{n:02}-1x.png" id="art{n}"]', f'[ext_resource type="Curve2D" path="res://paths/panorama/slice-{n:02}.tres" id="curve{n}"]']
authoring += ['', '[node name="JourneyPanoramaEditor" type="Node2D"]', '', '[node name="Artwork" type="Node2D" parent="."]']
for n in range(1,27):
    authoring += ['', f'[node name="Slice{n:02}" type="Sprite2D" parent="Artwork"]', f'position = Vector2({(n-1)*WIDTH:.6f}, 0)', 'scale = Vector2(0.500068, 0.5)', 'centered = false', f'texture = ExtResource("art{n}")']
authoring += ['', '[node name="Paths" type="Node2D" parent="."]']
for n in range(1,27):
    authoring += ['', f'[node name="Slice{n:02}" type="Path2D" parent="Paths"]', f'position = Vector2({(n-1)*WIDTH:.6f}, 0)', f'curve = ExtResource("curve{n}")']
authoring += ['', '[node name="Preview" type="Node2D" parent="."]', 'script = ExtResource("preview")', 'show_route = false']
(ROOT / 'scenes/journey_panorama_editor.tscn').write_text('\n'.join(authoring)+'\n', encoding='utf-8')
print('Registered 26 panorama panels, editable routes and resolution selection.')
