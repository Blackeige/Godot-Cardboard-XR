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
exit 0
