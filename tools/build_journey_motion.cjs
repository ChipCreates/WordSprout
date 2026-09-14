// Initial authoring only. Runtime consumes the saved scenes, not this manifest.
// After editing polygons/tracks in Godot, do not regenerate without preserving edits.
const fs = require('fs');
const path = require('path');
const root = path.resolve(__dirname, '..');
const dir = path.join(root, 'scenes/journey_motion');
fs.mkdirSync(dir, {recursive: true});
const survey = JSON.parse(fs.readFileSync(path.join(__dirname, 'journey-motion-regions.json')));
const size = [7306 / 6, 768];
const fmt = n => Number(n.toFixed(6));
const vector = p => `Vector2(${fmt(p[0])}, ${fmt(p[1])})`;
const packed = points => `PackedVector2Array(${points.flat().map(fmt).join(', ')})`;
function cycle(id, duration) {
  return `[sub_resource type="Animation" id="${id}"]
resource_name = "cycle"
length = ${duration.toFixed(3)}
loop_mode = 1
tracks/0/type = "value"
tracks/0/path = NodePath(".:phase")
tracks/0/interp = 1
tracks/0/loop_wrap = true
tracks/0/keys = {
"times": PackedFloat32Array(0, ${duration.toFixed(3)}),
"transitions": PackedFloat32Array(1, 1),
"update": 0,
"values": [0.0, 1.0]
}
`;
}
const resources = [], nodes = [];
let count = 0;
for (let slice = 1; slice <= 26; slice++) {
  const parent = `Slice${String(slice).padStart(2, '0')}`;
  nodes.push(`[node name="${parent}" type="Node2D" parent="."]
position = ${vector([(slice - 1) * size[0], 0])}
`);
  for (const [kind, category] of ['waterfalls', 'vines', 'clouds'].entries()) {
    for (const [index, region] of (survey[category][slice] || []).entries()) {
      const id = ++count;
      let points = region;
      if (typeof region[0] === 'number') {
        const [l,t,r,b] = region;
        points = [[l,t],[r,t],[r,b],[l,b]];
      }
      points = points.map(p => [p[0]/800*size[0], p[1]/505*size[1]]);
      if (points.length > 32) throw Error(`${parent} mask exceeds 32 points`);
      const name = ['Waterfall', 'HangingVine', 'SkyCloud'][kind] + String(index + 1).padStart(2, '0');
      const p = `${parent}/${name}`;
      const duration = [2.8 + (id % 5)*0.35, 7.0 + (id % 4)*0.65, 34.0 + (id % 3)*5][kind];
      resources.push(`[sub_resource type="ShaderMaterial" id="Material_${id}"]
resource_local_to_scene = true
shader = ExtResource("motion_shader")
shader_parameter/effect_kind = ${kind}
shader_parameter/strength = ${kind === 2 ? '1.0' : '0.85'}
`);
      resources.push(cycle(`Cycle_${id}`, duration));
      resources.push(`[sub_resource type="AnimationLibrary" id="Library_${id}"]
resource_local_to_scene = true
_data = {"cycle": SubResource("Cycle_${id}")}
`);
      nodes.push(`[node name="${name}" type="Node2D" parent="${parent}" groups=["journey_${category}"]]
script = ExtResource("motion_script")
source_art = "res://assets/backgrounds/levels/panorama/Slice-${String(slice).padStart(2,'0')}-1x.png"
effect_kind = ${kind}
strength = ${kind === 2 ? '1.0' : '0.85'}
editor_description = "${category === 'waterfalls' ? 'Downstream water flow' : category === 'vines' ? 'Top-anchored sinusoidal sway' : 'Continuous sky drift'}: edit Surface polygon, exported controls and AnimationPlayer cycle."

[node name="Surface" type="Polygon2D" parent="${p}"]
texture_filter = 2
material = SubResource("Material_${id}")
polygon = ${packed(points)}

[node name="AnimationPlayer" type="AnimationPlayer" parent="${p}"]
libraries = {&"": SubResource("Library_${id}")}
autoplay = "cycle"
`);
    }
  }
}
const header = `[gd_scene load_steps=${4 + count*3} format=3]

[ext_resource type="Script" path="res://scripts/journey_background_motion.gd" id="manager"]
[ext_resource type="Script" path="res://scripts/journey_painted_motion.gd" id="motion_script"]
[ext_resource type="Shader" path="res://shaders/journey_painted_motion.gdshader" id="motion_shader"]

`;
fs.writeFileSync(path.join(dir, 'background_animations.tscn'), header + resources.join('\n') + `
[node name="JourneyBackgroundAnimations" type="Node2D"]
script = ExtResource("manager")
editor_description = "Authored waterfall, vine and cloud masks for all 26 slices. Expand any slice to edit its native animation nodes."

` + nodes.join('\n'));
for (const [kind, name] of ['foliage', 'vine', 'cloud', 'lantern', 'glow', 'crystal'].entries()) {
  const duration = [8, 7.5, 36, 7.4, 9, 10][kind];
  fs.writeFileSync(path.join(dir, name+'_motion.tscn'), `[gd_scene load_steps=4 format=3]

[ext_resource type="Script" path="res://scripts/journey_sprite_motion.gd" id="controls"]

` + cycle('Cycle', duration) + `
[sub_resource type="AnimationLibrary" id="Library"]
resource_local_to_scene = true
_data = {"cycle": SubResource("Cycle")}

[node name="MotionControls" type="Node"]
script = ExtResource("controls")
motion_kind = ${kind}
sway_world = ${kind === 1 ? '7.0' : '3.5'}
editor_description = "The cycle phase drives this sprite's motion. Edit amplitude here and duration/keys on AnimationPlayer."

[node name="AnimationPlayer" type="AnimationPlayer" parent="."]
libraries = {&"": SubResource("Library")}
autoplay = "cycle"
`);
}
console.log(`Saved ${count} independently editable background animation regions and six parallax motion rigs.`);
