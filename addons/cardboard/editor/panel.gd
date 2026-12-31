@tool
## The "Cardboard XR" dock.
extends ScrollContainer

const Setup := preload("scene_setup.gd")

const GREEN := Color(0.45, 0.85, 0.5)
const ORANGE := Color(0.95, 0.75, 0.3)
const RED := Color(0.95, 0.45, 0.4)
const GREY := Color(0.65, 0.65, 0.7)

var plugin: EditorPlugin
var debugger: EditorDebuggerPlugin

var cameras: OptionButton
var state: Label
var checks: Label
var message: Label
var configure_button: Button
var apply_button: Button
var enable_button: Button
var disable_button: Button
var recenter_button: Button
var remove_button: Button
var preset_button: Button
var restart_button: Button
var confirm: ConfirmationDialog

var _found: Array[Camera3D] = []
var _refresh_queued := false

func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	custom_minimum_size = Vector2(250, 0)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	configure_button = _button(box, "Configurer ma scène", _on_configure)
	configure_button.custom_minimum_size.y = 40

	_title(box, "Caméra VR")
	var row := HBoxContainer.new()
	box.add_child(row)
	cameras = OptionButton.new()
	cameras.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cameras.clip_text = true
	cameras.fit_to_longest_item = false
	cameras.item_selected.connect(func(_i): _update_state())
	row.add_child(cameras)
	var reload := _button(row, "↻", refresh)
	reload.tooltip_text = "Actualiser la liste"
	state = _label(box)
	apply_button = _button(box, "Appliquer à cette caméra", _on_apply)
	remove_button = _button(box, "Retirer Cardboard de la scène", _on_remove)

	_title(box, "Cardboard XR")
	enable_button = _button(box, "Activer Cardboard XR", _on_enable.bind(true))
	disable_button = _button(box, "Désactiver Cardboard XR", _on_enable.bind(false))
	recenter_button = _button(box, "Recentrer le suivi de tête", _on_recenter)
	recenter_button.tooltip_text = "Agit sur l'application lancée depuis l'éditeur (débogage à distance).\nSur le téléphone seul : maintenez le bouton du casque 3 secondes."
	message = _label(box)

	_title(box, "Projet et export")
	checks = _label(box)
	preset_button = _button(box, "Créer le préréglage d'export Android", _on_preset)
	restart_button = _button(box, "Redémarrer l'éditeur", func(): EditorInterface.restart_editor(true))
	restart_button.visible = false

	confirm = ConfirmationDialog.new()
	confirm.title = "Cardboard XR"
	confirm.ok_button_text = "Configurer"
	confirm.cancel_button_text = "Annuler"
	confirm.confirmed.connect(_configure_confirmed)
	add_child(confirm)

	if debugger:
		debugger.status.connect(func(text): _say(text, RED if text.begins_with("Erreur") else GREEN))
	get_tree().node_added.connect(_on_tree_changed)
	get_tree().node_removed.connect(_on_tree_changed)
	get_tree().node_renamed.connect(_on_tree_changed)
	visibility_changed.connect(_queue_refresh)
	refresh()

func _title(parent: Node, text: String) -> void:
	parent.add_child(HSeparator.new())
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"HeaderSmall"
	parent.add_child(label)

func _label(parent: Node) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 100
	parent.add_child(label)
	return label

func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.clip_text = true
	if text.length() < 3:
		button.clip_text = false
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _say(text: String, color := GREY) -> void:
	message.text = text
	message.modulate = color

# The scene root is not queried here: this also runs while scenes are closing.
func _on_tree_changed(node: Node) -> void:
	if node is Camera3D or node.get_script() == Setup.RIG:
		_queue_refresh()

func _queue_refresh() -> void:
	if not _refresh_queued:
		_refresh_queued = true
		refresh.call_deferred()

func selected_camera() -> Camera3D:
	var i := cameras.selected
	if i < 0 or i >= _found.size() or not is_instance_valid(_found[i]):
		return null
	return _found[i]

func select_camera(camera: Camera3D) -> void:
	var i := _found.find(camera)
	if i >= 0:
		cameras.select(i)
	_update_state()

func refresh() -> void:
	_refresh_queued = false
	if not is_inside_tree():
		return
	var root := EditorInterface.get_edited_scene_root()
	var previous := selected_camera()
	_found = Setup.list_cameras(root)
	cameras.clear()
	var wanted := -1
	for i in _found.size():
		var camera := _found[i]
		var text := str(camera.name) if camera == root else str(root.get_path_to(camera))
		cameras.add_item(text + ("  (XR)" if camera is XRCamera3D else ""))
		if camera == previous:
			wanted = i
		elif wanted < 0 and Setup.rig_of(camera):
			wanted = i
	if not _found.is_empty():
		cameras.select(maxi(wanted, 0))
	else:
		cameras.add_item("Aucune caméra" if root else "Aucune scène ouverte")
	cameras.disabled = _found.is_empty()
	_update_state()

