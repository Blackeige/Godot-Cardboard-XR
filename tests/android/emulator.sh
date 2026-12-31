#!/bin/bash
# Runs inside the CI emulator (x86_64 with ARM translation). This is NOT a
# phone test. Installation must succeed; the launch results are informative.
set -e
APK=$1
PKG=org.godotcardboard.demo
adb shell getprop ro.build.version.release
adb shell getprop ro.product.cpu.abilist
adb install "$APK"
adb shell pm path $PKG
echo "CHECK install: OK"
if [ -n "$2" ]; then
  adb install "$2"
  adb shell pm path org.godotcardboard.camerademo
  echo "CHECK install camera demo: OK"
fi

set +e
adb shell settings put secure immersive_mode_confirmations confirmed
adb logcat -c
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1
sleep 60
echo "CHECK launch pid: $(adb shell pidof $PKG)"
adb exec-out screencap -p > menu.png
# The first button of the demo menu is "Entrer en VR".
adb shell input tap 600 80
sleep 45
echo "CHECK after VR tap pid: $(adb shell pidof $PKG)"
adb exec-out screencap -p > vr.png
for name in menu vr; do
  convert $name.png -resize 480x -quality 50 $name.jpg
  echo "IMAGE $name BEGIN"; base64 -w 2000 $name.jpg; echo "IMAGE $name END"
done
echo "LOGCAT BEGIN"
adb logcat -d | grep -E " godot | Godot|Cardboard|cardboard|FATAL|AndroidRuntime|F DEBUG|UnsatisfiedLink" | tail -150
echo "LOGCAT END"

# Controls: does a Godot app survive here without the plugin, and with it?
adb shell am force-stop $PKG
for pair in "sans-plugin org.example.temoin" "avec-plugin org.example.reuse"; do
  set -- $pair
  adb install control/$1.apk
  adb logcat -c
  adb shell monkey -p $2 -c android.intent.category.LAUNCHER 1
  sleep 60
  echo "CHECK control $1 pid: $(adb shell pidof $2)"
  adb logcat -d | grep -E "Fatal signal|libndk_translation|SceneShaderGLES3|uniforms exceed|libgodot" | cut -c1-200 | sort -k6 -u | head -12 | sed "s/^/CONTROL $1: /"
  adb shell am force-stop $2
done
exit 0
