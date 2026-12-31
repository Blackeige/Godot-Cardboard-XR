@tool
extends EditorPlugin
## Drives the Cardboard XR panel inside a real editor. Loaded only by run.sh.

var _failures := 0

func _enter_tree() -> void:
	# The editor reloads scripts once while starting, which would cancel a
	# coroutine begun now. A timer's connection survives the reload.
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = 15.0
	timer.autostart = true
	timer.timeout.connect(_run)
	add_child(timer)

func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		_failures += 1

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _find(node: Node, script_name: String) -> Node:
	var script: Script = node.get_script()
	if script and script.resource_path == "res://addons/cardboard/editor/" + script_name:
		return node
	for child in node.get_children(true):
		var found := _find(child, script_name)
		if found:
			return found
	return null

func _run() -> void:
	var panel: Node = _find(EditorInterface.get_base_control().get_window(), "panel.gd")
	_check(panel != null, "panel exists")
	if not panel:
		get_tree().quit(1)
		return
	var dock: EditorDock = panel.get_parent()
	_check(dock.title == "Cardboard XR", "dock is named Cardboard XR")
	dock.make_visible()
	var setup: GDScript = load("res://addons/cardboard/editor/scene_setup.gd")

	# Scene with two cameras.
	EditorInterface.open_scene_from_path("res://two.tscn")
	await _wait(2.0)
	var root := EditorInterface.get_edited_scene_root()
	panel.refresh()
	_check(panel.cameras.item_count == 2 and not panel.cameras.disabled, "lists the two cameras")
	var first: Camera3D = root.get_node("First")
	var second: Camera3D = root.get_node("Holder/Second")
	var before := [second.transform, second.fov, second.near, second.far, second.current]
	panel.select_camera(second)
	_check(panel.state.text.begins_with("○"), "indicator: not configured")
	panel.apply_button.pressed.emit()
	_check(setup.rig_of(second) != null and setup.rig_of(first) == null, "rig added to the chosen camera only")
	_check(before == [second.transform, second.fov, second.near, second.far, second.current], "camera left unchanged")
	panel.select_camera(first)
	panel.apply_button.pressed.emit()
	_check(setup.rig_of(first) != null and setup.find_rigs(root).size() == 1, "moving to another camera keeps one rig")
	var history := get_undo_redo().get_history_undo_redo(get_undo_redo().get_object_history_id(root))
	history.undo()
	_check(setup.rig_of(second) != null and setup.rig_of(first) == null and setup.rig_of(second).owner == root, "undo")
	history.redo()
	_check(setup.rig_of(first) != null and setup.find_rigs(root).size() == 1, "redo")
	panel.disable_button.pressed.emit()
	panel.select_camera(first)
	_check(setup.rig_of(first).get("enabled") == false and panel.state.text.begins_with("●"), "disable")
	panel.enable_button.pressed.emit()
	_check(setup.rig_of(first).get("enabled") == true, "enable")
	panel.recenter_button.pressed.emit()
	_check(panel.message.text.begins_with("Aucune application"), "recentre without a running app explains itself")
	EditorInterface.save_scene()
	await _wait(1.0)
	_check(FileAccess.get_file_as_string("res://two.tscn").contains("CardboardRig"), "rig saved in the scene")
	panel.refresh()
	await _wait(1.0)
	DisplayServer.screen_get_image(0).save_png("res://panel.png")

	# Scene without any camera, then the one-button configuration.
	EditorInterface.open_scene_from_path("res://empty.tscn")
	await _wait(2.0)
	root = EditorInterface.get_edited_scene_root()
	panel.refresh()
	_check(panel.cameras.disabled and panel.apply_button.disabled, "no camera: nothing to apply")
	panel.configure_button.pressed.emit()
	await _wait(1.0)
	DisplayServer.screen_get_image(0).save_png("res://confirm.png")
	_check(panel.confirm.visible and panel.confirm.dialog_text.contains("Créer une caméra"), "asks before changing")
	panel.confirm.get_ok_button().pressed.emit()
	await _wait(1.0)
	var created: Node = root.get_node_or_null("CardboardCamera")
	_check(created != null and setup.rig_of(created) != null, "camera and rig created")
	_check(setup.pending_settings().is_empty(), "project settings applied")
	_check(panel.state.text.begins_with("✔"), "indicator: configured (%s)" % panel.state.text)
	_check(panel.restart_button.visible, "offers to restart the editor")
	_check(setup.create_export_preset() == OK and setup.create_export_preset() == ERR_ALREADY_EXISTS, "export preset created once")
	_check(setup.export_issues().size() == 1, "only the build template is left: %s" % [setup.export_issues()])
	EditorInterface.save_scene()
	await _wait(1.0)
	print("RESULT failures=", _failures)
	get_tree().quit(1 if _failures else 0)