func _update_state() -> void:
	var root := EditorInterface.get_edited_scene_root()
	var camera := selected_camera()
	var rig := Setup.rig_of(camera)
	var pending := Setup.pending_settings()
	var rigs := Setup.find_rigs(root)
	if not root:
		state.text = "Ouvrez une scène 3D."
		state.modulate = GREY
	elif not camera:
		state.text = "○ Aucune caméra : « Configurer ma scène » en créera une."
		state.modulate = ORANGE
	elif not rig:
		state.text = "○ Cette caméra n'est pas configurée."
		state.modulate = GREY
	elif not rig.get("enabled"):
		state.text = "● Configurée, VR désactivée."
		state.modulate = ORANGE
	elif not pending.is_empty():
		state.text = "▲ Configurée, mais des réglages du projet manquent."
		state.modulate = ORANGE
	else:
		state.text = "✔ Caméra correctement configurée."
		state.modulate = GREEN
	configure_button.disabled = root == null
	apply_button.disabled = camera == null
	remove_button.disabled = rigs.is_empty()
	enable_button.disabled = rigs.is_empty()
	disable_button.disabled = rigs.is_empty()

	var lines := PackedStringArray()
	for entry in pending:
		lines.append("• À régler : " + entry[2])
	for issue in Setup.export_issues():
		lines.append("• " + issue)
	checks.text = "\n".join(lines) if not lines.is_empty() else "✔ Projet et export prêts."
	checks.modulate = ORANGE if not lines.is_empty() else GREEN
	preset_button.visible = not FileAccess.file_exists("res://export_presets.cfg")

func _on_configure() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if not root:
		_say("Ouvrez d'abord une scène.", RED)
		return
	var lines := PackedStringArray()
	var camera := selected_camera()
	lines.append("• " + ("Utiliser la caméra « %s »" % camera.name if camera else "Créer une caméra à 1,6 m de hauteur"))
	for entry in Setup.pending_settings():
		lines.append("• " + entry[2])
	confirm.dialog_text = "Modifications prévues :\n\n%s\n\nLe changement de rendu peut modifier l'aspect de votre scène." % "\n".join(lines)
	confirm.popup_centered()

func _configure_confirmed() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if not root:
		return
	var needs_restart := not Setup.pending_settings().is_empty()
	if needs_restart:
		var error := Setup.apply_settings()
		if error != OK:
			_say("Impossible d'enregistrer le projet (erreur %d)." % error, RED)
			return
		restart_button.visible = true
	var camera := selected_camera()
	if not camera:
		camera = Setup.create_camera(root, plugin.get_undo_redo())
		refresh()
	Setup.apply(root, camera, plugin.get_undo_redo())
	refresh()
	select_camera(camera)
	_say("Scène configurée. Enregistrez-la (Ctrl+S)%s." % (" puis redémarrez l'éditeur" if needs_restart else ""), GREEN)

func _on_apply() -> void:
	var camera := selected_camera()
	if not camera:
		_say("Choisissez une caméra dans la liste.", RED)
		return
	Setup.apply(EditorInterface.get_edited_scene_root(), camera, plugin.get_undo_redo())
	_update_state()
	_say("Cardboard XR appliqué à « %s ». Enregistrez la scène." % camera.name, GREEN)

func _on_remove() -> void:
	Setup.remove_all(EditorInterface.get_edited_scene_root(), plugin.get_undo_redo())
	_update_state()
	_say("Cardboard XR retiré de la scène.")

func _on_enable(value: bool) -> void:
	var root := EditorInterface.get_edited_scene_root()
	var rigs := Setup.find_rigs(root)
	if rigs.is_empty():
		_say("Appliquez d'abord Cardboard XR à une caméra.", RED)
		return
	for rig in rigs:
		Setup.set_enabled(root, rig, value, plugin.get_undo_redo())
	var live: bool = debugger != null and debugger.send("activate" if value else "deactivate")
	_update_state()
	_say("VR %s dans la scène%s." % ["activée" if value else "désactivée", " et demande envoyée à l'application" if live else " (enregistrez)"], GREEN)

func _on_recenter() -> void:
	if debugger and debugger.send("recenter"):
		_say("Demande de recentrage envoyée.")
	else:
		_say("Aucune application en cours. Lancez-la sur le téléphone depuis l'éditeur, ou maintenez le bouton du casque 3 secondes.", ORANGE)

func _on_preset() -> void:
	var error := Setup.create_export_preset()
	if error == OK:
		restart_button.visible = true
		_say("Préréglage Android créé. Redémarrez l'éditeur pour le voir.", GREEN)
	else:
		_say("Préréglage non créé (erreur %d)." % error, RED)
	_update_state()
