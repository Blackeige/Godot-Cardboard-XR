#!/bin/bash
# Uses the published addon zip in a brand new Godot project, following
# documentation/INSTALLATION.md, and exports a debug and a release APK.
# Needs: GODOT, ANDROID_HOME, export templates, editor settings, keystores.
set -e
ZIP=$(realpath "$1")
W=$(mktemp -d)
cd "$W"
unzip -q "$ZIP"
for f in plugin.cfg plugin.gd cardboard.gd export_plugin.gd cardboard.gdextension icons/close.png icons/settings.png \
  bin/debug/libgodot_cardboard.so bin/release/libgodot_cardboard.so \
  bin/godot-cardboard-debug.aar bin/godot-cardboard-release.aar \
  LICENSE THIRD_PARTY.md README.md documentation/INSTALLATION.md documentation/API.md \
  documentation/RAPPORT_TESTS.md documentation/RAPPORT_COMPILATION.md documentation/NOTES_DE_VERSION.md; do
  test -s "addons/cardboard/$f" || { echo "missing in zip: $f"; exit 1; }
done
echo "CHECK zip content: OK"

cat > project.godot <<'P'
config_version=5
[application]
config/name="Reuse"
run/main_scene="res://main.tscn"
[autoload]
Cardboard="*res://addons/cardboard/cardboard.gd"
[display]
window/handheld/orientation=0
[editor_plugins]
enabled=PackedStringArray("res://addons/cardboard/plugin.cfg")
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/vram_compression/import_etc2_astc=true
[xr]
shaders/enabled=true
P
cat > main.gd <<'G'
extends Node3D

func _ready() -> void:
	var player := Node3D.new()
	add_child(player)
	Cardboard.origin_target = player
	Cardboard.enter_vr()
G
printf '[gd_scene format=3]\n[ext_resource type="Script" path="res://main.gd" id="1"]\n[node name="Main" type="Node3D"]\nscript = ExtResource("1")\n' > main.tscn
cat > export_presets.cfg <<'E'
[preset.0]
name="Android"
platform="Android"
runnable=true
export_filter="all_resources"
[preset.0.options]
gradle_build/use_gradle_build=true
gradle_build/min_sdk="26"
architectures/armeabi-v7a=false
architectures/arm64-v8a=true
package/unique_name="org.example.reuse"
screen/immersive_mode=true
E
"$GODOT" --headless --path . --import || true
mkdir build
for kind in debug release; do
  "$GODOT" --headless --path . --install-android-build-template --export-$kind Android build/$kind.apk > $kind.log 2>&1 || true
  test -f build/$kind.apk || { cat $kind.log; exit 1; }
  unzip -l build/$kind.apk | grep 'lib/arm64-v8a/libgodot_cardboard.so'
  unzip -p build/$kind.apk assets/.godot/extension_list.cfg | grep 'addons/cardboard/cardboard.gdextension'
  "$ANDROID_HOME/build-tools/36.1.0/apksigner" verify build/$kind.apk
  echo "CHECK reuse export $kind: OK"
done
