#!/bin/sh
# Usage: GODOT=<godot 4.7.2> LIB=<host libgodot_cardboard.so> sh tests/host/run.sh
set -e
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
W=$(mktemp -d)
mkdir -p "$W/addons" "$W/.godot"
cp -r "$ROOT/addons/cardboard" "$W/addons/"
cp "$ROOT/tests/host/render_test.gd" "$W/"
cp "$LIB" "$W/addons/cardboard/bin/libgodot_cardboard.so"
echo 'linux.x86_64="res://addons/cardboard/bin/libgodot_cardboard.so"' >> "$W/addons/cardboard/cardboard.gdextension"
echo 'res://addons/cardboard/cardboard.gdextension' > "$W/.godot/extension_list.cfg"
cat > "$W/project.godot" <<'P'
config_version=5
[application]
run/main_scene="res://main.tscn"
[display]
window/size/viewport_width=1600
window/size/viewport_height=900
[rendering]
renderer/rendering_method="gl_compatibility"
[xr]
shaders/enabled=true
P
printf '[gd_scene format=3]\n[ext_resource type="Script" path="res://render_test.gd" id="1"]\n[node name="T" type="Node3D"]\nscript = ExtResource("1")\n' > "$W/main.tscn"
"$GODOT" --headless --path "$W" --editor --quit >/dev/null 2>&1 || true
code=0
xvfb-run -a -s "-screen 0 1600x900x24" timeout 400 "$GODOT" --path "$W" --rendering-driver opengl3_es --audio-driver Dummy || code=$?
[ -n "$OUT" ] && cp -r "$W/out/." "$OUT/"
exit $code
