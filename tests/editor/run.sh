#!/bin/sh
# Usage: GODOT=<godot 4.7.2> [OUT=dir] sh tests/editor/run.sh
# Opens a real editor on a new project and drives the Cardboard XR panel.
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
W=$(mktemp -d)
mkdir -p "$W/addons/driver"
cp -r "$ROOT/addons/cardboard" "$W/addons/"
cp "$ROOT/tests/editor/driver.gd" "$W/addons/driver/"
printf '[plugin]\nname="driver"\ndescription=""\nauthor=""\nversion="1"\nscript="driver.gd"\n' > "$W/addons/driver/plugin.cfg"
cat > "$W/project.godot" <<'P'
config_version=5
[application]
config/name="PanelTest"
[editor_plugins]
enabled=PackedStringArray("res://addons/cardboard/plugin.cfg", "res://addons/driver/plugin.cfg")
P
cat > "$W/two.tscn" <<'S'
[gd_scene format=3]
[node name="World" type="Node3D"]
[node name="First" type="Camera3D" parent="."]
[node name="Holder" type="Node3D" parent="."]
[node name="Second" type="Camera3D" parent="Holder"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 1, 2, 3)
fov = 60.0
far = 500.0
S
printf '[gd_scene format=3]\n[node name="Empty" type="Node3D"]\n' > "$W/empty.tscn"
# A first editor pass writes the autoload and imports the icons, so that
# nothing reloads the scripts while the driver is running.
sed -i "s|, \"res://addons/driver/plugin.cfg\"||" "$W/project.godot"
timeout 100 "$GODOT" --headless --editor --quit --path "$W" >/dev/null 2>&1
sed -i "s|^enabled=PackedStringArray(\"res://addons/cardboard/plugin.cfg\"|&, \"res://addons/driver/plugin.cfg\"|" "$W/project.godot"
xvfb-run -a -s "-screen 0 1600x900x24" timeout 200 "$GODOT" --editor --path "$W" \
  --rendering-driver opengl3 --rendering-method gl_compatibility --audio-driver Dummy \
  --resolution 1600x900 --position 0,0 > "$W/log.txt" 2>&1
echo "godot exit $?"
grep -E "^(PASS|FAIL|RESULT)|SCRIPT|cardboard/editor|driver" "$W/log.txt"
[ -n "$OUT" ] && cp "$W/log.txt" "$OUT/"
if [ -n "$OUT" ]; then cp "$W"/*.png "$W"/*.tscn "$W"/project.godot "$W"/export_presets.cfg "$OUT/"; fi
grep -q "^RESULT failures=0" "$W/log.txt"
