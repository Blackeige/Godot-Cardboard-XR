@tool
## What the panel does to the edited scene and to the project.
extends RefCounted

const RIG := preload("../cardboard_rig.gd")

## [setting, wanted value, explanation]
const SETTINGS := [
	["rendering/renderer/rendering_method", "gl_compatibility", "Rendu : Compatibility (OpenGL ES 3)"],
	["rendering/renderer/rendering_method.mobile", "gl_compatibility", "Rendu mobile : Compatibility"],
	["xr/shaders/enabled", true, "Shaders XR activés"],
	["rendering/textures/vram_compression/import_etc2_astc", true, "Textures ETC2/ASTC (Android)"],
	["display/window/handheld/orientation", 0, "Orientation : paysage"],
]

static func list_cameras(root: Node) -> Array[Camera3D]:
	var out: Array[Camera3D] = []
	if not root:
		return out
	if root is Camera3D:
		out.append(root)
	# owned = true: cameras hidden inside instanced sub-scenes are left alone.
	for node in root.find_children("*", "Camera3D", true, true):
		out.append(node)
	return out

static func find_rigs(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	if root:
		for node in root.find_children("*", "Node", true, true):
			if node.get_script() == RIG:
				out.append(node)
	return out

static func rig_of(camera: Node) -> Node:
	if camera:
		for child in camera.get_children():
			if child.get_script() == RIG:
				return child
	return null

## Attaches the rig to `camera` and removes it from any other camera.
static func apply(root: Node, camera: Camera3D, undo: EditorUndoRedoManager) -> void:
	undo.create_action("Cardboard XR : configurer " + camera.name, UndoRedo.MERGE_DISABLE, root)
	for other in find_rigs(root):
		if other.get_parent() != camera:
			_remove(root, other, undo)
	var rig := rig_of(camera)
	if rig:
		undo.add_do_property(rig, "enabled", true)
		undo.add_undo_property(rig, "enabled", rig.get("enabled"))
	else:
		rig = Node.new()
		rig.name = "CardboardRig"
		rig.set_script(RIG)
		undo.add_do_method(camera, "add_child", rig, true)
		undo.add_do_property(rig, "owner", root)
		undo.add_do_reference(rig)
		undo.add_undo_method(camera, "remove_child", rig)
	undo.commit_action()

static func remove_all(root: Node, undo: EditorUndoRedoManager) -> void:
	undo.create_action("Cardboard XR : retirer", UndoRedo.MERGE_DISABLE, root)
	for rig in find_rigs(root):
		_remove(root, rig, undo)
	undo.commit_action()

static func _remove(root: Node, rig: Node, undo: EditorUndoRedoManager) -> void:
	var parent := rig.get_parent()
	undo.add_do_method(parent, "remove_child", rig)
	undo.add_undo_method(parent, "add_child", rig, true)
	undo.add_undo_property(rig, "owner", root)
	undo.add_undo_reference(rig)

static func set_enabled(root: Node, rig: Node, value: bool, undo: EditorUndoRedoManager) -> void:
	undo.create_action("Cardboard XR : " + ("activer" if value else "désactiver"), UndoRedo.MERGE_DISABLE, root)
	undo.add_do_property(rig, "enabled", value)
	undo.add_undo_property(rig, "enabled", rig.get("enabled"))
	undo.commit_action()

## Creates a camera at eye height for a scene without one.
static func create_camera(root: Node, undo: EditorUndoRedoManager) -> Camera3D:
	var camera := Camera3D.new()
	camera.name = "CardboardCamera"
	camera.position = Vector3(0, 1.6, 0)
	undo.create_action("Cardboard XR : créer une caméra", UndoRedo.MERGE_DISABLE, root)
	undo.add_do_method(root, "add_child", camera, true)
	undo.add_do_property(camera, "owner", root)
	undo.add_do_reference(camera)
	undo.add_undo_method(root, "remove_child", camera)
	undo.commit_action()
	return camera

static func pending_settings() -> Array:
	var out := []
	for entry in SETTINGS:
		var value: Variant = ProjectSettings.get_setting_with_override(entry[0]) if entry[0].ends_with(".mobile") else ProjectSettings.get_setting(entry[0])
		if value != entry[1]:
			out.append(entry)
	if int(ProjectSettings.get_setting("rendering/driver/threads/thread_model", 1)) == 2:
		out.append(["rendering/driver/threads/thread_model", 1, "Fil de rendu : non séparé"])
	return out

static func apply_settings() -> Error:
	for entry in pending_settings():
		ProjectSettings.set_setting(entry[0], entry[1])
	return ProjectSettings.save()

## Things the panel can only check: the export preset and the build template.
static func export_issues() -> PackedStringArray:
	var out := PackedStringArray()
	var presets := ConfigFile.new()
	var android := ""
	if presets.load("res://export_presets.cfg") == OK:
		for section in presets.get_sections():
			if presets.get_value(section, "platform", "") == "Android":
				android = section + ".options"
				break
	if android.is_empty():
		out.append("Aucun préréglage d'export Android.")
	else:
		if not presets.get_value(android, "gradle_build/use_gradle_build", false):
			out.append("Export Android : cochez « Use Gradle Build ».")
		if int(str(presets.get_value(android, "gradle_build/min_sdk", "0"))) < 26:
			out.append("Export Android : Min SDK = 26.")
		if not presets.get_value(android, "architectures/arm64-v8a", true):
			out.append("Export Android : cochez l'architecture arm64-v8a.")
	if not DirAccess.dir_exists_absolute("res://android/build"):
		out.append("Modèle Android absent : menu Projet > Install Android Build Template.")
	return out

## Only when the project has no export_presets.cfg: never edits an existing one.
static func create_export_preset() -> Error:
	if FileAccess.file_exists("res://export_presets.cfg"):
		return ERR_ALREADY_EXISTS
	var presets := ConfigFile.new()
	presets.set_value("preset.0", "name", "Android")
	presets.set_value("preset.0", "platform", "Android")
	presets.set_value("preset.0", "runnable", true)
	presets.set_value("preset.0", "export_filter", "all_resources")
	var options := "preset.0.options"
	presets.set_value(options, "gradle_build/use_gradle_build", true)
	presets.set_value(options, "gradle_build/min_sdk", "26")
	presets.set_value(options, "architectures/armeabi-v7a", false)
	presets.set_value(options, "architectures/arm64-v8a", true)
	presets.set_value(options, "package/unique_name", "org.example.$genname")
	presets.set_value(options, "screen/immersive_mode", true)
	return presets.save("res://export_presets.cfg")
