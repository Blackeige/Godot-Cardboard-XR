@tool
extends EditorExportPlugin

func _get_name() -> String:
	return "GodotCardboard"

func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid

func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
	var kind := "debug" if debug else "release"
	return PackedStringArray(["cardboard/bin/godot-cardboard-%s.aar" % kind])

# Same versions as the Cardboard SDK's own build.gradle.
func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return PackedStringArray([
		"androidx.appcompat:appcompat:1.6.1",
		"com.google.android.gms:play-services-vision:20.1.3",
		"com.google.android.material:material:1.12.0",
		"com.google.protobuf:protobuf-javalite:3.19.4",
		"org.jspecify:jspecify:1.0.0",
	])
